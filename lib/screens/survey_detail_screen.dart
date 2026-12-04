import 'package:material_ui/material_ui.dart';

import '../models/common_models.dart';
import '../models/issue.dart';
import '../models/survey.dart';
import '../models/survey_result.dart';
import '../services/api_service.dart';
import '../services/local_storage_service.dart';
import '../widgets/state_views.dart';

/// Feature 2: ทำแบบสำรวจหลายคำถาม + ร่างอัตโนมัติ + แก้ไข/ลบคำตอบของตัวเอง
/// พร้อม Layer-1 Per-Section Fault Isolation (โหลด 4 resources แยกอิสระ
/// หาก /results หรือ /issues พัง ส่วนคำถามและฟอร์มตอบยังคงใช้งานได้ปกติ!).
class SurveyDetailScreen extends StatefulWidget {
  const SurveyDetailScreen({
    super.key,
    required this.survey,
    required this.api,
    required this.storage,
    this.onOpenDiagnostics,
  });

  final Survey survey;
  final CommunitySurveyApiService api;
  final LocalStorageService storage;
  final VoidCallback? onOpenDiagnostics;

  @override
  State<SurveyDetailScreen> createState() => _SurveyDetailScreenState();
}

class _SurveyDetailScreenState extends State<SurveyDetailScreen> {
  final TextEditingController _commentCtrl = TextEditingController();

  // Layer-1: 4 independent SectionStates instead of all-or-nothing Future.wait!
  SectionState<List<SurveyQuestion>> _questionsSec = const SectionState(
    sectionName: 'ชุดคำถามแบบสำรวจ',
    endpoint: 'GET /community-surveys/questions',
  );
  SectionState<List<SurveyResponseItem>> _responsesSec = const SectionState(
    sectionName: 'คำตอบจากเซิร์ฟเวอร์',
    endpoint: 'GET /community-surveys/responses',
  );
  SectionState<List<CommunityIssue>> _issuesSec = const SectionState(
    sectionName: 'ประเด็นชุมชนที่เกี่ยวข้อง',
    endpoint: 'GET /community-surveys/issues',
  );
  SectionState<List<SurveyResult>> _resultsSec = const SectionState(
    sectionName: 'สรุปคะแนนเฉลี่ย (/results)',
    endpoint: 'GET /community-surveys/results',
  );

  bool _isBookmarked = false;
  Set<String> _myResponseIds = const {};
  int _activeQuestionIndex = 0;

  int? _selectedRating;
  String? _ratingFieldError;
  bool _draftRestored = false;
  bool _draftSavedIndicator = false;
  bool _isSubmitting = false;
  String? _submitError;
  String? _verifiedResponseId;
  bool _mutated = false;

  @override
  void initState() {
    super.initState();
    _loadAllSections();
  }

