import 'package:material_ui/material_ui.dart';

import '../models/common_models.dart';
import '../models/issue.dart';
import '../models/poll.dart';
import '../services/api_service.dart';
import '../services/local_storage_service.dart';
import '../widgets/state_views.dart';

/// Feature 4: สร้าง จัดการ (เปิด/ปิด) และลงมติโพลตัดสินใจชุมชนแบบเรียลไทม์
/// (POST /polls + PATCH /polls/:id + Independent Section Isolation + Winning Margin).
class PollsTab extends StatefulWidget {
  const PollsTab({
    super.key,
    required this.api,
    required this.storage,
    required this.refreshSignal,
    required this.onDataMutated,
    this.onOpenDiagnostics,
    this.prefillIssue,
    this.prefillToken = 0,
  });

  final CommunitySurveyApiService api;
  final LocalStorageService storage;
  final int refreshSignal;
  final VoidCallback onDataMutated;
  final VoidCallback? onOpenDiagnostics;
  final CommunityIssue? prefillIssue;
  final int prefillToken;

  @override
  State<PollsTab> createState() => _PollsTabState();
}

class _PollsTabState extends State<PollsTab> {
  SectionState<List<CommunityPoll>> _pollsSec = const SectionState(
    sectionName: 'รายการโพลโหวตชุมชน',
    endpoint: 'GET /community-surveys/polls',
  );
  SectionState<List<CommunityIssue>> _issuesSec = const SectionState(
    sectionName: 'ชื่อประเด็นต้นทาง (/issues)',
    endpoint: 'GET /community-surveys/issues',
  );

  Map<String, int> _votedOptionByPoll = const {};
  final Map<String, int> _pendingSelection = {};
  final Set<String> _submittingPolls = {};
  final Set<String> _statusBusyPolls = {};
  final Map<String, String> _pollErrors = {};

  @override
  void initState() {
    super.initState();
    _loadAllSections();
  }

