import 'package:material_ui/material_ui.dart';

import '../models/common_models.dart';
import '../models/issue.dart';
import '../models/survey.dart';
import '../models/survey_result.dart';
import '../services/api_service.dart';
import '../services/local_storage_service.dart';
import '../widgets/state_views.dart';

/// Feature 2: ทำแบบสำรวจชุมชนพร้อมบันทึกร่างอัตโนมัติ (Local Draft)
/// และส่งคำตอบจริงผ่าน POST /responses พร้อมโหลดรายการกลับมาตรวจสอบผลได้ทันที
class SurveyDetailScreen extends StatefulWidget {
  const SurveyDetailScreen({
    super.key,
    required this.survey,
    required this.api,
    required this.storage,
  });

  final Survey survey;
  final CommunitySurveyApiService api;
  final LocalStorageService storage;

  @override
  State<SurveyDetailScreen> createState() => _SurveyDetailScreenState();
}

class _SurveyDetailScreenState extends State<SurveyDetailScreen> {
  final TextEditingController _commentCtrl = TextEditingController();
  bool _loading = true;
  Object? _loadError;

  List<SurveyQuestion> _questions = const [];
  List<SurveyResponseItem> _responses = const [];
  List<CommunityIssue> _linkedIssues = const [];
  SurveyResult? _linkedResult;
  bool _isBookmarked = false;

