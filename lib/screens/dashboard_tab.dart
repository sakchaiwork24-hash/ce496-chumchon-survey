import 'package:material_ui/material_ui.dart';

import '../models/issue.dart';
import '../models/survey.dart';
import '../models/survey_result.dart';
import '../services/api_service.dart';
import '../widgets/state_views.dart';

/// Feature 5: แดชบอร์ดสรุปผลและเปรียบเทียบคะแนนความพึงพอใจรายชุมชน
/// (surveys + results + responses + issues).
class DashboardTab extends StatefulWidget {
  const DashboardTab({
    super.key,
    required this.api,
    required this.refreshSignal,
  });

  final CommunitySurveyApiService api;
  final int refreshSignal;

  @override
  State<DashboardTab> createState() => _DashboardTabState();
}

class _DashboardTabState extends State<DashboardTab> {
  bool _loading = true;
  Object? _error;

  List<SurveyResult> _results = const [];
  List<SurveyResponseItem> _responses = const [];
  List<Survey> _surveys = const [];
  List<CommunityIssue> _issues = const [];
  bool _sortLowestFirst = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void didUpdateWidget(covariant DashboardTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshSignal != widget.refreshSignal) {
      _loadData();
    }
  }

  Future<void> _loadData() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final fetched = await Future.wait([
        widget.api.fetchResults(),
        widget.api.fetchResponses(),
        widget.api.fetchSurveys(),
        widget.api.fetchIssues(),
      ]);
      if (!mounted) return;
      setState(() {
        _results = fetched[0] as List<SurveyResult>;
        _responses = (fetched[1] as List<SurveyResponseItem>).reversed.toList();
        _surveys = fetched[2] as List<Survey>;
        _issues = fetched[3] as List<CommunityIssue>;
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

  Color _scoreColor(double score) {
    if (score >= 4.0) return Colors.green;
    if (score >= 3.0) return Colors.orange;
    return Colors.red;
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return ErrorRetryView(error: _error!, onRetry: _loadData);
    }
    if (_results.isEmpty && _responses.isEmpty) {
      return EmptyStateView(
        icon: Icons.bar_chart_outlined,
        title: 'ยังไม่มีข้อมูลสรุปผลสำรวจ',
        message: 'เมื่อมีคำตอบแบบสำรวจในระบบ แดชบอร์ดจะคำนวณคะแนนเปรียบเทียบให้อัตโนมัติ',
        actionLabel: 'โหลดข้อมูลใหม่',
        onAction: _loadData,
      );
    }

    final scheme = Theme.of(context).colorScheme;
    final sortedResults = List<SurveyResult>.from(_results)
      ..sort((a, b) => _sortLowestFirst
          ? a.averageRating.compareTo(b.averageRating)
          : b.averageRating.compareTo(a.averageRating));

    final overallAvg = _results.isEmpty
        ? 0.0
        : _results.fold<double>(0, (s, r) => s + r.averageRating) / _results.length;
    final totalSyntheticResp =
        _results.fold<int>(0, (s, r) => s + r.totalResponses);
    final liveRespCount = _responses.length;
    final liveAvg = _responses.isEmpty
        ? 0.0
        : _responses.fold<double>(0, (s, r) => s + r.rating) / _responses.length;
    final lowestResult = _results.isEmpty
        ? null
        : _results.reduce((a, b) => a.averageRating <= b.averageRating ? a : b);

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          Row(
            children: [
              Expanded(
                child: _KpiTile(
                  icon: Icons.star_rounded,
                  color: Colors.amber.shade800,
                  label: 'คะแนนเฉลี่ยรวม',
                  value: '${overallAvg.toStringAsFixed(2)} / 5',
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
                  value: '$totalSyntheticResp',
                  subtitle: 'API จริง $liveRespCount คำตอบ',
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
                  value: '${_surveys.length} หัวข้อ',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _KpiTile(
                  icon: Icons.campaign_outlined,
                  color: Colors.deepOrange,
                  label: 'ประเด็นชุมชน',
                  value: '${_issues.length} เรื่อง',
                ),
              ),
            ],
          ),
          if (lowestResult != null) ...[
            const SizedBox(height: 14),
            Card(
              color: scheme.tertiaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Icon(
                      Icons.priority_high_rounded,
                      color: scheme.onTertiaryContainer,
                      size: 28,
                    ),
                    const SizedBox(width: 12),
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
              ),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text(
                  'เปรียบเทียบคะแนนรายหัวข้อ (${sortedResults.length})',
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
          const SizedBox(height: 8),
          for (final item in sortedResults)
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
          const SizedBox(height: 16),
          Text(
            'ความคิดเห็นล่าสุดจากลูกบ้าน (${_responses.length})',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 8),
          for (final r in _responses.take(15))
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
