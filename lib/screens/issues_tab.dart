import 'package:material_ui/material_ui.dart';

import '../models/common_models.dart';
import '../models/issue.dart';
import '../models/survey.dart';
import '../services/api_service.dart';
import '../services/local_storage_service.dart';
import '../widgets/state_views.dart';

/// Feature 3: เสนอประเด็นปรับปรุงชุมชน & โหวตสนับสนุน
/// (surveys + issues + POST /issues + PATCH /issues/:id + Local Draft & Vote Guard).
class IssuesTab extends StatefulWidget {
  const IssuesTab({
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
  State<IssuesTab> createState() => _IssuesTabState();
}

class _IssuesTabState extends State<IssuesTab> {
  bool _loading = true;
  Object? _error;

  List<CommunityIssue> _issues = const [];
  List<Survey> _surveys = const [];
  Set<String> _upvotedIds = const {};
  final Set<String> _votingIds = {};

  String _statusFilter = 'all';
  bool _sortByVotes = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void didUpdateWidget(covariant IssuesTab oldWidget) {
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
        widget.api.fetchIssues(),
        widget.api.fetchSurveys(),
        widget.storage.getUpvotedIssueIds(),
      ]);
      if (!mounted) return;
      setState(() {
        _issues = results[0] as List<CommunityIssue>;
        _surveys = results[1] as List<Survey>;
        _upvotedIds = results[2] as Set<String>;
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

  Future<void> _upvote(CommunityIssue issue) async {
    if (_votingIds.contains(issue.id)) return; // Double-submit lock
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
      final refreshed = await widget.api.fetchIssues();
      if (!mounted) return;
      setState(() {
        _votingIds.remove(issue.id);
        _upvotedIds = nextUpvoted;
        _issues = refreshed;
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

  Future<void> _openCreateIssueSheet() async {
    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _CreateIssueSheet(
        api: widget.api,
        storage: widget.storage,
        surveys: _surveys,
      ),
    );
    if (created == true) {
      await _loadData();
      widget.onDataMutated();
    }
  }

  List<CommunityIssue> get _filteredIssues {
    final list = _issues.where((i) {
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
    for (final s in _surveys) {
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

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return ErrorRetryView(error: _error!, onRetry: _loadData);
    }

    final filtered = _filteredIssues;

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('open_create_issue_fab'),
        onPressed: _openCreateIssueSheet,
        icon: const Icon(Icons.add_comment_outlined),
        label: const Text('เสนอประเด็นใหม่'),
      ),
      body: RefreshIndicator(
        onRefresh: _loadData,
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
            Expanded(
              child: filtered.isEmpty
                  ? EmptyStateView(
                      icon: Icons.lightbulb_outline,
                      title: 'ไม่พบประเด็นชุมชนในหมวดนี้',
                      message:
                          'คุณสามารถล้างตัวกรองเพื่อดูทั้งหมด หรือเสนอประเด็นใหม่ให้คณะกรรมการชุมชนได้ทันที',
                      actionLabel:
                          _statusFilter != 'all' ? 'แสดงประเด็นทั้งหมด' : 'เสนอประเด็นใหม่',
                      onAction: _statusFilter != 'all'
                          ? () => setState(() => _statusFilter = 'all')
                          : _openCreateIssueSheet,
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 88),
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final issue = filtered[index];
                        final upvoted = _upvotedIds.contains(issue.id);
                        final busy = _votingIds.contains(issue.id);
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
  });

  final CommunitySurveyApiService api;
  final LocalStorageService storage;
  final List<Survey> surveys;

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
  String? _errorMsg;

  @override
  void initState() {
    super.initState();
    if (widget.surveys.isNotEmpty) {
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
        if (draft.surveyId.isNotEmpty &&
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
    if (_submitting) return; // Double-submit lock
    final title = _titleCtrl.text.trim();
    final desc = _descCtrl.text.trim();
    if (title.length < 4) {
      setState(() => _errorMsg = 'กรุณาระบุหัวข้อประเด็นอย่างน้อย 4 ตัวอักษร');
      return;
    }
    if (desc.isEmpty) {
      setState(() => _errorMsg = 'กรุณากรอกรายละเอียดข้อเสนอเพื่อประกอบการพิจารณา');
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
      // Preserve form text & local draft on write failure!
      await _saveDraft();
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _errorMsg = 'บันทึกข้อเสนอไม่สำเร็จ: $e\n(ข้อมูลที่คุณกรอกยังถูกเก็บไว้ ไม่ต้องพิมพ์ใหม่)';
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
              onChanged: (_) => _saveDraft(),
              decoration: const InputDecoration(
                labelText: 'หัวข้อข้อเสนอ *',
                hintText: 'เช่น เพิ่มไฟส่องสว่างปากซอย 3',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('issue_desc_field'),
              controller: _descCtrl,
              enabled: !_submitting,
              maxLines: 3,
              onChanged: (_) => _saveDraft(),
              decoration: const InputDecoration(
                labelText: 'รายละเอียดปัญหาและข้อเสนอแนะ *',
                hintText: 'อธิบายจุดที่พบปัญหาและแนวทางปรับปรุง...',
                border: OutlineInputBorder(),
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
