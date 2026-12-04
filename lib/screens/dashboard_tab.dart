import 'package:material_ui/material_ui.dart';

import '../models/common_models.dart';
import '../models/issue.dart';
import '../models/survey.dart';
import '../models/survey_result.dart';
import '../services/api_service.dart';
import '../widgets/state_views.dart';

/// Feature 5: แดชบอร์ดวิเคราะห์ เปรียบเทียบ 2 ชุมชนแบบ Side-by-Side
/// กรองหัวข้อต่ำกว่าเกณฑ์ (< 3.5) และสั่งสร้างประเด็นด่วน (F5 -> F3)
/// พร้อม Layer-1 Independent Section Isolation ครบทั้ง 4 resources!
class DashboardTab extends StatefulWidget {
  const DashboardTab({
    super.key,
    required this.api,
    required this.refreshSignal,
    this.onOpenDiagnostics,
    this.onProposeIssueForSurvey,
  });

  final CommunitySurveyApiService api;
  final int refreshSignal;
  final VoidCallback? onOpenDiagnostics;
  final void Function(Survey survey)? onProposeIssueForSurvey;

  @override
  State<DashboardTab> createState() => _DashboardTabState();
}

class _DashboardTabState extends State<DashboardTab> {
  // Layer-1: 4 independent SectionStates so failing 1 endpoint NEVER kills the Dashboard!
  SectionState<List<SurveyResult>> _resultsSec = const SectionState(
    sectionName: 'สรุปคะแนนรายหัวข้อ (/results)',
    endpoint: 'GET /community-surveys/results',
  );
  SectionState<List<SurveyResponseItem>> _responsesSec = const SectionState(
    sectionName: 'คำตอบจริงและความเห็นล่าสุด (/responses)',
    endpoint: 'GET /community-surveys/responses',
  );
  SectionState<List<Survey>> _surveysSec = const SectionState(
    sectionName: 'จำนวนแบบสำรวจทั้งหมด (/surveys)',
    endpoint: 'GET /community-surveys/surveys',
  );
  SectionState<List<CommunityIssue>> _issuesSec = const SectionState(
    sectionName: 'จำนวนประเด็นชุมชน (/issues)',
    endpoint: 'GET /community-surveys/issues',
  );

  bool _sortLowestFirst = true;
  bool _onlyBelowThreshold = false;
  String? _compareAId;
  String? _compareBId;

  @override
  void initState() {
    super.initState();
    _loadAllSections();
  }

