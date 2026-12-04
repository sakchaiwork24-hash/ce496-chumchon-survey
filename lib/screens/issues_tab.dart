import 'package:material_ui/material_ui.dart';

import '../models/common_models.dart';
import '../models/issue.dart';
import '../models/survey.dart';
import '../services/api_service.dart';
import '../services/local_storage_service.dart';
import '../widgets/state_views.dart';

/// Feature 3: เสนอประเด็นปรับปรุงชุมชน โหวตสนับสนุน อัปเดตสถานะ
/// และยกระดับประเด็นที่อนุมัติแล้วไปเปิดโพลโหวต (F3 -> F4) พร้อม Layer-1/2 Error Isolation.
class IssuesTab extends StatefulWidget {
  const IssuesTab({
    super.key,
    required this.api,
    required this.storage,
    required this.refreshSignal,
    required this.onDataMutated,
    this.onOpenDiagnostics,
    this.onEscalateToPoll,
    this.prefillSurvey,
    this.prefillToken = 0,
  });

  final CommunitySurveyApiService api;
  final LocalStorageService storage;
  final int refreshSignal;
  final VoidCallback onDataMutated;
  final VoidCallback? onOpenDiagnostics;
  final void Function(CommunityIssue issue)? onEscalateToPoll;
  final Survey? prefillSurvey;
  final int prefillToken;

  @override
  State<IssuesTab> createState() => _IssuesTabState();
}

class _IssuesTabState extends State<IssuesTab> {
  SectionState<List<CommunityIssue>> _issuesSec = const SectionState(
    sectionName: 'รายการประเด็นชุมชน',
    endpoint: 'GET /community-surveys/issues',
  );
  SectionState<List<Survey>> _surveysSec = const SectionState(
    sectionName: 'ข้อมูลแบบสำรวจเชื่อมโยง',
    endpoint: 'GET /community-surveys/surveys',
  );

  Set<String> _upvotedIds = const {};
  final Set<String> _votingIds = {};
  final Set<String> _statusBusyIds = {};

  String _statusFilter = 'all';
  bool _sortByVotes = true;

  @override
  void initState() {
    super.initState();
    _loadAllSections();
  }

