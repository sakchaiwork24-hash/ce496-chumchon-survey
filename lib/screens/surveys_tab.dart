import 'package:material_ui/material_ui.dart';

import '../models/common_models.dart';
import '../models/survey.dart';
import '../services/api_service.dart';
import '../services/local_storage_service.dart';
import '../widgets/state_views.dart';
import 'survey_detail_screen.dart';

/// Feature 1: จัดการ ค้นหา กรอง ปักหมุด และสร้างแบบสำรวจชุมชนพร้อมชุดคำถาม
/// (GET/POST/PATCH /surveys + POST /questions + Local Bookmarks & Draft + Partial Item Recovery).
class SurveysTab extends StatefulWidget {
  const SurveysTab({
    super.key,
    required this.api,
    required this.storage,
    required this.refreshSignal,
    required this.onDataMutated,
    this.onOpenDiagnostics,
  });

  final CommunitySurveyApiService api;
  final LocalStorageService storage;
  final int refreshSignal;
  final VoidCallback onDataMutated;
  final VoidCallback? onOpenDiagnostics;

  @override
  State<SurveysTab> createState() => _SurveysTabState();
}

class _SurveysTabState extends State<SurveysTab> {
  final TextEditingController _searchCtrl = TextEditingController();
  bool _loading = true;
  Object? _error;
  List<Survey> _surveys = const [];
  List<ItemParseIssue> _partialIssues = const [];
  Set<String> _bookmarks = const {};
  Set<String> _submitted = const {};
  Set<String> _draftIds = const {};
  final Set<String> _togglingIds = {};

  String _selectedCommunity = 'ทั้งหมด';
  bool _onlyBookmarked = false;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void didUpdateWidget(covariant SurveysTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshSignal != widget.refreshSignal) {
      _loadData();
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() {
      _loading = true;
      _error = null;
      _partialIssues = const [];
    });
    try {
      final results = await Future.wait([
        widget.api.fetchSurveysDetailed(
          screen: 'SurveysTab',
          section: 'รายการแบบสำรวจชุมชน',
        ),
        widget.storage.getBookmarkedSurveyIds(),
        widget.storage.getSubmittedSurveyIds(),
      ]);
      final parsed = results[0] as ParsedListResult<Survey>;
      final bookmarks = results[1] as Set<String>;
      final submitted = results[2] as Set<String>;

      final drafts = <String>{};
      for (final s in parsed.items) {
        final d = await widget.storage.getSurveyDraft(s.id);
        if (d.hasContent) drafts.add(s.id);
      }

      if (!mounted) return;
      setState(() {
        _surveys = parsed.items;
        _partialIssues = parsed.issues;
        _bookmarks = bookmarks;
        _submitted = submitted;
        _draftIds = drafts;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  Future<void> _toggleBookmark(String surveyId) async {
    final updated = await widget.storage.toggleSurveyBookmark(surveyId);
    if (!mounted) return;
    final added = updated.contains(surveyId);
    setState(() => _bookmarks = updated);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 2),
        content: Text(
          added
              ? 'ปักหมุดแบบสำรวจลงเครื่องแล้ว (ปิดแอปเปิดใหม่ยังอยู่)'
              : 'นำแบบสำรวจออกจากรายการปักหมุดแล้ว',
        ),
      ),
    );
  }

