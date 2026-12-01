import 'package:material_ui/material_ui.dart';

import '../models/issue.dart';
import '../models/poll.dart';
import '../services/api_service.dart';
import '../services/local_storage_service.dart';
import '../widgets/state_views.dart';

/// Feature 4: โหวตโพลตัดสินใจชุมชนแบบเรียลไทม์
/// (issues + polls + PATCH /polls/:id + Local Vote History).
class PollsTab extends StatefulWidget {
  const PollsTab({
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
  State<PollsTab> createState() => _PollsTabState();
}

class _PollsTabState extends State<PollsTab> {
  bool _loading = true;
  Object? _error;

  List<CommunityPoll> _polls = const [];
  Map<String, CommunityIssue> _issuesById = const {};
  Map<String, int> _votedOptionByPoll = const {};
  final Map<String, int> _pendingSelection = {};
  final Set<String> _submittingPolls = {};
  final Map<String, String> _pollErrors = {};

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void didUpdateWidget(covariant PollsTab oldWidget) {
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
      final results = await Future.wait([
        widget.api.fetchPolls(),
        widget.api.fetchIssues(),
        widget.storage.getPollVotes(),
      ]);
      final polls = results[0] as List<CommunityPoll>;
      final issues = results[1] as List<CommunityIssue>;
      final voted = results[2] as Map<String, int>;

      if (!mounted) return;
      setState(() {
        _polls = polls;
        _issuesById = {for (final i in issues) i.id: i};
        _votedOptionByPoll = voted;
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

  Future<void> _submitVote(CommunityPoll poll) async {
    if (_submittingPolls.contains(poll.id)) return; // Double-submit lock
    if (poll.isClosed) return;
    if (_votedOptionByPoll.containsKey(poll.id)) return;

    final selectedIdx = _pendingSelection[poll.id];
    if (selectedIdx == null) {
      setState(() {
        _pollErrors[poll.id] = 'กรุณาเลือกตัวเลือกก่อนกดยืนยันโหวต';
      });
      return;
    }

    setState(() {
      _submittingPolls.add(poll.id);
      _pollErrors.remove(poll.id);
    });

    try {
      await widget.api.votePoll(poll, selectedIdx);
      final nextVotes = await widget.storage.markPollVoted(poll.id, selectedIdx);
      final refreshed = await widget.api.fetchPolls();

      if (!mounted) return;
      setState(() {
        _submittingPolls.remove(poll.id);
        _votedOptionByPoll = nextVotes;
        _polls = refreshed;
      });
      widget.onDataMutated();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'บันทึกโหวต "${poll.options[selectedIdx]}" และอัปเดตผลจาก API เรียบร้อยแล้ว',
          ),
        ),
      );
    } catch (e) {
      // Keep user's selected choice intact on write failure!
      if (!mounted) return;
      setState(() {
        _submittingPolls.remove(poll.id);
        _pollErrors[poll.id] =
            'บันทึกโหวตไม่สำเร็จ: $e (ตัวเลือกที่คุณเลือกยังคงอยู่ กดโหวตใหม่ได้)';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return ErrorRetryView(error: _error!, onRetry: _loadData);
    }
    if (_polls.isEmpty) {
      return EmptyStateView(
        icon: Icons.how_to_vote_outlined,
        title: 'ยังไม่มีโพลโหวตในชุมชน',
        message: 'ลองโหลดข้อมูลใหม่เพื่อตรวจสอบโพลล่าสุดจากคณะกรรมการชุมชน',
        actionLabel: 'โหลดข้อมูลใหม่',
        onAction: _loadData,
      );
    }

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        itemCount: _polls.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final poll = _polls[index];
          final linkedIssue = _issuesById[poll.issueId];
          final votedIndex = _votedOptionByPoll[poll.id];
          final hasVoted = votedIndex != null;
          final busy = _submittingPolls.contains(poll.id);
          final chosen = hasVoted ? votedIndex : _pendingSelection[poll.id];
          final errText = _pollErrors[poll.id];
          final scheme = Theme.of(context).colorScheme;

          return Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (poll.media.hasImage) ...[
                    MediaHeaderBanner(
                      media: poll.media,
                      apiBaseUrl: widget.api.baseUrl,
                      fallbackIcon: Icons.how_to_vote_outlined,
                      fallbackLabel: poll.location.name,
                      compact: true,
                    ),
                    const SizedBox(height: 10),
                  ],
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      StatusPill(
                        label: poll.isClosed ? 'ปิดโหวต' : 'เปิดโหวต',
                        color: poll.isClosed ? Colors.grey : Colors.green,
                      ),
                      StatusPill(
                        label: poll.location.name,
                        color: scheme.primary,
                        icon: Icons.place_outlined,
                      ),
                      if (hasVoted)
                        const StatusPill(
                          label: 'คุณโหวตแล้ว',
                          color: Colors.teal,
                          icon: Icons.check_circle_outline,
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    poll.title,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  if (poll.description.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      poll.description,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                    ),
                  ],
                  if (linkedIssue != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      'จากประเด็น: ${linkedIssue.title}',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: scheme.primary,
                          ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  for (var i = 0; i < poll.options.length; i++)
                    _buildOptionRow(
                      context: context,
                      poll: poll,
                      index: i,
                      selected: chosen == i,
                      disabled: hasVoted || poll.isClosed || busy,
                      isLeader: i == poll.leadingOptionIndex && poll.totalVotes > 0,
                      onSelect: () {
                        setState(() {
                          _pendingSelection[poll.id] = i;
                          _pollErrors.remove(poll.id);
                        });
                      },
                    ),
                  if (errText != null) ...[
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: scheme.errorContainer,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        errText,
                        style: TextStyle(color: scheme.onErrorContainer, fontSize: 12),
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'รวม ${poll.totalVotes} โหวต'
                          '${poll.closesOn.isNotEmpty ? ' • ปิด ${poll.closesOn}' : ''}',
                          style: Theme.of(context).textTheme.labelMedium,
                        ),
                      ),
                      FilledButton.icon(
                        onPressed: (hasVoted || poll.isClosed || busy)
                            ? null
                            : () => _submitVote(poll),
                        icon: busy
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.how_to_vote, size: 18),
                        label: Text(
                          hasVoted
                              ? 'บันทึกโหวตแล้ว'
                              : (busy ? 'กำลังส่ง...' : 'ยืนยันโหวต'),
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
    );
  }

  Widget _buildOptionRow({
    required BuildContext context,
    required CommunityPoll poll,
    required int index,
    required bool selected,
    required bool disabled,
    required bool isLeader,
    required VoidCallback onSelect,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final ratio = poll.ratioFor(index);
    final pct = (ratio * 100).round();
    final count = poll.voteCounts[index];

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: disabled ? null : onSelect,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? scheme.primary : scheme.outlineVariant,
              width: selected ? 2 : 1,
            ),
            color: selected ? scheme.primaryContainer.withAlpha(90) : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    selected
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                    size: 18,
                    color: selected ? scheme.primary : scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      poll.options[index],
                      style: TextStyle(
                        fontWeight: selected || isLeader
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                    ),
                  ),
                  Text(
                    '$count ($pct%)',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: ratio,
                  minHeight: 7,
                  backgroundColor: scheme.surfaceContainerHighest,
                  color: isLeader ? scheme.primary : scheme.secondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