  int? _selectedRating;
  bool _draftRestored = false;
  bool _draftSavedIndicator = false;
  bool _isSubmitting = false;
  String? _submitError;
  String? _verifiedResponseId;
  bool _mutated = false;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  @override
  void dispose() {
    _commentCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final results = await Future.wait([
        widget.api.fetchQuestions(surveyId: widget.survey.id),
        widget.api.fetchResponses(surveyId: widget.survey.id),
        widget.api.fetchIssues(surveyId: widget.survey.id),
        widget.api.fetchResults(surveyId: widget.survey.id),
        widget.storage.getBookmarkedSurveyIds(),
        widget.storage.getSurveyDraft(widget.survey.id),
      ]);
      final questions = results[0] as List<SurveyQuestion>;
      final responses = results[1] as List<SurveyResponseItem>;
      final linkedIssues = results[2] as List<CommunityIssue>;
      final linkedResults = results[3] as List<SurveyResult>;
      final bookmarks = results[4] as Set<String>;
      final draft = results[5] as SurveyDraft;

      if (!mounted) return;
      setState(() {
        _questions = questions;
        _responses = responses.reversed.toList();
        _linkedIssues = linkedIssues;
        _linkedResult = linkedResults.isNotEmpty ? linkedResults.first : null;
        _isBookmarked = bookmarks.contains(widget.survey.id);
        if (_selectedRating == null && _commentCtrl.text.isEmpty && draft.hasContent) {
          _selectedRating = draft.rating;
          _commentCtrl.text = draft.comment;
          _draftRestored = true;
        }
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = e;
        _loading = false;
      });
    }
  }

  Future<void> _persistDraft() async {
    await widget.storage.saveSurveyDraft(
      widget.survey.id,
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
    if (_isSubmitting) return; // Double-submit lock
    if (question.requiredField && _selectedRating == null) {
      setState(() {
        _submitError =
            'กรุณาเลือกคะแนนความพึงพอใจ (${question.minimum}–${question.maximum}) ก่อนส่งคำตอบ';
      });
      return;
    }

    setState(() {
      _isSubmitting = true;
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

      // Clear local draft & mark participation only AFTER server confirms write
      await widget.storage.clearSurveyDraft(widget.survey.id);
      await widget.storage.markSurveySubmitted(widget.survey.id);

      // Re-fetch from server to verify persistence (criteria.pdf p. 4)
      final refreshed = await widget.api.fetchResponses(surveyId: widget.survey.id);
      final verified = refreshed.any((r) => r.id == created.id);

      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _selectedRating = null;
        _commentCtrl.clear();
        _draftRestored = false;
        _draftSavedIndicator = false;
        _responses = refreshed.reversed.toList();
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
      // Write failure: KEEP user's rating & comment AND keep local draft intact!
      await _persistDraft();
      if (!mounted) return;
      final detail = e is ApiException
          ? e.toString()
          : (e is DataFormatException ? e.toString() : e.toString());
      setState(() {
        _isSubmitting = false;
        _submitError =
            'บันทึกคำตอบไม่สำเร็จ: $detail\n(ระบบเก็บคะแนนและข้อความที่คุณกรอกไว้ครบถ้วน สามารถกดส่งใหม่ได้)';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('ทำแบบสำรวจชุมชน'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context, _mutated),
        ),
        actions: [
          IconButton(
            tooltip: _isBookmarked ? 'ยกเลิกปักหมุด' : 'ปักหมุดแบบสำรวจ',
            onPressed: _toggleBookmark,
            icon: Icon(_isBookmarked ? Icons.bookmark : Icons.bookmark_border),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _loadError != null
              ? ErrorRetryView(error: _loadError!, onRetry: _loadAll)
              : RefreshIndicator(
                  onRefresh: _loadAll,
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
                      if (_linkedResult != null || _linkedIssues.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        _buildLinkedContextCard(scheme),
                      ],
                      const Divider(height: 24),
                      if (_questions.isEmpty)
                        EmptyStateView(
                          icon: Icons.help_outline,
                          title: 'ไม่พบคำถามของแบบสำรวจนี้',
                          message: 'ลองโหลดข้อมูลใหม่หรือเลือกแบบสำรวจอื่น',
                          actionLabel: 'โหลดคำถามใหม่',
                          onAction: _loadAll,
                        )
                      else
                        _buildQuestionForm(_questions.first),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'คำตอบที่บันทึกในเซิร์ฟเวอร์ (${_responses.length})',
                              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'รีเฟรชคำตอบจาก API',
                            onPressed: _loadAll,
                            icon: const Icon(Icons.refresh, size: 20),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (_responses.isEmpty)
                        const Card(
                          child: Padding(
                            padding: EdgeInsets.all(16),
                            child: Text(
                              'ยังไม่มีคำตอบสำหรับแบบสำรวจนี้ เป็นคนแรกที่ร่วมประเมินได้เลย',
                            ),
                          ),
                        )
                      else
                        for (final resp in _responses)
                          Card(
                            color: resp.id == _verifiedResponseId
                                ? scheme.primaryContainer.withAlpha(140)
                                : null,
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: scheme.primary,
                                foregroundColor: scheme.onPrimary,
                                child: Text('${resp.rating}'),
                              ),
                              title: Text(
                                resp.comment.isNotEmpty ? resp.comment : resp.title,
                              ),
                              subtitle: Text(
                                'คะแนน ${resp.rating}/5 • รหัส #${resp.id}'
                                '${resp.id == _verifiedResponseId ? ' (เพิ่งบันทึกและตรวจสอบจาก API แล้ว)' : ''}',
                              ),
                            ),
                          ),
                    ],
                  ),
                ),
    );
  }

  Widget _buildLinkedContextCard(ColorScheme scheme) {
    final result = _linkedResult;
    final topIssue = _linkedIssues.isNotEmpty ? _linkedIssues.first : null;
    return Card(
      color: scheme.secondaryContainer.withAlpha(110),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.hub_outlined, size: 18, color: scheme.onSecondaryContainer),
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
                StatusPill(
                  label: 'ประเด็นชุมชนที่เกี่ยวข้อง ${_linkedIssues.length} เรื่อง',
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
    );
  }

  Widget _buildQuestionForm(SurveyQuestion q) {
    final scheme = Theme.of(context).colorScheme;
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
                        onSelected: _isSubmitting
                            ? null
                            : (_) {
                                setState(() {
                                  _selectedRating = val;
                                  _submitError = null;
                                });
                                _persistDraft();
                              },
                      ),
                    ),
                  ),
              ],
            ),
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
              enabled: !_isSubmitting,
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
                onPressed: _isSubmitting ? null : () => _submit(q),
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