  @override
  void didUpdateWidget(covariant IssuesTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshSignal != widget.refreshSignal) {
      _loadAllSections();
    }
    if (oldWidget.prefillToken != widget.prefillToken &&
        widget.prefillSurvey != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _openCreateIssueSheet(initialSurveyId: widget.prefillSurvey!.id);
        }
      });
    }
  }

  Future<void> _loadAllSections() async {
    await Future.wait([
      _loadLocalVotes(),
      _loadIssues(),
      _loadSurveys(),
    ]);
  }

  Future<void> _loadLocalVotes() async {
    final up = await widget.storage.getUpvotedIssueIds();
    if (!mounted) return;
    setState(() => _upvotedIds = up);
  }

  Future<void> _loadIssues() async {
    setState(() => _issuesSec = _issuesSec.asLoading());
    try {
      final res = await widget.api.fetchIssuesDetailed(
        screen: 'IssuesTab',
        section: _issuesSec.sectionName,
      );
      if (!mounted) return;
      setState(() => _issuesSec = _issuesSec.asLoaded(res.items, issues: res.issues));
    } catch (e) {
      if (!mounted) return;
      setState(() => _issuesSec = _issuesSec.asFailed(e));
    }
  }

  Future<void> _loadSurveys() async {
    setState(() => _surveysSec = _surveysSec.asLoading());
    try {
      final res = await widget.api.fetchSurveysDetailed(
        screen: 'IssuesTab',
        section: _surveysSec.sectionName,
      );
      if (!mounted) return;
      setState(() => _surveysSec = _surveysSec.asLoaded(res.items, issues: res.issues));
    } catch (e) {
      if (!mounted) return;
      setState(() => _surveysSec = _surveysSec.asFailed(e));
    }
  }

  Future<void> _upvote(CommunityIssue issue) async {
    if (_votingIds.contains(issue.id)) return;
    if (_upvotedIds.contains(issue.id)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('คุณได้โหวตสนับสนุนประเด็นนี้ไปแล้วบนเครื่องนี้')),
      );
      return;
    }

    setState(() => _votingIds.add(issue.id));
    try {
      final updated = await widget.api.upvoteIssue(issue);
      final nextUpvoted = await widget.storage.markIssueUpvoted(issue.id);
      await _loadIssues();
      if (!mounted) return;
      setState(() {
        _votingIds.remove(issue.id);
        _upvotedIds = nextUpvoted;
      });
      widget.onDataMutated();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'โหวตสนับสนุนแล้ว • คะแนนล่าสุดจาก API: ${updated.voteCount} โหวต',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _votingIds.remove(issue.id));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Theme.of(context).colorScheme.error,
          content: Text('โหวตไม่สำเร็จ: $e'),
        ),
      );
    }
  }

  Future<void> _advanceStatus(CommunityIssue issue) async {
    if (_statusBusyIds.contains(issue.id)) return;
    final cur = issue.status.toLowerCase();
    final nextStatus = cur == 'proposed'
        ? 'reviewing'
        : (cur == 'reviewing' ? 'approved' : 'proposed');
    final nextLabel = nextStatus == 'reviewing'
        ? 'กำลังพิจารณา'
        : (nextStatus == 'approved' ? 'อนุมัติแล้ว' : 'เสนอเรื่อง');

    setState(() => _statusBusyIds.add(issue.id));
    try {
      await widget.api.updateIssueStatus(issue, nextStatus);
      await _loadIssues();
      widget.onDataMutated();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('อัปเดตสถานะ "${issue.title}" เป็น "$nextLabel" แล้ว'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Theme.of(context).colorScheme.error,
          content: Text('อัปเดตสถานะไม่สำเร็จ: $e'),
        ),
      );
    } finally {
      if (mounted) setState(() => _statusBusyIds.remove(issue.id));
    }
  }

  Future<void> _openCreateIssueSheet({String? initialSurveyId}) async {
    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _CreateIssueSheet(
        api: widget.api,
        storage: widget.storage,
        surveys: _surveysSec.data ?? const [],
        initialSurveyId: initialSurveyId,
      ),
    );
    if (created == true) {
      await _loadIssues();
      widget.onDataMutated();
    }
  }

  List<CommunityIssue> get _filteredIssues {
    final source = _issuesSec.data ?? const <CommunityIssue>[];
    final list = source.where((i) {
      if (_statusFilter != 'all' && i.status.toLowerCase() != _statusFilter) {
        return false;
      }
      return true;
    }).toList();

    list.sort((a, b) {
      if (_sortByVotes) {
        final cmp = b.voteCount.compareTo(a.voteCount);
        if (cmp != 0) return cmp;
        return b.priorityRank.compareTo(a.priorityRank);
      } else {
        final cmp = b.priorityRank.compareTo(a.priorityRank);
        if (cmp != 0) return cmp;
        return b.voteCount.compareTo(a.voteCount);
      }
    });
    return list;
  }

  String _surveyNameFor(String surveyId) {
    for (final s in (_surveysSec.data ?? const <Survey>[])) {
      if (s.id == surveyId) return s.title;
    }
    return surveyId.isEmpty ? 'ประเด็นชุมชนทั่วไป' : 'แบบสำรวจ #$surveyId';
  }

  Color _priorityColor(String priority) {
    switch (priority.toLowerCase()) {
      case 'high':
        return Colors.red;
      case 'medium':
        return Colors.orange;
      default:
        return Colors.blueGrey;
    }
  }

  Color _statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'approved':
        return Colors.green;
      case 'reviewing':
        return Colors.indigo;
      default:
        return Colors.teal;
    }
  }

  String _nextStatusActionLabel(String status) {
    switch (status.toLowerCase()) {
      case 'proposed':
        return 'รับพิจารณา';
      case 'reviewing':
        return 'อนุมัติ';
      default:
        return 'เปิดพิจารณาใหม่';
    }
  }

  @override
  Widget build(BuildContext context) {
    final issues = _issuesSec.data ?? const <CommunityIssue>[];
    if (_issuesSec.loading && issues.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_issuesSec.hasError && issues.isEmpty) {
      return ErrorRetryView(
        error: _issuesSec.error!,
        onRetry: _loadAllSections,
        onOpenDiagnostics: widget.onOpenDiagnostics,
      );
    }

    final filtered = _filteredIssues;

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('open_create_issue_fab'),
        onPressed: () => _openCreateIssueSheet(),
        icon: const Icon(Icons.add_comment_outlined),
        label: const Text('เสนอประเด็นใหม่'),
      ),
      body: RefreshIndicator(
        onRefresh: _loadAllSections,
        child: Column(
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  for (final entry in const [
                    ('all', 'ทั้งหมด'),
                    ('proposed', 'เสนอเรื่อง'),
                    ('reviewing', 'กำลังพิจารณา'),
                    ('approved', 'อนุมัติแล้ว'),
                  ]) ...[
                    ChoiceChip(
                      label: Text(entry.$2),
                      selected: _statusFilter == entry.$1,
                      onSelected: (_) => setState(() => _statusFilter = entry.$1),
                    ),
                    const SizedBox(width: 8),
                  ],
                  ActionChip(
                    avatar: const Icon(Icons.sort, size: 16),
                    label: Text(_sortByVotes ? 'เรียง: โหวตสูงสุด' : 'เรียง: เร่งด่วน'),
                    onPressed: () => setState(() => _sortByVotes = !_sortByVotes),
                  ),
                ],
              ),
            ),
            if (_surveysSec.hasError)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SectionErrorBanner(
                  sectionName: _surveysSec.sectionName,
                  endpoint: _surveysSec.endpoint,
                  error: _surveysSec.error!,
                  onRetry: _loadSurveys,
                  onInspectLog: widget.onOpenDiagnostics,
                ),
              ),
            if (_issuesSec.hasPartialIssues)
              PartialParseWarningBanner(
                sectionName: _issuesSec.sectionName,
                validCount: issues.length,
                issues: _issuesSec.itemIssues,
                onInspectLog: widget.onOpenDiagnostics,
              ),
            Expanded(
              child: filtered.isEmpty
                  ? EmptyStateView(
                      icon: Icons.lightbulb_outline,
                      title: 'ไม่พบประเด็นชุมชนในหมวดนี้',
                      message:
                          'คุณสามารถล้างตัวกรองเพื่อดูทั้งหมด หรือเสนอประเด็นใหม่ให้คณะกรรมการชุมชนได้ทันที',
                      actionLabel: _statusFilter != 'all'
                          ? 'แสดงประเด็นทั้งหมด'
                          : 'เสนอประเด็นใหม่',
                      onAction: _statusFilter != 'all'
                          ? () => setState(() => _statusFilter = 'all')
                          : () => _openCreateIssueSheet(),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 88),
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final issue = filtered[index];
                        final upvoted = _upvotedIds.contains(issue.id);
                        final busy = _votingIds.contains(issue.id);
                        final statusBusy = _statusBusyIds.contains(issue.id);
                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (issue.media.hasImage) ...[
                                  MediaHeaderBanner(
                                    media: issue.media,
                                    apiBaseUrl: widget.api.baseUrl,
                                    fallbackIcon: Icons.campaign_outlined,
                                    fallbackLabel: issue.location.name,
                                    compact: true,
                                  ),
                                  const SizedBox(height: 10),
                                ],
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: [
                                    StatusPill(
                                      label: issue.statusLabelTh,
                                      color: _statusColor(issue.status),
                                    ),
                                    StatusPill(
                                      label: issue.priorityLabelTh,
                                      color: _priorityColor(issue.priority),
                                    ),
                                    StatusPill(
                                      label: issue.location.name,
                                      color: Colors.blueGrey,
                                      icon: Icons.place_outlined,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  issue.title,
                                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                        fontWeight: FontWeight.bold,
                                      ),
                                ),
                                if (issue.description.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(issue.description),
                                ],
                                const SizedBox(height: 8),
                                Text(
                                  'เชื่อมโยงกับ: ${_surveyNameFor(issue.surveyId)}',
                                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .onSurfaceVariant,
                                      ),
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    Icon(
                                      Icons.thumb_up_alt_outlined,
                                      size: 18,
                                      color: Theme.of(context).colorScheme.primary,
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        '${issue.voteCount} เสียงสนับสนุน',
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleSmall
                                            ?.copyWith(fontWeight: FontWeight.bold),
                                      ),
                                    ),
                                    FilledButton.tonalIcon(
                                      onPressed: busy || upvoted ? null : () => _upvote(issue),
                                      icon: busy
                                          ? const SizedBox(
                                              width: 14,
                                              height: 14,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                              ),
                                            )
                                          : Icon(
                                              upvoted
                                                  ? Icons.check_circle
                                                  : Icons.thumb_up_outlined,
                                              size: 18,
                                            ),
                                      label: Text(
                                        upvoted
                                            ? 'โหวตแล้ว'
                                            : (busy ? 'กำลังบันทึก...' : 'สนับสนุน (+1)'),
                                      ),
                                    ),
                                  ],
                                ),
                                const Divider(height: 16),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: [
                                    OutlinedButton.icon(
                                      key: Key('advance_issue_status_${issue.id}'),
                                      onPressed: statusBusy ? null : () => _advanceStatus(issue),
                                      icon: const Icon(Icons.track_changes, size: 16),
                                      label: Text(
                                        statusBusy
                                            ? 'กำลังอัปเดต...'
                                            : _nextStatusActionLabel(issue.status),
                                      ),
                                      style: OutlinedButton.styleFrom(
                                        visualDensity: VisualDensity.compact,
                                      ),
                                    ),
                                    if (widget.onEscalateToPoll != null)
                                      TextButton.icon(
                                        key: Key('escalate_issue_poll_${issue.id}'),
                                        onPressed: () => widget.onEscalateToPoll!(issue),
                                        icon: const Icon(Icons.how_to_vote_outlined, size: 16),
                                        label: const Text('ยกระดับเป็นโพลโหวต'),
                                        style: TextButton.styleFrom(
                                          visualDensity: VisualDensity.compact,
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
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

class _CreateIssueSheet extends StatefulWidget {
  const _CreateIssueSheet({
    required this.api,
    required this.storage,
    required this.surveys,
    this.initialSurveyId,
  });

  final CommunitySurveyApiService api;
  final LocalStorageService storage;
  final List<Survey> surveys;
  final String? initialSurveyId;

  @override
  State<_CreateIssueSheet> createState() => _CreateIssueSheetState();
}

class _CreateIssueSheetState extends State<_CreateIssueSheet> {
  final TextEditingController _titleCtrl = TextEditingController();
  final TextEditingController _descCtrl = TextEditingController();
  String _selectedSurveyId = '';
  String _priority = 'medium';
  bool _draftRestored = false;
  bool _submitting = false;
  String? _titleFieldError;
  String? _descFieldError;
  String? _errorMsg;

  @override
  void initState() {
    super.initState();
    if (widget.initialSurveyId != null &&
        widget.surveys.any((s) => s.id == widget.initialSurveyId)) {
      _selectedSurveyId = widget.initialSurveyId!;
    } else if (widget.surveys.isNotEmpty) {
      _selectedSurveyId = widget.surveys.first.id;
    }
    _restoreDraft();
  }

  Future<void> _restoreDraft() async {
    final draft = await widget.storage.getIssueDraft();
    if (!mounted) return;
    if (draft.hasContent) {
      setState(() {
        _titleCtrl.text = draft.title;
        _descCtrl.text = draft.description;
        if (draft.priority.isNotEmpty) _priority = draft.priority;
        if (widget.initialSurveyId == null &&
            draft.surveyId.isNotEmpty &&
            widget.surveys.any((s) => s.id == draft.surveyId)) {
          _selectedSurveyId = draft.surveyId;
        }
        _draftRestored = true;
      });
    }
  }

  Future<void> _saveDraft() async {
    await widget.storage.saveIssueDraft(
      IssueDraft(
        surveyId: _selectedSurveyId,
        title: _titleCtrl.text,
        description: _descCtrl.text,
        priority: _priority,
      ),
    );
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final title = _titleCtrl.text.trim();
    final desc = _descCtrl.text.trim();
    String? tErr;
    String? dErr;
    if (title.length < 4) {
      tErr = 'กรุณาระบุหัวข้อประเด็นอย่างน้อย 4 ตัวอักษร';
    }
    if (desc.isEmpty) {
      dErr = 'กรุณากรอกรายละเอียดข้อเสนอเพื่อประกอบการพิจารณา';
    }
    if (tErr != null || dErr != null) {
      setState(() {
        _titleFieldError = tErr;
        _descFieldError = dErr;
      });
      return;
    }

    final survey = widget.surveys.firstWhere(
      (s) => s.id == _selectedSurveyId,
      orElse: () => Survey(
        id: '1',
        title: 'สำรวจชุมชน',
        description: '',
        status: 'active',
        createdAt: '',
        startsOn: '',
        endsOn: '',
        anonymous: true,
        responseCount: 0,
        location: const LocationInfo(name: 'ชุมชนบ้านสวนสุข', address: ''),
        contact: const ContactInfo(name: '', email: ''),
        media: const MediaAttribution(),
      ),
    );

    setState(() {
      _submitting = true;
      _titleFieldError = null;
      _descFieldError = null;
      _errorMsg = null;
    });

    try {
      final created = await widget.api.createIssue(
        survey: survey,
        title: title,
        description: desc,
        priority: _priority,
      );
      await widget.storage.clearIssueDraft();
      if (!mounted) return;
      Navigator.pop(context, true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('บันทึกข้อเสนอสำเร็จ (รหัส #${created.id}) กำลังรีเฟรชรายการ'),
        ),
      );
    } catch (e) {
      await _saveDraft();
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _errorMsg =
            'บันทึกข้อเสนอไม่สำเร็จ: $e\n(ข้อมูลที่คุณกรอกยังถูกเก็บไว้ ไม่ต้องพิมพ์ใหม่)';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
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
              'เสนอประเด็นปรับปรุงชุมชนใหม่',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            if (_draftRestored) ...[
              const SizedBox(height: 8),
              const Text(
                'กู้คืนร่างที่คุณพิมพ์ค้างไว้บนเครื่องแล้ว',
                style: TextStyle(fontSize: 12, color: Colors.deepOrange),
              ),
            ],
            const SizedBox(height: 12),
            if (widget.surveys.isNotEmpty) ...[
              DropdownButtonFormField<String>(
                initialValue: _selectedSurveyId.isEmpty
                    ? widget.surveys.first.id
                    : _selectedSurveyId,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'เชื่อมโยงกับแบบสำรวจ',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: [
                  for (final s in widget.surveys)
                    DropdownMenuItem(
                      value: s.id,
                      child: Text(s.title, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: _submitting
                    ? null
                    : (v) {
                        if (v != null) {
                          setState(() => _selectedSurveyId = v);
                          _saveDraft();
                        }
                      },
              ),
              const SizedBox(height: 12),
            ],
            TextField(
              key: const Key('issue_title_field'),
              controller: _titleCtrl,
              enabled: !_submitting,
              onChanged: (_) {
                if (_titleFieldError != null) {
                  setState(() => _titleFieldError = null);
                }
                _saveDraft();
              },
              decoration: InputDecoration(
                labelText: 'หัวข้อข้อเสนอ *',
                hintText: 'เช่น เพิ่มไฟส่องสว่างปากซอย 3',
                errorText: _titleFieldError,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('issue_desc_field'),
              controller: _descCtrl,
              enabled: !_submitting,
              maxLines: 3,
              onChanged: (_) {
                if (_descFieldError != null) {
                  setState(() => _descFieldError = null);
                }
                _saveDraft();
              },
              decoration: InputDecoration(
                labelText: 'รายละเอียดปัญหาและข้อเสนอแนะ *',
                hintText: 'อธิบายจุดที่พบปัญหาและแนวทางปรับปรุง...',
                errorText: _descFieldError,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'low', label: Text('ทั่วไป')),
                ButtonSegment(value: 'medium', label: Text('ปานกลาง')),
                ButtonSegment(value: 'high', label: Text('เร่งด่วนสูง')),
              ],
              selected: {_priority},
              onSelectionChanged: _submitting
                  ? null
                  : (v) {
                      setState(() => _priority = v.first);
                      _saveDraft();
                    },
            ),
            if (_errorMsg != null) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: scheme.errorContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _errorMsg!,
                  style: TextStyle(color: scheme.onErrorContainer, fontSize: 13),
                ),
              ),
            ],
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: const Key('submit_issue_btn'),
                onPressed: _submitting ? null : _submit,
                icon: _submitting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.publish),
                label: Text(_submitting ? 'กำลังส่งข้อเสนอ...' : 'ส่งข้อเสนอเข้าสู่ระบบ'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