  @override
  void didUpdateWidget(covariant PollsTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshSignal != widget.refreshSignal) {
      _loadAllSections();
    }
    if (oldWidget.prefillToken != widget.prefillToken &&
        widget.prefillIssue != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _openCreatePollSheet(initialIssue: widget.prefillIssue);
        }
      });
    }
  }

  Future<void> _loadAllSections() async {
    await Future.wait([
      _loadLocalVotes(),
      _loadPolls(),
      _loadIssues(),
    ]);
  }

  Future<void> _loadLocalVotes() async {
    final voted = await widget.storage.getPollVotes();
    if (!mounted) return;
    setState(() => _votedOptionByPoll = voted);
  }

  Future<void> _loadPolls() async {
    setState(() => _pollsSec = _pollsSec.asLoading());
    try {
      final res = await widget.api.fetchPollsDetailed(
        screen: 'PollsTab',
        section: _pollsSec.sectionName,
      );
      if (!mounted) return;
      setState(() => _pollsSec = _pollsSec.asLoaded(res.items, issues: res.issues));
    } catch (e) {
      if (!mounted) return;
      setState(() => _pollsSec = _pollsSec.asFailed(e));
    }
  }

  Future<void> _loadIssues() async {
    setState(() => _issuesSec = _issuesSec.asLoading());
    try {
      final res = await widget.api.fetchIssuesDetailed(
        screen: 'PollsTab',
        section: _issuesSec.sectionName,
      );
      if (!mounted) return;
      setState(() => _issuesSec = _issuesSec.asLoaded(res.items, issues: res.issues));
    } catch (e) {
      if (!mounted) return;
      setState(() => _issuesSec = _issuesSec.asFailed(e));
    }
  }

  Future<void> _submitVote(CommunityPoll poll) async {
    if (_submittingPolls.contains(poll.id)) return;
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
      await _loadPolls();

      if (!mounted) return;
      setState(() {
        _submittingPolls.remove(poll.id);
        _votedOptionByPoll = nextVotes;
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
      if (!mounted) return;
      setState(() {
        _submittingPolls.remove(poll.id);
        _pollErrors[poll.id] =
            'บันทึกโหวตไม่สำเร็จ: $e (ตัวเลือกที่คุณเลือกยังคงอยู่ กดโหวตใหม่ได้)';
      });
    }
  }

  Future<void> _togglePollStatus(CommunityPoll poll) async {
    if (_statusBusyPolls.contains(poll.id)) return;
    final nextStatus = poll.isClosed ? 'active' : 'closed';
    setState(() => _statusBusyPolls.add(poll.id));
    try {
      await widget.api.updatePollStatus(poll, nextStatus);
      await _loadPolls();
      widget.onDataMutated();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            nextStatus == 'closed'
                ? 'ปิดโหวตโพล "${poll.title}" และสรุปมติเรียบร้อยแล้ว'
                : 'เปิดโหวตโพล "${poll.title}" อีกครั้งแล้ว',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Theme.of(context).colorScheme.error,
          content: Text('เปลี่ยนสถานะโพลไม่สำเร็จ: $e'),
        ),
      );
    } finally {
      if (mounted) setState(() => _statusBusyPolls.remove(poll.id));
    }
  }

  Future<void> _openCreatePollSheet({CommunityIssue? initialIssue}) async {
    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _CreatePollSheet(
        api: widget.api,
        storage: widget.storage,
        issues: _issuesSec.data ?? const [],
        initialIssue: initialIssue,
      ),
    );
    if (created == true) {
      await _loadPolls();
      widget.onDataMutated();
    }
  }

  String _leadingSummary(CommunityPoll poll) {
    if (poll.totalVotes <= 0 || poll.options.isEmpty) {
      return 'ยังไม่มีผู้ลงคะแนน';
    }
    final indexed = List<int>.generate(poll.voteCounts.length, (i) => i)
      ..sort((a, b) => poll.voteCounts[b].compareTo(poll.voteCounts[a]));
    final topIdx = indexed.first;
    final topVotes = poll.voteCounts[topIdx];
    final secondVotes = indexed.length > 1 ? poll.voteCounts[indexed[1]] : 0;
    final diff = topVotes - secondVotes;
    final pct = (poll.ratioFor(topIdx) * 100).round();
    if (indexed.length > 1 && diff == 0) {
      return 'คะแนนนำเสมอกันที่ $topVotes โหวต ($pct%)';
    }
    final prefix = poll.isClosed ? 'มติชนะ' : 'นำอยู่';
    return '$prefix: ${poll.options[topIdx]} ($pct% · นำ +$diff โหวต)';
  }

  @override
  Widget build(BuildContext context) {
    final polls = _pollsSec.data ?? const <CommunityPoll>[];
    if (_pollsSec.loading && polls.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_pollsSec.hasError && polls.isEmpty) {
      return ErrorRetryView(
        error: _pollsSec.error!,
        onRetry: _loadAllSections,
        onOpenDiagnostics: widget.onOpenDiagnostics,
      );
    }

    final issuesById = {
      for (final i in (_issuesSec.data ?? const <CommunityIssue>[])) i.id: i,
    };

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('open_create_poll_fab'),
        onPressed: () => _openCreatePollSheet(),
        icon: const Icon(Icons.add_chart),
        label: const Text('สร้างโพลใหม่'),
      ),
      body: RefreshIndicator(
        onRefresh: _loadAllSections,
        child: Column(
          children: [
            if (_issuesSec.hasError)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: SectionErrorBanner(
                  sectionName: _issuesSec.sectionName,
                  endpoint: _issuesSec.endpoint,
                  error: _issuesSec.error!,
                  onRetry: _loadIssues,
                  onInspectLog: widget.onOpenDiagnostics,
                ),
              ),
            if (_pollsSec.hasPartialIssues)
              PartialParseWarningBanner(
                sectionName: _pollsSec.sectionName,
                validCount: polls.length,
                issues: _pollsSec.itemIssues,
                onInspectLog: widget.onOpenDiagnostics,
              ),
            Expanded(
              child: polls.isEmpty
                  ? EmptyStateView(
                      icon: Icons.how_to_vote_outlined,
                      title: 'ยังไม่มีโพลโหวตในชุมชน',
                      message:
                          'ลองโหลดข้อมูลใหม่ หรือกดสร้างโพลตัดสินใจชุมชนใหม่ได้ทันที',
                      actionLabel: 'โหลดข้อมูลใหม่',
                      onAction: _loadAllSections,
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
                      itemCount: polls.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final poll = polls[index];
                        final linkedIssue = issuesById[poll.issueId];
                        final votedIndex = _votedOptionByPoll[poll.id];
                        final hasVoted = votedIndex != null;
                        final busy = _submittingPolls.contains(poll.id);
                        final statusBusy = _statusBusyPolls.contains(poll.id);
                        final chosen =
                            hasVoted ? votedIndex : _pendingSelection[poll.id];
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
                                Row(
                                  children: [
                                    Expanded(
                                      child: Wrap(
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
                                    ),
                                    TextButton(
                                      key: Key('toggle_poll_status_${poll.id}'),
                                      onPressed: statusBusy
                                          ? null
                                          : () => _togglePollStatus(poll),
                                      style: TextButton.styleFrom(
                                        visualDensity: VisualDensity.compact,
                                      ),
                                      child: Text(poll.isClosed ? 'เปิดโหวต' : 'ปิดโหวต'),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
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
                                const SizedBox(height: 8),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: scheme.secondaryContainer.withAlpha(90),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    _leadingSummary(poll),
                                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                          fontWeight: FontWeight.bold,
                                          color: scheme.onSecondaryContainer,
                                        ),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                for (var i = 0; i < poll.options.length; i++)
                                  _buildOptionRow(
                                    context: context,
                                    poll: poll,
                                    index: i,
                                    selected: chosen == i,
                                    disabled: hasVoted || poll.isClosed || busy,
                                    isLeader: i == poll.leadingOptionIndex &&
                                        poll.totalVotes > 0,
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
                                      style: TextStyle(
                                        color: scheme.onErrorContainer,
                                        fontSize: 12,
                                      ),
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
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                              ),
                                            )
                                          : const Icon(Icons.how_to_vote, size: 18),
                                      label: Text(
                                        hasVoted
                                            ? 'บันทึกโหวตแล้ว'
                                            : (poll.isClosed
                                                ? 'ปิดโหวตแล้ว'
                                                : (busy ? 'กำลังส่ง...' : 'ยืนยันโหวต')),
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

class _CreatePollSheet extends StatefulWidget {
  const _CreatePollSheet({
    required this.api,
    required this.storage,
    required this.issues,
    this.initialIssue,
  });

  final CommunitySurveyApiService api;
  final LocalStorageService storage;
  final List<CommunityIssue> issues;
  final CommunityIssue? initialIssue;

  @override
  State<_CreatePollSheet> createState() => _CreatePollSheetState();
}

class _CreatePollSheetState extends State<_CreatePollSheet> {
  final TextEditingController _titleCtrl = TextEditingController();
  final TextEditingController _descCtrl = TextEditingController();
  final TextEditingController _closesOnCtrl =
      TextEditingController(text: '2026-12-31');
  final List<TextEditingController> _optCtrls = [
    TextEditingController(),
    TextEditingController(),
  ];

  String _selectedIssueId = '';
  bool _draftRestored = false;
  bool _submitting = false;
  String? _titleErr;
  String? _optionsErr;
  String? _apiErr;

  @override
  void initState() {
    super.initState();
    if (widget.initialIssue != null) {
      _selectedIssueId = widget.initialIssue!.id;
      _titleCtrl.text = 'ลงมติแนวทาง: ${widget.initialIssue!.title}';
    } else if (widget.issues.isNotEmpty) {
      _selectedIssueId = widget.issues.first.id;
    }
    if (widget.initialIssue == null) {
      _restoreDraft();
    }
  }

  Future<void> _restoreDraft() async {
    final d = await widget.storage.getNewPollDraft();
    if (!mounted) return;
    if (d.hasContent) {
      setState(() {
        _titleCtrl.text = d.title;
        _descCtrl.text = d.description;
        if (d.closesOn.isNotEmpty) _closesOnCtrl.text = d.closesOn;
        if (d.issueId.isNotEmpty && widget.issues.any((i) => i.id == d.issueId)) {
          _selectedIssueId = d.issueId;
        }
        for (final c in _optCtrls) {
          c.dispose();
        }
        _optCtrls
          ..clear()
          ..addAll(d.options.map((o) => TextEditingController(text: o)));
        while (_optCtrls.length < 2) {
          _optCtrls.add(TextEditingController());
        }
        _draftRestored = true;
      });
    }
  }

  Future<void> _saveDraft() async {
    await widget.storage.saveNewPollDraft(
      NewPollDraft(
        issueId: _selectedIssueId,
        title: _titleCtrl.text,
        description: _descCtrl.text,
        options: _optCtrls.map((c) => c.text).toList(),
        closesOn: _closesOnCtrl.text,
      ),
    );
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _closesOnCtrl.dispose();
    for (final c in _optCtrls) {
      c.dispose();
    }
    super.dispose();
  }

  void _addOption() {
    if (_optCtrls.length >= 5) return;
    setState(() => _optCtrls.add(TextEditingController()));
    _saveDraft();
  }

  void _removeOption(int index) {
    if (_optCtrls.length <= 2) return;
    final removed = _optCtrls.removeAt(index);
    removed.dispose();
    setState(() {});
    _saveDraft();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final title = _titleCtrl.text.trim();
    final cleanOpts = _optCtrls.map((c) => c.text.trim()).where((e) => e.isNotEmpty).toList();
    final uniqueOpts = cleanOpts.map((e) => e.toLowerCase()).toSet();

    String? tErr;
    String? oErr;
    if (title.length < 4) {
      tErr = 'ระบุหัวข้อโพลอย่างน้อย 4 ตัวอักษร';
    }
    if (cleanOpts.length < 2) {
      oErr = 'กรุณากรอกตัวเลือกอย่างน้อย 2 ข้อที่ไม่ว่าง';
    } else if (uniqueOpts.length != cleanOpts.length) {
      oErr = 'ห้ามมีตัวเลือกซ้ำกัน กรุณาปรับชื่อตัวเลือกให้แตกต่างกัน';
    }
    if (tErr != null || oErr != null) {
      setState(() {
        _titleErr = tErr;
        _optionsErr = oErr;
      });
      return;
    }

    final issue = widget.issues.firstWhere(
      (i) => i.id == _selectedIssueId,
      orElse: () => widget.initialIssue ??
          const CommunityIssue(
            id: '1',
            title: 'ประเด็นชุมชน',
            description: '',
            status: 'approved',
            priority: 'medium',
            voteCount: 1,
            surveyId: '1',
            createdAt: '',
            location: LocationInfo(name: 'ชุมชนบ้านสวนสุข', address: ''),
            contact: ContactInfo(name: '', email: ''),
            media: MediaAttribution(),
          ),
    );

    setState(() {
      _submitting = true;
      _titleErr = null;
      _optionsErr = null;
      _apiErr = null;
    });

    try {
      final created = await widget.api.createPoll(
        issue: issue,
        title: title,
        description: _descCtrl.text,
        options: cleanOpts,
        closesOn: _closesOnCtrl.text,
      );
      await widget.storage.clearNewPollDraft();
      if (!mounted) return;
      Navigator.pop(context, true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('สร้างโพล "${created.title}" (#${created.id}) เรียบร้อยแล้ว'),
        ),
      );
    } catch (e) {
      await _saveDraft();
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _apiErr = 'สร้างโพลไม่สำเร็จ: $e (เก็บข้อมูลที่กรอกไว้ครบแล้ว)';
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
              'สร้างโพลตัดสินใจชุมชนใหม่',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            if (_draftRestored) ...[
              const SizedBox(height: 6),
              const Text(
                'กู้คืนร่างโพลที่คุณพิมพ์ค้างไว้บนเครื่องแล้ว',
                style: TextStyle(fontSize: 12, color: Colors.deepOrange),
              ),
            ],
            const SizedBox(height: 12),
            if (widget.issues.isNotEmpty) ...[
              DropdownButtonFormField<String>(
                initialValue: widget.issues.any((i) => i.id == _selectedIssueId)
                    ? _selectedIssueId
                    : widget.issues.first.id,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'เชื่อมโยงกับประเด็นชุมชน (issue_id)',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: [
                  for (final i in widget.issues)
                    DropdownMenuItem(
                      value: i.id,
                      child: Text(i.title, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: _submitting
                    ? null
                    : (v) {
                        if (v != null) {
                          setState(() => _selectedIssueId = v);
                          _saveDraft();
                        }
                      },
              ),
              const SizedBox(height: 10),
            ],
            TextField(
              key: const Key('new_poll_title_field'),
              controller: _titleCtrl,
              enabled: !_submitting,
              onChanged: (_) {
                if (_titleErr != null) setState(() => _titleErr = null);
                _saveDraft();
              },
              decoration: InputDecoration(
                labelText: 'หัวข้อโพลตัดสินใจ *',
                hintText: 'เช่น เลือกตำแหน่งติดตั้งไฟโซลาร์เซลล์ซอย 3',
                errorText: _titleErr,
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _descCtrl,
                    enabled: !_submitting,
                    onChanged: (_) => _saveDraft(),
                    decoration: const InputDecoration(
                      labelText: 'คำอธิบายเพิ่มเติม',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 130,
                  child: TextField(
                    controller: _closesOnCtrl,
                    enabled: !_submitting,
                    onChanged: (_) => _saveDraft(),
                    decoration: const InputDecoration(
                      labelText: 'วันปิดโหวต',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'ตัวเลือกโหวต (${_optCtrls.length}/5 ข้อ · ห้ามซ้ำ)',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                ),
                if (_optCtrls.length < 5)
                  TextButton.icon(
                    key: const Key('add_poll_option_btn'),
                    onPressed: _submitting ? null : _addOption,
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text('เพิ่มตัวเลือก'),
                  ),
              ],
            ),
            for (var i = 0; i < _optCtrls.length; i++) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: Key('new_poll_option_$i'),
                      controller: _optCtrls[i],
                      enabled: !_submitting,
                      onChanged: (_) {
                        if (_optionsErr != null) setState(() => _optionsErr = null);
                        _saveDraft();
                      },
                      decoration: InputDecoration(
                        labelText: 'ตัวเลือกที่ ${i + 1} *',
                        border: const OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  if (_optCtrls.length > 2)
                    IconButton(
                      tooltip: 'ลบตัวเลือก',
                      onPressed: _submitting ? null : () => _removeOption(i),
                      icon: const Icon(Icons.remove_circle_outline, size: 20),
                    ),
                ],
              ),
            ],
            if (_optionsErr != null) ...[
              const SizedBox(height: 6),
              Text(
                _optionsErr!,
                style: TextStyle(color: scheme.error, fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ],
            if (_apiErr != null) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: scheme.errorContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _apiErr!,
                  style: TextStyle(color: scheme.onErrorContainer, fontSize: 12),
                ),
              ),
            ],
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: const Key('submit_new_poll_btn'),
                onPressed: _submitting ? null : _submit,
                icon: _submitting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.publish),
                label: Text(_submitting ? 'กำลังสร้างโพล...' : 'เปิดโพลให้ชุมชนโหวต'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