  @override
  void dispose() {
    _commentCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAllSections() async {
    await Future.wait([
      _loadLocalMeta(),
      _loadQuestions(),
      _loadResponses(),
      _loadLinkedIssues(),
      _loadLinkedResults(),
    ]);
  }

  Future<void> _loadLocalMeta() async {
    final bm = await widget.storage.getBookmarkedSurveyIds();
    final myIds = await widget.storage.getMyResponseIds();
    if (!mounted) return;
    setState(() {
      _isBookmarked = bm.contains(widget.survey.id);
      _myResponseIds = myIds;
    });
  }

  Future<void> _loadQuestions() async {
    setState(() => _questionsSec = _questionsSec.asLoading());
    try {
      final res = await widget.api.fetchQuestionsDetailed(
        surveyId: widget.survey.id,
        screen: 'SurveyDetailScreen',
        section: _questionsSec.sectionName,
      );
      if (!mounted) return;
      setState(() {
        _questionsSec = _questionsSec.asLoaded(res.items, issues: res.issues);
        if (_activeQuestionIndex >= res.items.length) {
          _activeQuestionIndex = 0;
        }
      });
      await _restoreDraftForCurrentQuestion();
    } catch (e) {
      if (!mounted) return;
      setState(() => _questionsSec = _questionsSec.asFailed(e));
    }
  }

  Future<void> _loadResponses() async {
    setState(() => _responsesSec = _responsesSec.asLoading());
    try {
      final res = await widget.api.fetchResponsesDetailed(
        surveyId: widget.survey.id,
        screen: 'SurveyDetailScreen',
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

  Future<void> _loadLinkedIssues() async {
    setState(() => _issuesSec = _issuesSec.asLoading());
    try {
      final res = await widget.api.fetchIssuesDetailed(
        surveyId: widget.survey.id,
        screen: 'SurveyDetailScreen',
        section: _issuesSec.sectionName,
      );
      if (!mounted) return;
      setState(() {
        _issuesSec = _issuesSec.asLoaded(res.items, issues: res.issues);
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _issuesSec = _issuesSec.asFailed(e));
    }
  }

  Future<void> _loadLinkedResults() async {
    setState(() => _resultsSec = _resultsSec.asLoading());
    try {
      final res = await widget.api.fetchResultsDetailed(
        surveyId: widget.survey.id,
        screen: 'SurveyDetailScreen',
        section: _resultsSec.sectionName,
      );
      if (!mounted) return;
      setState(() {
        _resultsSec = _resultsSec.asLoaded(res.items, issues: res.issues);
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _resultsSec = _resultsSec.asFailed(e));
    }
  }

  SurveyQuestion? get _currentQuestion {
    final list = _questionsSec.data;
    if (list == null || list.isEmpty) return null;
    final safeIdx = _activeQuestionIndex.clamp(0, list.length - 1);
    return list[safeIdx];
  }

  Future<void> _restoreDraftForCurrentQuestion() async {
    final q = _currentQuestion;
    final draft = await widget.storage.getSurveyDraft(
      widget.survey.id,
      questionId: q?.id,
    );
    if (!mounted) return;
    if (_selectedRating == null && _commentCtrl.text.isEmpty && draft.hasContent) {
      setState(() {
        _selectedRating = draft.rating;
        _commentCtrl.text = draft.comment;
        _draftRestored = true;
      });
    }
  }

  Future<void> _switchQuestion(int index) async {
    if (index == _activeQuestionIndex) return;
    await _persistDraft();
    setState(() {
      _activeQuestionIndex = index;
      _selectedRating = null;
      _commentCtrl.clear();
      _ratingFieldError = null;
      _submitError = null;
      _draftRestored = false;
      _draftSavedIndicator = false;
    });
    await _restoreDraftForCurrentQuestion();
  }

  Future<void> _persistDraft() async {
    final q = _currentQuestion;
    await widget.storage.saveSurveyDraft(
      widget.survey.id,
      questionId: q?.id,
      rating: _selectedRating,
      comment: _commentCtrl.text,
    );
    if (!mounted) return;
    setState(() => _draftSavedIndicator = true);
  }

  Future<void> _toggleBookmark() async {
    final updated = await widget.storage.toggleSurveyBookmark(widget.survey.id);
    if (!mounted) return;
    setState(() => _isBookmarked = updated.contains(widget.survey.id));
  }

  Future<void> _submit(SurveyQuestion question) async {
    if (_isSubmitting) return;
    if (widget.survey.status.toLowerCase() == 'closed') {
      setState(() {
        _submitError = 'แบบสำรวจนี้ปิดรับคำตอบแล้ว ไม่สามารถส่งคำตอบเพิ่มเติมได้';
      });
      return;
    }
    if (question.requiredField && _selectedRating == null) {
      setState(() {
        _ratingFieldError =
            'กรุณาเลือกคะแนนความพึงพอใจ (${question.minimum}–${question.maximum}) ก่อนส่งคำตอบ';
      });
      return;
    }

    setState(() {
      _isSubmitting = true;
      _ratingFieldError = null;
      _submitError = null;
      _verifiedResponseId = null;
    });

    try {
      final created = await widget.api.submitResponse(
        survey: widget.survey,
        question: question,
        rating: _selectedRating ?? question.minimum,
        comment: _commentCtrl.text,
      );

      await widget.storage.clearSurveyDraft(widget.survey.id, questionId: question.id);
      await widget.storage.markSurveySubmitted(widget.survey.id);
      final nextMyIds = await widget.storage.addMyResponseId(created.id);

      // Re-fetch responses from server to verify persistence (criteria.pdf p. 4)
      final refreshed = await widget.api.fetchResponsesDetailed(
        surveyId: widget.survey.id,
        screen: 'SurveyDetailScreen',
        section: _responsesSec.sectionName,
      );
      final verified = refreshed.items.any((r) => r.id == created.id);

      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _selectedRating = null;
        _commentCtrl.clear();
        _draftRestored = false;
        _draftSavedIndicator = false;
        _myResponseIds = nextMyIds;
        _responsesSec = _responsesSec.asLoaded(
          refreshed.items.reversed.toList(),
          issues: refreshed.issues,
        );
        _verifiedResponseId = created.id;
        _mutated = true;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            verified
                ? 'ส่งคำตอบและตรวจสอบพบใน API แล้ว (รหัส #${created.id})'
                : 'ส่งคำตอบสำเร็จ (รหัส #${created.id})',
          ),
        ),
      );
    } catch (e) {
      await _persistDraft();
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _submitError =
            'บันทึกคำตอบไม่สำเร็จ: $e\n(ระบบเก็บคะแนนและข้อความที่คุณกรอกไว้ครบถ้วน สามารถกดส่งใหม่ได้)';
      });
    }
  }

  Future<void> _openAddQuestionDialog() async {
    final titleCtrl = TextEditingController();
    String? err;
    bool saving = false;

    final added = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('เพิ่มคำถามในแบบสำรวจนี้'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                key: const Key('add_question_title_field'),
                controller: titleCtrl,
                enabled: !saving,
                decoration: InputDecoration(
                  labelText: 'ข้อความคำถามใหม่ (สเกล 1–5) *',
                  hintText: 'เช่น ความพึงพอใจต่อความถี่ในการจัดเก็บขยะ',
                  errorText: err,
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx, false),
              child: const Text('ยกเลิก'),
            ),
            FilledButton(
              key: const Key('confirm_add_question_btn'),
              onPressed: saving
                  ? null
                  : () async {
                      if (titleCtrl.text.trim().length < 4) {
                        setDlg(() => err = 'กรุณาระบุคำถามอย่างน้อย 4 ตัวอักษร');
                        return;
                      }
                      setDlg(() {
                        saving = true;
                        err = null;
                      });
                      try {
                        await widget.api.createQuestion(
                          survey: widget.survey,
                          title: titleCtrl.text,
                          description: '',
                          screen: 'SurveyDetailScreen',
                        );
                        if (ctx.mounted) Navigator.pop(ctx, true);
                      } catch (e) {
                        setDlg(() {
                          saving = false;
                          err = 'เพิ่มคำถามไม่สำเร็จ: $e';
                        });
                      }
                    },
              child: Text(saving ? 'กำลังบันทึก...' : 'เพิ่มคำถาม'),
            ),
          ],
        ),
      ),
    );
    titleCtrl.dispose();
    if (added == true) {
      await _loadQuestions();
      if (mounted) {
        setState(() {
          _activeQuestionIndex = (_questionsSec.data?.length ?? 1) - 1;
          _mutated = true;
        });
      }
    }
  }

  Future<void> _openEditResponseDialog(SurveyResponseItem resp) async {
    int editRating = resp.rating.clamp(1, 5);
    final editCtrl = TextEditingController(text: resp.comment);
    String? err;
    bool saving = false;

    final updated = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text('แก้ไขคำตอบ (#${resp.id})'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('คะแนนใหม่ (1–5):'),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                children: [
                  for (var v = 1; v <= 5; v++)
                    ChoiceChip(
                      label: Text('$v'),
                      selected: editRating == v,
                      onSelected: saving ? null : (_) => setDlg(() => editRating = v),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                key: const Key('edit_response_comment_field'),
                controller: editCtrl,
                enabled: !saving,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: 'ความคิดเห็นที่แก้ไข',
                  errorText: err,
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx, false),
              child: const Text('ยกเลิก'),
            ),
            FilledButton(
              key: const Key('confirm_edit_response_btn'),
              onPressed: saving
                  ? null
                  : () async {
                      setDlg(() {
                        saving = true;
                        err = null;
                      });
                      try {
                        await widget.api.updateResponse(
                          existing: resp,
                          rating: editRating,
                          comment: editCtrl.text,
                        );
                        if (ctx.mounted) Navigator.pop(ctx, true);
                      } catch (e) {
                        setDlg(() {
                          saving = false;
                          err = 'แก้ไขไม่สำเร็จ: $e';
                        });
                      }
                    },
              child: Text(saving ? 'กำลังบันทึก...' : 'บันทึกการแก้ไข'),
            ),
          ],
        ),
      ),
    );
    // Defer disposal until the AlertDialog's pop/reverse transition has
    // fully finished — disposing right away races its exit animation
    // (which spans several frames) and throws "used after being disposed"
    // on the still-animating text field.
    Future.delayed(const Duration(milliseconds: 400), editCtrl.dispose);
    if (updated == true) {
      await _loadResponses();
      if (!mounted) return;
      setState(() => _mutated = true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('อัปเดตคำตอบ #${resp.id} ผ่าน PATCH /responses แล้ว')),
      );
    }
  }

  Future<void> _confirmDeleteResponse(SurveyResponseItem resp) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('ยืนยันลบคำตอบนี้?'),
        content: Text('ต้องการลบคำตอบ #${resp.id} ออกจากเซิร์ฟเวอร์หรือไม่?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('ยกเลิก'),
          ),
          FilledButton(
            key: const Key('confirm_delete_response_btn'),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('ลบคำตอบ'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      await widget.api.deleteResponse(resp.id);
      final nextMyIds = await widget.storage.removeMyResponseId(resp.id);
      await _loadResponses();
      if (!mounted) return;
      setState(() {
        _myResponseIds = nextMyIds;
        if (_verifiedResponseId == resp.id) _verifiedResponseId = null;
        _mutated = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('ลบคำตอบ #${resp.id} ออกจาก API เรียบร้อยแล้ว')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Theme.of(context).colorScheme.error,
          content: Text('ลบคำตอบไม่สำเร็จ: $e'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final questions = _questionsSec.data ?? const <SurveyQuestion>[];
    final responses = _responsesSec.data ?? const <SurveyResponseItem>[];
    final liveAvg = responses.isEmpty
        ? null
        : responses.fold<int>(0, (s, r) => s + r.rating) / responses.length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('ทำแบบสำรวจชุมชน'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context, _mutated),
        ),
        actions: [
          if (widget.onOpenDiagnostics != null)
            IconButton(
              tooltip: 'ดู Error Diagnostics Log',
              onPressed: widget.onOpenDiagnostics,
              icon: const Icon(Icons.bug_report_outlined),
            ),
          IconButton(
            tooltip: _isBookmarked ? 'ยกเลิกปักหมุด' : 'ปักหมุดแบบสำรวจ',
            onPressed: _toggleBookmark,
            icon: Icon(_isBookmarked ? Icons.bookmark : Icons.bookmark_border),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadAllSections,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            MediaHeaderBanner(
              media: widget.survey.media,
              apiBaseUrl: widget.api.baseUrl,
              fallbackIcon: Icons.location_city_outlined,
              fallbackLabel:
                  '${widget.survey.location.name} • แบบสำรวจ #${widget.survey.id}',
            ),
            const SizedBox(height: 12),
            Text(
              widget.survey.title,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            if (widget.survey.description.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(widget.survey.description),
            ],
            const SizedBox(height: 8),
            if (widget.survey.location.address.isNotEmpty)
              Text(
                'พื้นที่: ${widget.survey.location.address}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
              ),
            const SizedBox(height: 12),

            // ---- Section 1 & 2: Linked Context (/results & /issues) ISOLATED ----
            _buildLinkedContextSection(scheme),

            const Divider(height: 24),

            // ---- Section 3: Questions Form ISOLATED ----
            if (_questionsSec.loading && questions.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 28),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_questionsSec.hasError && questions.isEmpty)
              SectionErrorBanner(
                sectionName: _questionsSec.sectionName,
                endpoint: _questionsSec.endpoint,
                error: _questionsSec.error!,
                onRetry: _loadQuestions,
                onInspectLog: widget.onOpenDiagnostics,
              )
            else ...[
              if (_questionsSec.hasPartialIssues)
                PartialParseWarningBanner(
                  sectionName: _questionsSec.sectionName,
                  validCount: questions.length,
                  issues: _questionsSec.itemIssues,
                  onInspectLog: widget.onOpenDiagnostics,
                ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'คำถามแบบสำรวจ (${questions.length} ข้อ)',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                  ),
                  TextButton.icon(
                    key: const Key('add_survey_question_btn'),
                    onPressed: _openAddQuestionDialog,
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text('เพิ่มคำถาม'),
                  ),
                ],
              ),
              if (questions.length > 1) ...[
                const SizedBox(height: 4),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (var i = 0; i < questions.length; i++) ...[
                        ChoiceChip(
                          label: Text('ข้อ ${i + 1}: ${questions[i].title}',
                              overflow: TextOverflow.ellipsis),
                          selected: _activeQuestionIndex == i,
                          onSelected: (_) => _switchQuestion(i),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 8),
              ],
              if (questions.isEmpty)
                EmptyStateView(
                  icon: Icons.help_outline,
                  title: 'ไม่พบคำถามของแบบสำรวจนี้',
                  message: 'สามารถเพิ่มคำถามใหม่หรือกดโหลดคำถามอีกครั้งได้',
                  actionLabel: 'โหลดคำถามใหม่',
                  onAction: _loadQuestions,
                )
              else
                _buildQuestionForm(_currentQuestion!),
            ],

            const SizedBox(height: 20),

            // ---- Section 4: Server Responses ISOLATED ----
            Row(
              children: [
                Expanded(
                  child: Text(
                    liveAvg == null
                        ? 'คำตอบที่บันทึกในเซิร์ฟเวอร์ (${responses.length})'
                        : 'คำตอบในเซิร์ฟเวอร์ (${responses.length} • เฉลี่ย ${liveAvg.toStringAsFixed(2)}/5)',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                ),
                IconButton(
                  tooltip: 'รีเฟรชคำตอบจาก API',
                  onPressed: _loadResponses,
                  icon: const Icon(Icons.refresh, size: 20),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (_responsesSec.loading && responses.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_responsesSec.hasError && responses.isEmpty)
              SectionErrorBanner(
                sectionName: _responsesSec.sectionName,
                endpoint: _responsesSec.endpoint,
                error: _responsesSec.error!,
                onRetry: _loadResponses,
                onInspectLog: widget.onOpenDiagnostics,
              )
            else ...[
              if (_responsesSec.hasPartialIssues)
                PartialParseWarningBanner(
                  sectionName: _responsesSec.sectionName,
                  validCount: responses.length,
                  issues: _responsesSec.itemIssues,
                  onInspectLog: widget.onOpenDiagnostics,
                ),
              if (responses.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(
                      'ยังไม่มีคำตอบสำหรับแบบสำรวจนี้ เป็นคนแรกที่ร่วมประเมินได้เลย',
                    ),
                  ),
                )
              else
                for (final resp in responses)
                  _buildResponseCard(resp, scheme),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildResponseCard(SurveyResponseItem resp, ColorScheme scheme) {
    final isMine =
        _myResponseIds.contains(resp.id) || resp.id == _verifiedResponseId;
    return Card(
      color: resp.id == _verifiedResponseId
          ? scheme.primaryContainer.withAlpha(140)
          : null,
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              backgroundColor: scheme.primary,
              foregroundColor: scheme.onPrimary,
              child: Text('${resp.rating}'),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    resp.comment.isNotEmpty ? resp.comment : resp.title,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'คะแนน ${resp.rating}/5 • รหัส #${resp.id}'
                    '${resp.id == _verifiedResponseId ? ' (เพิ่งบันทึกและตรวจสอบจาก API แล้ว)' : ''}',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                  ),
                  if (isMine) ...[
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      children: [
                        OutlinedButton.icon(
                          key: Key('edit_response_${resp.id}'),
                          onPressed: () => _openEditResponseDialog(resp),
                          icon: const Icon(Icons.edit_outlined, size: 15),
                          label: const Text('แก้ไข'),
                          style: OutlinedButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                          ),
                        ),
                        TextButton.icon(
                          key: Key('delete_response_${resp.id}'),
                          onPressed: () => _confirmDeleteResponse(resp),
                          icon: Icon(Icons.delete_outline,
                              size: 15, color: scheme.error),
                          label: Text('ลบ', style: TextStyle(color: scheme.error)),
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLinkedContextSection(ColorScheme scheme) {
    final resultsList = _resultsSec.data ?? const <SurveyResult>[];
    final issuesList = _issuesSec.data ?? const <CommunityIssue>[];
    final result = resultsList.isNotEmpty ? resultsList.first : null;
    final topIssue = issuesList.isNotEmpty ? issuesList.first : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_resultsSec.hasError)
          SectionErrorBanner(
            sectionName: _resultsSec.sectionName,
            endpoint: _resultsSec.endpoint,
            error: _resultsSec.error!,
            onRetry: _loadLinkedResults,
            onInspectLog: widget.onOpenDiagnostics,
          ),
        if (_issuesSec.hasError)
          SectionErrorBanner(
            sectionName: _issuesSec.sectionName,
            endpoint: _issuesSec.endpoint,
            error: _issuesSec.error!,
            onRetry: _loadLinkedIssues,
            onInspectLog: widget.onOpenDiagnostics,
          ),
        if (result != null || issuesList.isNotEmpty)
          Card(
            color: scheme.secondaryContainer.withAlpha(110),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.hub_outlined,
                          size: 18, color: scheme.onSecondaryContainer),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'ความเชื่อมโยงกับข้อมูลอื่นของแบบสำรวจนี้',
                          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                                color: scheme.onSecondaryContainer,
                                fontWeight: FontWeight.bold,
                              ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      if (result != null)
                        StatusPill(
                          label:
                              'คะแนนเฉลี่ย ${result.averageRating.toStringAsFixed(1)}/${result.scaleMaximum} (${result.totalResponses} คน)',
                          color: scheme.primary,
                          icon: Icons.star_rounded,
                        ),
                      if (!_issuesSec.hasError)
                        StatusPill(
                          label: 'ประเด็นชุมชนที่เกี่ยวข้อง ${issuesList.length} เรื่อง',
                          color: Colors.deepOrange,
                          icon: Icons.campaign_outlined,
                        ),
                    ],
                  ),
                  if (topIssue != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      'ประเด็นเด่น: ${topIssue.title} (${topIssue.voteCount} โหวต)',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: scheme.onSecondaryContainer,
                          ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildQuestionForm(SurveyQuestion q) {
    final scheme = Theme.of(context).colorScheme;
    final isClosed = widget.survey.status.toLowerCase() == 'closed';
    final scaleValues = List<int>.generate(
      q.maximum - q.minimum + 1,
      (i) => q.minimum + i,
    );
    final minLabel = q.labels[q.minimum.toString()] ?? 'น้อยที่สุด';
    final maxLabel = q.labels[q.maximum.toString()] ?? 'มากที่สุด';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    q.title,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                ),
                if (q.requiredField)
                  const StatusPill(label: 'จำเป็น', color: Colors.redAccent),
              ],
            ),
            if (q.description.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                q.description,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
              ),
            ],
            if (isClosed) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  'แบบสำรวจนี้ปิดรับคำตอบแล้ว สามารถเปิดรับอีกครั้งได้ที่หน้าหลักแบบสำรวจ',
                  style: TextStyle(fontSize: 12),
                ),
              ),
            ],
            if (_draftRestored) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.amber.withAlpha(45),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.restore, size: 16, color: Colors.orange),
                    SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'กู้คืนร่างคำตอบที่คุณกรอกค้างไว้จากเครื่องอัตโนมัติ',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final val in scaleValues)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: ChoiceChip(
                        showCheckmark: false,
                        label: Center(
                          child: Text(
                            '$val',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                        selected: _selectedRating == val,
                        onSelected: (_isSubmitting || isClosed)
                            ? null
                            : (_) {
                                setState(() {
                                  _selectedRating = val;
                                  _ratingFieldError = null;
                                  _submitError = null;
                                });
                                _persistDraft();
                              },
                      ),
                    ),
                  ),
              ],
            ),
            if (_ratingFieldError != null) ...[
              const SizedBox(height: 6),
              Text(
                _ratingFieldError!,
                style: TextStyle(color: scheme.error, fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ],
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    '${q.minimum} = $minLabel',
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ),
                Expanded(
                  child: Text(
                    '${q.maximum} = $maxLabel',
                    style: Theme.of(context).textTheme.labelSmall,
                    textAlign: TextAlign.end,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _commentCtrl,
              enabled: !_isSubmitting && !isClosed,
              maxLines: 3,
              onChanged: (_) => _persistDraft(),
              decoration: const InputDecoration(
                labelText: 'ความคิดเห็นหรือข้อเสนอแนะเพิ่มเติม',
                hintText:
                    'พิมพ์ข้อเสนอแนะสำหรับชุมชน (บันทึกร่างอัตโนมัติระหว่างพิมพ์)...',
                border: OutlineInputBorder(),
              ),
            ),
            if (_draftSavedIndicator) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  Icon(Icons.save_outlined, size: 14, color: scheme.primary),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      'บันทึกร่างไว้บนเครื่องแล้ว',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: scheme.primary,
                          ),
                    ),
                  ),
                ],
              ),
            ],
            if (_submitError != null) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: scheme.errorContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  _submitError!,
                  style: TextStyle(color: scheme.onErrorContainer, fontSize: 13),
                ),
              ),
            ],
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: const Key('submit_survey_response_btn'),
                onPressed: (_isSubmitting || isClosed) ? null : () => _submit(q),
                icon: _isSubmitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.send),
                label: Text(
                  _isSubmitting ? 'กำลังส่งคำตอบไปยัง API...' : 'ส่งคำตอบแบบสำรวจ',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