  Future<void> _toggleSurveyStatus(Survey survey) async {
    if (_togglingIds.contains(survey.id)) return;
    final nextStatus = survey.status.toLowerCase() == 'closed' ? 'active' : 'closed';
    setState(() => _togglingIds.add(survey.id));
    try {
      await widget.api.updateSurveyStatus(survey, nextStatus);
      await _loadData();
      widget.onDataMutated();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            nextStatus == 'closed'
                ? 'ปิดรับคำตอบแบบสำรวจ "${survey.title}" แล้ว'
                : 'เปิดรับคำตอบแบบสำรวจ "${survey.title}" อีกครั้งแล้ว',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Theme.of(context).colorScheme.error,
          content: Text('เปลี่ยนสถานะแบบสำรวจไม่สำเร็จ: $e'),
        ),
      );
    } finally {
      if (mounted) setState(() => _togglingIds.remove(survey.id));
    }
  }

  Future<void> _openCreateSurveySheet() async {
    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _CreateSurveySheet(
        api: widget.api,
        storage: widget.storage,
        existingCommunities: _communities.where((c) => c != 'ทั้งหมด').toList(),
      ),
    );
    if (created == true) {
      await _loadData();
      widget.onDataMutated();
    }
  }

  void _resetFilters() {
    _searchCtrl.clear();
    setState(() {
      _selectedCommunity = 'ทั้งหมด';
      _onlyBookmarked = false;
    });
  }

  List<String> get _communities {
    final names = _surveys.map((s) => s.location.name).toSet().toList()..sort();
    return ['ทั้งหมด', ...names];
  }

  List<Survey> get _filteredSurveys {
    final q = _searchCtrl.text.trim().toLowerCase();
    return _surveys.where((s) {
      if (_onlyBookmarked && !_bookmarks.contains(s.id)) return false;
      if (_selectedCommunity != 'ทั้งหมด' && s.location.name != _selectedCommunity) {
        return false;
      }
      if (q.isNotEmpty) {
        final hay =
            '${s.title} ${s.description} ${s.location.name} ${s.location.address}'
                .toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();
  }

  Future<void> _openSurvey(Survey survey) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => SurveyDetailScreen(
          survey: survey,
          api: widget.api,
          storage: widget.storage,
          onOpenDiagnostics: widget.onOpenDiagnostics,
        ),
      ),
    );
    await _loadData();
    if (changed == true) {
      widget.onDataMutated();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 12),
            Text('กำลังโหลดแบบสำรวจชุมชนจาก API...'),
          ],
        ),
      );
    }
    if (_error != null) {
      return ErrorRetryView(
        error: _error!,
        onRetry: _loadData,
        onOpenDiagnostics: widget.onOpenDiagnostics,
      );
    }

    final filtered = _filteredSurveys;
    final hasFilters = _onlyBookmarked ||
        _selectedCommunity != 'ทั้งหมด' ||
        _searchCtrl.text.trim().isNotEmpty;

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('open_create_survey_fab'),
        onPressed: _openCreateSurveySheet,
        icon: const Icon(Icons.add_task),
        label: const Text('สร้างแบบสำรวจ'),
      ),
      body: RefreshIndicator(
        onRefresh: _loadData,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: TextField(
                controller: _searchCtrl,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'ค้นหาหัวข้อแบบสำรวจหรือชื่อชุมชน...',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _searchCtrl.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'ล้างคำค้น',
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() {});
                          },
                          icon: const Icon(Icons.close),
                        ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  isDense: true,
                ),
              ),
            ),
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  FilterChip(
                    avatar: Icon(
                      _onlyBookmarked ? Icons.bookmark : Icons.bookmark_border,
                      size: 16,
                    ),
                    label: Text('ปักหมุด (${_bookmarks.length})'),
                    selected: _onlyBookmarked,
                    onSelected: (v) => setState(() => _onlyBookmarked = v),
                  ),
                  const SizedBox(width: 8),
                  for (final community in _communities) ...[
                    ChoiceChip(
                      label: Text(community),
                      selected: _selectedCommunity == community,
                      onSelected: (_) => setState(() => _selectedCommunity = community),
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
            if (_partialIssues.isNotEmpty)
              PartialParseWarningBanner(
                sectionName: 'รายการแบบสำรวจ (/surveys)',
                validCount: _surveys.length,
                issues: _partialIssues,
                onInspectLog: widget.onOpenDiagnostics,
              ),
            const SizedBox(height: 4),
            Expanded(
              child: filtered.isEmpty
                  ? EmptyStateView(
                      icon: Icons.assignment_outlined,
                      title: hasFilters
                          ? 'ไม่พบแบบสำรวจที่ตรงกับตัวกรอง'
                          : 'ยังไม่มีแบบสำรวจชุมชนในขณะนี้',
                      message: hasFilters
                          ? 'ลองล้างคำค้นหาหรือยกเลิกตัวกรองเพื่อดูแบบสำรวจทั้งหมด'
                          : 'สามารถกดโหลดข้อมูลใหม่ หรือสร้างแบบสำรวจชุมชนใหม่ได้ทันที',
                      actionLabel: hasFilters ? 'ล้างตัวกรองทั้งหมด' : 'โหลดข้อมูลใหม่',
                      onAction: hasFilters ? _resetFilters : _loadData,
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final survey = filtered[index];
                        final isBookmarked = _bookmarks.contains(survey.id);
                        final hasDraft = _draftIds.contains(survey.id);
                        final isSubmitted = _submitted.contains(survey.id);
                        return _SurveyCard(
                          survey: survey,
                          apiBaseUrl: widget.api.baseUrl,
                          isBookmarked: isBookmarked,
                          hasDraft: hasDraft,
                          isSubmitted: isSubmitted,
                          togglingStatus: _togglingIds.contains(survey.id),
                          onToggleBookmark: () => _toggleBookmark(survey.id),
                          onToggleStatus: () => _toggleSurveyStatus(survey),
                          onTap: () => _openSurvey(survey),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SurveyCard extends StatelessWidget {
  const _SurveyCard({
    required this.survey,
    required this.apiBaseUrl,
    required this.isBookmarked,
    required this.hasDraft,
    required this.isSubmitted,
    required this.togglingStatus,
    required this.onToggleBookmark,
    required this.onToggleStatus,
    required this.onTap,
  });

  final Survey survey;
  final String apiBaseUrl;
  final bool isBookmarked;
  final bool hasDraft;
  final bool isSubmitted;
  final bool togglingStatus;
  final VoidCallback onToggleBookmark;
  final VoidCallback onToggleStatus;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isClosed = survey.status.toLowerCase() == 'closed';

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (survey.media.hasImage) ...[
                MediaHeaderBanner(
                  media: survey.media,
                  apiBaseUrl: apiBaseUrl,
                  fallbackIcon: Icons.poll_outlined,
                  fallbackLabel: survey.location.name,
                  compact: true,
                ),
                const SizedBox(height: 10),
              ],
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            StatusPill(
                              label: survey.location.name,
                              color: scheme.primary,
                              icon: Icons.location_on_outlined,
                            ),
                            if (isClosed)
                              const StatusPill(
                                label: 'ปิดรับคำตอบ',
                                color: Colors.grey,
                                icon: Icons.lock_outline,
                              ),
                            if (survey.anonymous)
                              const StatusPill(
                                label: 'ไม่ระบุตัวตน',
                                color: Colors.teal,
                                icon: Icons.shield_outlined,
                              ),
                            if (hasDraft)
                              const StatusPill(
                                label: 'มีร่างค้างไว้',
                                color: Colors.deepOrange,
                                icon: Icons.edit_note,
                              ),
                            if (isSubmitted)
                              const StatusPill(
                                label: 'คุณตอบแล้ว',
                                color: Colors.green,
                                icon: Icons.check_circle_outline,
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          survey.title,
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: isBookmarked ? 'ยกเลิกปักหมุด' : 'ปักหมุดแบบสำรวจ',
                    onPressed: onToggleBookmark,
                    icon: Icon(
                      isBookmarked ? Icons.bookmark : Icons.bookmark_border,
                      color: isBookmarked ? scheme.primary : scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              if (survey.description.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  survey.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                ),
              ],
              const SizedBox(height: 10),
              // A plain Wrap (instead of Row+Expanded) so the info chips,
              // status toggle, and arrow label drop to their own line on
              // narrow widths instead of overflowing the card.
              Wrap(
                spacing: 12,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.people_outline,
                          size: 16, color: scheme.onSurfaceVariant),
                      const SizedBox(width: 4),
                      Text(
                        '${survey.responseCount} คำตอบ',
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                    ],
                  ),
                  if (survey.endsOn.isNotEmpty)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.event_outlined,
                            size: 16, color: scheme.onSurfaceVariant),
                        const SizedBox(width: 4),
                        Text(
                          'ถึง ${survey.endsOn}',
                          style: Theme.of(context).textTheme.labelMedium,
                        ),
                      ],
                    ),
                  TextButton(
                    onPressed: togglingStatus ? null : onToggleStatus,
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    child: Text(isClosed ? 'เปิดรับคำตอบ' : 'ปิดรับ'),
                  ),
                  Text(
                    'ทำแบบสำรวจ →',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: scheme.primary,
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 2-Step Survey + Question Creation Wizard with Field-Level Validation,
/// Local Draft Auto-Save, and Multi-Step Fault Recovery (if Step 1 POST /surveys
/// succeeds and Step 2 POST /questions fails, user retries ONLY Step 2!).
class _CreateSurveySheet extends StatefulWidget {
  const _CreateSurveySheet({
    required this.api,
    required this.storage,
    required this.existingCommunities,
  });

  final CommunitySurveyApiService api;
  final LocalStorageService storage;
  final List<String> existingCommunities;

  @override
  State<_CreateSurveySheet> createState() => _CreateSurveySheetState();
}

class _CreateSurveySheetState extends State<_CreateSurveySheet> {
  final TextEditingController _titleCtrl = TextEditingController();
  final TextEditingController _descCtrl = TextEditingController();
  final TextEditingController _communityCtrl =
      TextEditingController(text: 'ชุมชนบ้านสวนสุข');
  final TextEditingController _endsOnCtrl =
      TextEditingController(text: '2026-12-31');
  final TextEditingController _questionCtrl = TextEditingController();
  final TextEditingController _minLabelCtrl =
      TextEditingController(text: 'ควรปรับปรุงมาก');
  final TextEditingController _maxLabelCtrl =
      TextEditingController(text: 'พึงพอใจมาก');

  bool _anonymous = true;
  bool _draftRestored = false;
  bool _submitting = false;

  // Field-level inline validation errors
  String? _titleError;
  String? _communityError;
  String? _endsOnError;
  String? _questionError;

  // Multi-step recovery state: holds Step-1 survey if Step 2 fails!
  Survey? _createdSurveyStep1;
  String? _apiError;

  @override
  void initState() {
    super.initState();
    if (widget.existingCommunities.isNotEmpty) {
      _communityCtrl.text = widget.existingCommunities.first;
    }
    _restoreDraft();
  }

  Future<void> _restoreDraft() async {
    final draft = await widget.storage.getNewSurveyDraft();
    if (!mounted) return;
    if (draft.hasContent) {
      setState(() {
        _titleCtrl.text = draft.title;
        _descCtrl.text = draft.description;
        if (draft.communityName.isNotEmpty) {
          _communityCtrl.text = draft.communityName;
        }
        if (draft.endsOn.isNotEmpty) _endsOnCtrl.text = draft.endsOn;
        _anonymous = draft.anonymous;
        _questionCtrl.text = draft.questionTitle;
        if (draft.minLabel.isNotEmpty) _minLabelCtrl.text = draft.minLabel;
        if (draft.maxLabel.isNotEmpty) _maxLabelCtrl.text = draft.maxLabel;
        _draftRestored = true;
      });
    }
  }

  Future<void> _saveDraft() async {
    await widget.storage.saveNewSurveyDraft(
      NewSurveyDraft(
        title: _titleCtrl.text,
        description: _descCtrl.text,
        communityName: _communityCtrl.text,
        endsOn: _endsOnCtrl.text,
        anonymous: _anonymous,
        questionTitle: _questionCtrl.text,
        minLabel: _minLabelCtrl.text,
        maxLabel: _maxLabelCtrl.text,
      ),
    );
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _communityCtrl.dispose();
    _endsOnCtrl.dispose();
    _questionCtrl.dispose();
    _minLabelCtrl.dispose();
    _maxLabelCtrl.dispose();
    super.dispose();
  }

  bool _validateFields() {
    final dateRe = RegExp(r'^\d{4}-\d{2}-\d{2}$');
    final title = _titleCtrl.text.trim();
    final community = _communityCtrl.text.trim();
    final endsOn = _endsOnCtrl.text.trim();
    final qTitle = _questionCtrl.text.trim();

    String? tErr;
    String? cErr;
    String? dErr;
    String? qErr;

    if (title.length < 4) {
      tErr = 'ระบุหัวข้อแบบสำรวจอย่างน้อย 4 ตัวอักษร';
    }
    if (community.length < 2) {
      cErr = 'กรุณาระบุชื่อชุมชนเป้าหมาย';
    }
    if (!dateRe.hasMatch(endsOn)) {
      dErr = 'ใช้วันที่รูปแบบ YYYY-MM-DD เช่น 2026-12-31';
    }
    if (qTitle.length < 4) {
      qErr = 'ระบุคำถามข้อแรกอย่างน้อย 4 ตัวอักษร';
    }

    setState(() {
      _titleError = tErr;
      _communityError = cErr;
      _endsOnError = dErr;
      _questionError = qErr;
    });
    return tErr == null && cErr == null && dErr == null && qErr == null;
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (!_validateFields()) return;

    setState(() {
      _submitting = true;
      _apiError = null;
    });

    Survey? survey = _createdSurveyStep1;
    try {
      // Step 1/2: Create Survey (skip if already succeeded on a previous attempt!)
      if (survey == null) {
        survey = await widget.api.createSurvey(
          title: _titleCtrl.text,
          description: _descCtrl.text,
          communityName: _communityCtrl.text,
          endsOn: _endsOnCtrl.text,
          anonymous: _anonymous,
        );
        if (!mounted) return;
        setState(() => _createdSurveyStep1 = survey);
      }

      // Step 2/2: Create linked initial Question (POST /questions with survey_id)
      final createdQ = await widget.api.createQuestion(
        survey: survey,
        title: _questionCtrl.text,
        description: _descCtrl.text,
        minLabel: _minLabelCtrl.text,
        maxLabel: _maxLabelCtrl.text,
      );

      await widget.storage.clearNewSurveyDraft();
      if (!mounted) return;
      Navigator.pop(context, true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'สร้างแบบสำรวจ #${survey.id} + คำถาม #${createdQ.id} สำเร็จครบ 2 ขั้นตอนแล้ว',
          ),
        ),
      );
    } catch (e) {
      await _saveDraft();
      if (!mounted) return;
      final stepInfo = _createdSurveyStep1 == null
          ? 'ล้มเหลวที่ขั้นตอน 1/2 (POST /surveys):'
          : 'ขั้นตอน 1/2 สร้างแบบสำรวจ #${_createdSurveyStep1!.id} สำเร็จแล้ว แต่ล้มเหลวที่ขั้นตอน 2/2 (POST /questions):';
      setState(() {
        _submitting = false;
        _apiError =
            '$stepInfo\n$e\n(เก็บข้อมูลฟอร์มไว้ครบ กดปุ่มด้านล่างเพื่อลองส่งซ้ำได้ทันที)';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hasStep1 = _createdSurveyStep1 != null;

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          16,
          20,
          20 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'สร้างแบบสำรวจและคำถามชุมชนใหม่',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            Text(
              'บันทึกต่อเนื่อง 2 Resources: Step 1 POST /surveys → Step 2 POST /questions',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
            if (_draftRestored) ...[
              const SizedBox(height: 6),
              const Text(
                'กู้คืนร่างแบบสำรวจที่พิมพ์ค้างไว้จากเครื่องแล้ว',
                style: TextStyle(fontSize: 12, color: Colors.deepOrange),
              ),
            ],
            if (hasStep1) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.green.withAlpha(30),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '✓ Step 1/2 สร้างแบบสำรวจ #${_createdSurveyStep1!.id} สำเร็จแล้ว — กดส่งเพื่อสร้างคำถาม Step 2/2 ต่อโดยไม่สร้างซ้ำ',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
            ],
            const SizedBox(height: 12),
            TextField(
              key: const Key('new_survey_title_field'),
              controller: _titleCtrl,
              enabled: !_submitting && !hasStep1,
              onChanged: (_) {
                if (_titleError != null) setState(() => _titleError = null);
                _saveDraft();
              },
              decoration: InputDecoration(
                labelText: 'หัวข้อแบบสำรวจ *',
                hintText: 'เช่น สำรวจความปลอดภัยทางม้าลายหน้าโรงเรียน',
                errorText: _titleError,
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('new_survey_desc_field'),
              controller: _descCtrl,
              enabled: !_submitting && !hasStep1,
              maxLines: 2,
              onChanged: (_) => _saveDraft(),
              decoration: const InputDecoration(
                labelText: 'คำอธิบายวัตถุประสงค์',
                hintText: 'อธิบายสิ่งที่จะนำผลสำรวจไปปรับปรุง...',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('new_survey_community_field'),
                    controller: _communityCtrl,
                    enabled: !_submitting && !hasStep1,
                    onChanged: (_) {
                      if (_communityError != null) {
                        setState(() => _communityError = null);
                      }
                      _saveDraft();
                    },
                    decoration: InputDecoration(
                      labelText: 'ชุมชนเป้าหมาย *',
                      errorText: _communityError,
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    key: const Key('new_survey_ends_field'),
                    controller: _endsOnCtrl,
                    enabled: !_submitting && !hasStep1,
                    onChanged: (_) {
                      if (_endsOnError != null) setState(() => _endsOnError = null);
                      _saveDraft();
                    },
                    decoration: InputDecoration(
                      labelText: 'วันปิดรับ (YYYY-MM-DD) *',
                      errorText: _endsOnError,
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
              ],
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: const Text('เปิดโหมดไม่ระบุตัวตน (Anonymous)'),
              value: _anonymous,
              onChanged: (_submitting || hasStep1)
                  ? null
                  : (v) {
                      setState(() => _anonymous = v);
                      _saveDraft();
                    },
            ),
            const Divider(height: 16),
            Text(
              'Step 2/2: คำถามประเมินข้อแรก (สเกล 1–5)',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const Key('new_survey_question_field'),
              controller: _questionCtrl,
              enabled: !_submitting,
              onChanged: (_) {
                if (_questionError != null) setState(() => _questionError = null);
                _saveDraft();
              },
              decoration: InputDecoration(
                labelText: 'ข้อความคำถามข้อที่ 1 *',
                hintText: 'เช่น ระดับความพึงพอใจต่อแสงสว่างและทางม้าลาย',
                errorText: _questionError,
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _minLabelCtrl,
                    enabled: !_submitting,
                    onChanged: (_) => _saveDraft(),
                    decoration: const InputDecoration(
                      labelText: 'คำอธิบายคะแนน 1',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _maxLabelCtrl,
                    enabled: !_submitting,
                    onChanged: (_) => _saveDraft(),
                    decoration: const InputDecoration(
                      labelText: 'คำอธิบายคะแนน 5',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
              ],
            ),
            if (_apiError != null) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: scheme.errorContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _apiError!,
                  style: TextStyle(color: scheme.onErrorContainer, fontSize: 12),
                ),
              ),
            ],
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: const Key('submit_new_survey_btn'),
                onPressed: _submitting ? null : _submit,
                icon: _submitting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.publish),
                label: Text(
                  _submitting
                      ? 'กำลังบันทึก 2 ขั้นตอน...'
                      : (hasStep1
                          ? 'ส่งซ้ำเฉพาะ Step 2 (สร้างคำถาม)'
                          : 'สร้างแบบสำรวจและคำถาม'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