  @override
  void didUpdateWidget(covariant DashboardTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshSignal != widget.refreshSignal) {
      _loadAllSections();
    }
  }

  Future<void> _loadAllSections() async {
    await Future.wait([
      _loadResults(),
      _loadResponses(),
      _loadSurveys(),
      _loadIssues(),
    ]);
  }

  Future<void> _loadResults() async {
    setState(() => _resultsSec = _resultsSec.asLoading());
    try {
      final res = await widget.api.fetchResultsDetailed(
        screen: 'DashboardTab',
        section: _resultsSec.sectionName,
      );
      if (!mounted) return;
      setState(() {
        _resultsSec = _resultsSec.asLoaded(res.items, issues: res.issues);
        if (res.items.length >= 2) {
          if (_compareAId == null || !res.items.any((r) => r.id == _compareAId)) {
            _compareAId = res.items.first.id;
          }
          if (_compareBId == null ||
              _compareBId == _compareAId ||
              !res.items.any((r) => r.id == _compareBId)) {
            _compareBId = res.items[1].id;
          }
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _resultsSec = _resultsSec.asFailed(e));
    }
  }

  Future<void> _loadResponses() async {
    setState(() => _responsesSec = _responsesSec.asLoading());
    try {
      final res = await widget.api.fetchResponsesDetailed(
        screen: 'DashboardTab',
        section: _responsesSec.sectionName,
      );
      if (!mounted) return;
      setState(() {
        _responsesSec = _responsesSec.asLoaded(
          res.items.reversed.toList(),
          issues: res.issues,
        );
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _responsesSec = _responsesSec.asFailed(e));
    }
  }

  Future<void> _loadSurveys() async {
    setState(() => _surveysSec = _surveysSec.asLoading());
    try {
      final res = await widget.api.fetchSurveysDetailed(
        screen: 'DashboardTab',
        section: _surveysSec.sectionName,
      );
      if (!mounted) return;
      setState(() => _surveysSec = _surveysSec.asLoaded(res.items, issues: res.issues));
    } catch (e) {
      if (!mounted) return;
      setState(() => _surveysSec = _surveysSec.asFailed(e));
    }
  }

  Future<void> _loadIssues() async {
    setState(() => _issuesSec = _issuesSec.asLoading());
    try {
      final res = await widget.api.fetchIssuesDetailed(
        screen: 'DashboardTab',
        section: _issuesSec.sectionName,
      );
      if (!mounted) return;
      setState(() => _issuesSec = _issuesSec.asLoaded(res.items, issues: res.issues));
    } catch (e) {
      if (!mounted) return;
      setState(() => _issuesSec = _issuesSec.asFailed(e));
    }
  }

  Color _scoreColor(double score) {
    if (score >= 4.0) return Colors.green;
    if (score >= 3.5) return Colors.orange;
    return Colors.red;
  }

  void _triggerProposeForResult(SurveyResult result) {
    final cb = widget.onProposeIssueForSurvey;
    if (cb == null) return;
    final surveys = _surveysSec.data ?? const <Survey>[];
    final matched = surveys.firstWhere(
      (s) => s.id == result.surveyId,
      orElse: () => Survey(
        id: result.surveyId.isEmpty ? '1' : result.surveyId,
        title: result.title,
        description: result.description,
        status: 'active',
        createdAt: '',
        startsOn: '',
        endsOn: '',
        anonymous: true,
        responseCount: result.totalResponses,
        location: result.location,
        contact: const ContactInfo(name: '', email: ''),
        media: result.media,
      ),
    );
    cb(matched);
  }

  @override
  Widget build(BuildContext context) {
    final allLoading = _resultsSec.loading &&
        _responsesSec.loading &&
        _surveysSec.loading &&
        _issuesSec.loading;
    if (allLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final allFailed = _resultsSec.hasError &&
        _responsesSec.hasError &&
        _surveysSec.hasError &&
        _issuesSec.hasError;
    if (allFailed) {
      return ErrorRetryView(
        error: _resultsSec.error!,
        onRetry: _loadAllSections,
        onOpenDiagnostics: widget.onOpenDiagnostics,
      );
    }

    final results = _resultsSec.data ?? const <SurveyResult>[];
    final responses = _responsesSec.data ?? const <SurveyResponseItem>[];
    final surveys = _surveysSec.data ?? const <Survey>[];
    final issues = _issuesSec.data ?? const <CommunityIssue>[];

    if (!_resultsSec.hasError &&
        !_responsesSec.hasError &&
        !_resultsSec.loading &&
        !_responsesSec.loading &&
        results.isEmpty &&
        responses.isEmpty) {
      return EmptyStateView(
        icon: Icons.bar_chart_outlined,
        title: 'ยังไม่มีข้อมูลสรุปผลสำรวจ',
        message: 'เมื่อมีคำตอบแบบสำรวจในระบบ แดชบอร์ดจะคำนวณคะแนนเปรียบเทียบให้อัตโนมัติ',
        actionLabel: 'โหลดข้อมูลใหม่',
        onAction: _loadAllSections,
      );
    }

    final scheme = Theme.of(context).colorScheme;
    final filteredResults = _onlyBelowThreshold
        ? results.where((r) => r.averageRating < 3.5).toList()
        : List<SurveyResult>.from(results);
    filteredResults.sort((a, b) => _sortLowestFirst
        ? a.averageRating.compareTo(b.averageRating)
        : b.averageRating.compareTo(a.averageRating));

    final overallAvg = results.isEmpty
        ? 0.0
        : results.fold<double>(0, (s, r) => s + r.averageRating) / results.length;
    final totalSyntheticResp =
        results.fold<int>(0, (s, r) => s + r.totalResponses);
    final liveRespCount = responses.length;
    final liveAvg = responses.isEmpty
        ? 0.0
        : responses.fold<double>(0, (s, r) => s + r.rating) / responses.length;
    final lowestResult = results.isEmpty
        ? null
        : results.reduce((a, b) => a.averageRating <= b.averageRating ? a : b);

    return RefreshIndicator(
      onRefresh: _loadAllSections,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          // ---- Isolated Error Banners for ONLY the failed section(s) ----
          if (_resultsSec.hasError)
            SectionErrorBanner(
              sectionName: _resultsSec.sectionName,
              endpoint: _resultsSec.endpoint,
              error: _resultsSec.error!,
              onRetry: _loadResults,
              onInspectLog: widget.onOpenDiagnostics,
            ),
          if (_issuesSec.hasError)
            SectionErrorBanner(
              sectionName: _issuesSec.sectionName,
              endpoint: _issuesSec.endpoint,
              error: _issuesSec.error!,
              onRetry: _loadIssues,
              onInspectLog: widget.onOpenDiagnostics,
            ),
          if (_responsesSec.hasError)
            SectionErrorBanner(
              sectionName: _responsesSec.sectionName,
              endpoint: _responsesSec.endpoint,
              error: _responsesSec.error!,
              onRetry: _loadResponses,
              onInspectLog: widget.onOpenDiagnostics,
            ),
          if (_surveysSec.hasError)
            SectionErrorBanner(
              sectionName: _surveysSec.sectionName,
              endpoint: _surveysSec.endpoint,
              error: _surveysSec.error!,
              onRetry: _loadSurveys,
              onInspectLog: widget.onOpenDiagnostics,
            ),

          if (_resultsSec.hasPartialIssues)
            PartialParseWarningBanner(
              sectionName: _resultsSec.sectionName,
              validCount: results.length,
              issues: _resultsSec.itemIssues,
              onInspectLog: widget.onOpenDiagnostics,
            ),

          // ---- KPI Row 1 & Row 2 ----
          Row(
            children: [
              Expanded(
                child: _KpiTile(
                  icon: Icons.star_rounded,
                  color: Colors.amber.shade800,
                  label: 'คะแนนเฉลี่ยรวม',
                  value: _resultsSec.hasError
                      ? 'โหลดไม่ได้'
                      : '${overallAvg.toStringAsFixed(2)} / 5',
                  subtitle: liveRespCount > 0
                      ? 'API จริง ${liveAvg.toStringAsFixed(2)}/5'
                      : null,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _KpiTile(
                  icon: Icons.forum_outlined,
                  color: scheme.primary,
                  label: 'ผู้ตอบทั้งหมด',
                  value: _resultsSec.hasError ? '-' : '$totalSyntheticResp',
                  subtitle: _responsesSec.hasError
                      ? 'โหลด /responses ไม่ได้'
                      : 'API จริง $liveRespCount คำตอบ',
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _KpiTile(
                  icon: Icons.assignment_outlined,
                  color: Colors.teal,
                  label: 'แบบสำรวจ',
                  value: _surveysSec.hasError ? 'โหลดไม่ได้' : '${surveys.length} หัวข้อ',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _KpiTile(
                  icon: Icons.campaign_outlined,
                  color: Colors.deepOrange,
                  label: 'ประเด็นชุมชน',
                  value: _issuesSec.hasError ? 'โหลดไม่ได้' : '${issues.length} เรื่อง',
                ),
              ),
            ],
          ),

          // ---- Lowest-Rated Priority Card + 1-Tap Action Escalation ----
          if (lowestResult != null) ...[
            const SizedBox(height: 14),
            Card(
              color: scheme.tertiaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.priority_high_rounded,
                          color: scheme.onTertiaryContainer,
                          size: 28,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'หัวข้อที่ควรเร่งปรับปรุงอันดับ 1',
                                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                                      color: scheme.onTertiaryContainer,
                                      fontWeight: FontWeight.bold,
                                    ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${lowestResult.title} (${lowestResult.averageRating.toStringAsFixed(1)}/${lowestResult.scaleMaximum})',
                                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                      color: scheme.onTertiaryContainer,
                                      fontWeight: FontWeight.bold,
                                    ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (widget.onProposeIssueForSurvey != null) ...[
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.tonalIcon(
                          key: const Key('dashboard_propose_urgent_issue_btn'),
                          onPressed: () => _triggerProposeForResult(lowestResult),
                          icon: const Icon(Icons.add_alert_outlined, size: 18),
                          label: const Text('เสนอประเด็นปรับปรุงด่วนจากหัวข้อนี้'),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],

          // ---- NEW: Side-by-Side Community Comparison Card ----
          if (results.length >= 2) ...[
            const SizedBox(height: 14),
            _buildComparisonCard(context, results, issues),
          ],

          // ---- Score Ranking + < 3.5 Threshold Filter ----
          if (results.isNotEmpty) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'เปรียบเทียบคะแนนรายหัวข้อ (${filteredResults.length})',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                ),
                ActionChip(
                  avatar: const Icon(Icons.swap_vert, size: 16),
                  label: Text(_sortLowestFirst ? 'น้อย → มาก' : 'มาก → น้อย'),
                  onPressed: () =>
                      setState(() => _sortLowestFirst = !_sortLowestFirst),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: Text('ทั้งหมด (${results.length})'),
                  selected: !_onlyBelowThreshold,
                  onSelected: (_) => setState(() => _onlyBelowThreshold = false),
                ),
                ChoiceChip(
                  key: const Key('dashboard_below_threshold_chip'),
                  label: Text(
                    'ต่ำกว่าเกณฑ์ < 3.5 (${results.where((r) => r.averageRating < 3.5).length})',
                  ),
                  selected: _onlyBelowThreshold,
                  onSelected: (_) => setState(() => _onlyBelowThreshold = true),
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (final item in filteredResults)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              item.title,
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                          StatusPill(
                            label:
                                '${item.averageRating.toStringAsFixed(1)} / ${item.scaleMaximum}',
                            color: _scoreColor(item.averageRating),
                            icon: Icons.star_rounded,
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: item.normalizedRatio,
                          minHeight: 8,
                          backgroundColor: scheme.surfaceContainerHighest,
                          color: _scoreColor(item.averageRating),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${item.location.name} • ${item.totalResponses} คำตอบในสรุปผล',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                      ),
                    ],
                  ),
                ),
              ),
          ],

          // ---- Live Comments Feed (/responses) ----
          if (!_responsesSec.hasError) ...[
            const SizedBox(height: 16),
            Text(
              'ความคิดเห็นล่าสุดจากลูกบ้าน (${responses.length})',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 8),
            for (final r in responses.take(15))
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: _scoreColor(r.rating.toDouble()).withAlpha(35),
                    foregroundColor: _scoreColor(r.rating.toDouble()),
                    child: Text(
                      '${r.rating}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  title: Text(r.comment.isNotEmpty ? r.comment : r.title),
                  subtitle: Text('${r.location.name} • แบบสำรวจ #${r.surveyId}'),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildComparisonCard(
    BuildContext context,
    List<SurveyResult> results,
    List<CommunityIssue> issues,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final a = results.firstWhere(
      (r) => r.id == _compareAId,
      orElse: () => results.first,
    );
    final b = results.firstWhere(
      (r) => r.id == _compareBId,
      orElse: () => results[1],
    );
    final diff = a.averageRating - b.averageRating;
    final aIssues = issues.where((i) => i.surveyId == a.surveyId).length;
    final bIssues = issues.where((i) => i.surveyId == b.surveyId).length;

    return Card(
      key: const Key('dashboard_comparison_card'),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.compare_arrows, color: scheme.primary, size: 20),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'เปรียบเทียบ 2 ชุมชน/หัวข้อ (Side-by-Side)',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: a.id,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'หัวข้อ A',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: [
                      for (final r in results)
                        DropdownMenuItem(
                          value: r.id,
                          child: Text(r.title, overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _compareAId = v);
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: b.id,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'หัวข้อ B',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: [
                      for (final r in results)
                        DropdownMenuItem(
                          value: r.id,
                          child: Text(r.title, overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _compareBId = v);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _CompareMetricBox(
                    title: a.location.name,
                    score: a.averageRating,
                    responses: a.totalResponses,
                    issues: _issuesSec.hasError ? null : aIssues,
                    color: _scoreColor(a.averageRating),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _CompareMetricBox(
                    title: b.location.name,
                    score: b.averageRating,
                    responses: b.totalResponses,
                    issues: _issuesSec.hasError ? null : bIssues,
                    color: _scoreColor(b.averageRating),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Center(
              child: StatusPill(
                label: diff == 0
                    ? 'คะแนนเฉลี่ยเท่ากัน (Δ 0.00)'
                    : 'ส่วนต่างคะแนน (A - B): ${diff > 0 ? '+' : ''}${diff.toStringAsFixed(2)} คะแนน',
                color: diff >= 0 ? Colors.teal : Colors.deepOrange,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CompareMetricBox extends StatelessWidget {
  const _CompareMetricBox({
    required this.title,
    required this.score,
    required this.responses,
    required this.issues,
    required this.color,
  });

  final String title;
  final double score;
  final int responses;
  final int? issues;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Text(
            '${score.toStringAsFixed(1)} / 5',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
          ),
          Text(
            'ผู้ตอบ $responses คน${issues == null ? '' : ' • ประเด็น $issues'}',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
          ),
        ],
      ),
    );
  }
}

class _KpiTile extends StatelessWidget {
  const _KpiTile({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
    this.subtitle,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String value;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: color.withAlpha(32),
              foregroundColor: color,
              child: Icon(icon, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: Theme.of(context).textTheme.labelSmall,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    value,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle!,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                            fontSize: 11,
                          ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
