import 'package:material_ui/material_ui.dart';

import '../models/survey.dart';
import '../services/api_service.dart';
import '../services/local_storage_service.dart';
import '../widgets/state_views.dart';
import 'survey_detail_screen.dart';

/// Feature 1: ค้นหา กรอง และปักหมุดแบบสำรวจชุมชน (surveys + Local Bookmarks).
class SurveysTab extends StatefulWidget {
  const SurveysTab({
    super.key,
    required this.api,
    required this.storage,
    required this.refreshSignal,
    required this.onDataMutated,
  });

  final CommunitySurveyApiService api;
  final LocalStorageService storage;
  final int refreshSignal;
  final VoidCallback onDataMutated;

  @override
  State<SurveysTab> createState() => _SurveysTabState();
}

class _SurveysTabState extends State<SurveysTab> {
  final TextEditingController _searchCtrl = TextEditingController();
  bool _loading = true;
  Object? _error;
  List<Survey> _surveys = const [];
  Set<String> _bookmarks = const {};
  Set<String> _submitted = const {};
  Set<String> _draftIds = const {};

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
    });
    try {
      final results = await Future.wait([
        widget.api.fetchSurveys(),
        widget.storage.getBookmarkedSurveyIds(),
        widget.storage.getSubmittedSurveyIds(),
      ]);
      final surveys = results[0] as List<Survey>;
      final bookmarks = results[1] as Set<String>;
      final submitted = results[2] as Set<String>;

      final drafts = <String>{};
      for (final s in surveys) {
        final d = await widget.storage.getSurveyDraft(s.id);
        if (d.hasContent) drafts.add(s.id);
      }

      if (!mounted) return;
      setState(() {
        _surveys = surveys;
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
      return ErrorRetryView(error: _error!, onRetry: _loadData);
    }

    final filtered = _filteredSurveys;
    final hasFilters = _onlyBookmarked ||
        _selectedCommunity != 'ทั้งหมด' ||
        _searchCtrl.text.trim().isNotEmpty;

    return RefreshIndicator(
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
                        : 'สามารถกดโหลดข้อมูลใหม่เพื่อตรวจสอบแบบสำรวจล่าสุดจากเซิร์ฟเวอร์',
                    actionLabel: hasFilters ? 'ล้างตัวกรองทั้งหมด' : 'โหลดข้อมูลใหม่',
                    onAction: hasFilters ? _resetFilters : _loadData,
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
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
                        onToggleBookmark: () => _toggleBookmark(survey.id),
                        onTap: () => _openSurvey(survey),
                      );
                    },
                  ),
          ),
        ],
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
    required this.onToggleBookmark,
    required this.onTap,
  });

  final Survey survey;
  final String apiBaseUrl;
  final bool isBookmarked;
  final bool hasDraft;
  final bool isSubmitted;
  final VoidCallback onToggleBookmark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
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
              Wrap(
                spacing: 12,
                runSpacing: 4,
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
