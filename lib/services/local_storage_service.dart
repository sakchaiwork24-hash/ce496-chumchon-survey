import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class SurveyDraft {
  const SurveyDraft({this.rating, this.comment = ''});

  final int? rating;
  final String comment;

  bool get hasContent => rating != null || comment.trim().isNotEmpty;
}

class NewSurveyDraft {
  const NewSurveyDraft({
    this.title = '',
    this.description = '',
    this.communityName = 'ชุมชนบ้านสวนสุข',
    this.endsOn = '2026-12-31',
    this.anonymous = true,
    this.questionTitle = '',
    this.minLabel = 'ควรปรับปรุงมาก',
    this.maxLabel = 'พึงพอใจมาก',
  });

  final String title;
  final String description;
  final String communityName;
  final String endsOn;
  final bool anonymous;
  final String questionTitle;
  final String minLabel;
  final String maxLabel;

  bool get hasContent =>
      title.trim().isNotEmpty ||
      description.trim().isNotEmpty ||
      questionTitle.trim().isNotEmpty;
}

class IssueDraft {
  const IssueDraft({
    this.surveyId = '',
    this.title = '',
    this.description = '',
    this.priority = 'medium',
  });

  final String surveyId;
  final String title;
  final String description;
  final String priority;

  bool get hasContent => title.trim().isNotEmpty || description.trim().isNotEmpty;
}

class NewPollDraft {
  const NewPollDraft({
    this.issueId = '',
    this.title = '',
    this.description = '',
    this.options = const ['', ''],
    this.closesOn = '2026-12-31',
  });

  final String issueId;
  final String title;
  final String description;
  final List<String> options;
  final String closesOn;

  bool get hasContent =>
      title.trim().isNotEmpty ||
      description.trim().isNotEmpty ||
      options.any((o) => o.trim().isNotEmpty);
}

/// Persistent local device storage using `shared_preferences`.
/// Works seamlessly on both Android (`SharedPreferences`) and Chrome Web (`localStorage`).
///
/// Stores 4 genuinely useful user-facing datasets that survive app restarts:
/// 1. Bookmarked survey IDs (Feature 1)
/// 2. Auto-saved in-progress drafts (New Survey, Survey Responses, New Issue, New Poll)
/// 3. Local vote/submission history to prevent duplicate voting & track participation
/// 4. Own submitted response IDs so users can edit/delete their own answers (Feature 2)
class LocalStorageService {
  static const _kBookmarks = 'ce496_bookmarked_surveys';
  static const _kUpvotedIssues = 'ce496_upvoted_issues';
  static const _kSubmittedSurveys = 'ce496_submitted_surveys';
  static const _kMyResponseIds = 'ce496_my_response_ids';
  static const _kPollVotes = 'ce496_poll_votes_json';
  static const _kSurveyDraftPrefix = 'ce496_survey_draft_';
  static const _kNewSurveyDraft = 'ce496_new_survey_draft_json';
  static const _kIssueDraft = 'ce496_issue_draft_json';
  static const _kNewPollDraft = 'ce496_new_poll_draft_json';
  static const _kTeamIdOverride = 'ce496_team_id_override';

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  String _surveyDraftKey(String surveyId, {String? questionId}) {
    if (questionId == null || questionId.isEmpty) {
      return '$_kSurveyDraftPrefix$surveyId';
    }
    return '$_kSurveyDraftPrefix${surveyId}_q_$questionId';
  }

  // ---- 1. Bookmarks ----
  Future<Set<String>> getBookmarkedSurveyIds() async {
    final prefs = await _prefs;
    return (prefs.getStringList(_kBookmarks) ?? const <String>[]).toSet();
  }

  Future<Set<String>> toggleSurveyBookmark(String surveyId) async {
    final prefs = await _prefs;
    final current = (prefs.getStringList(_kBookmarks) ?? const <String>[]).toSet();
    if (current.contains(surveyId)) {
      current.remove(surveyId);
    } else {
      current.add(surveyId);
    }
    await prefs.setStringList(_kBookmarks, current.toList()..sort());
    return current;
  }

  // ---- 2. Survey Response Auto-Save Drafts (Single & Multi-Question) ----
  Future<SurveyDraft> getSurveyDraft(String surveyId, {String? questionId}) async {
    final prefs = await _prefs;
    final raw = prefs.getString(_surveyDraftKey(surveyId, questionId: questionId)) ??
        (questionId != null ? prefs.getString('$_kSurveyDraftPrefix$surveyId') : null);
    if (raw == null || raw.isEmpty) return const SurveyDraft();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final rating = decoded['rating'] is int ? decoded['rating'] as int : null;
        final comment = decoded['comment'] is String ? decoded['comment'] as String : '';
        return SurveyDraft(rating: rating, comment: comment);
      }
    } catch (_) {
      // Corrupted local draft falls back safely to empty draft.
    }
    return const SurveyDraft();
  }

  Future<void> saveSurveyDraft(
    String surveyId, {
    String? questionId,
    required int? rating,
    required String comment,
  }) async {
    final prefs = await _prefs;
    final key = _surveyDraftKey(surveyId, questionId: questionId);
    if (rating == null && comment.trim().isEmpty) {
      await prefs.remove(key);
      if (questionId != null) {
        await prefs.remove('$_kSurveyDraftPrefix$surveyId');
      }
      return;
    }
    final payload = jsonEncode({'rating': rating, 'comment': comment});
    await prefs.setString(key, payload);
    // Keep survey-level indicator key in sync so SurveysTab badge detects drafts fast.
    if (questionId != null && questionId.isNotEmpty) {
      await prefs.setString('$_kSurveyDraftPrefix$surveyId', payload);
    }
  }

  Future<void> clearSurveyDraft(String surveyId, {String? questionId}) async {
    final prefs = await _prefs;
    await prefs.remove(_surveyDraftKey(surveyId, questionId: questionId));
    await prefs.remove('$_kSurveyDraftPrefix$surveyId');
  }

  // ---- 2b. New Survey Creator Draft (Feature 1) ----
  Future<NewSurveyDraft> getNewSurveyDraft() async {
    final prefs = await _prefs;
    final raw = prefs.getString(_kNewSurveyDraft);
    if (raw == null || raw.isEmpty) return const NewSurveyDraft();
    try {
      final d = jsonDecode(raw);
      if (d is Map<String, dynamic>) {
        return NewSurveyDraft(
          title: (d['title'] ?? '').toString(),
          description: (d['description'] ?? '').toString(),
          communityName: (d['communityName'] ?? 'ชุมชนบ้านสวนสุข').toString(),
          endsOn: (d['endsOn'] ?? '2026-12-31').toString(),
          anonymous: d['anonymous'] is bool ? d['anonymous'] as bool : true,
          questionTitle: (d['questionTitle'] ?? '').toString(),
          minLabel: (d['minLabel'] ?? 'ควรปรับปรุงมาก').toString(),
          maxLabel: (d['maxLabel'] ?? 'พึงพอใจมาก').toString(),
        );
      }
    } catch (_) {}
    return const NewSurveyDraft();
  }

  Future<void> saveNewSurveyDraft(NewSurveyDraft draft) async {
    final prefs = await _prefs;
    if (!draft.hasContent) {
      await prefs.remove(_kNewSurveyDraft);
      return;
    }
    await prefs.setString(
      _kNewSurveyDraft,
      jsonEncode({
        'title': draft.title,
        'description': draft.description,
        'communityName': draft.communityName,
        'endsOn': draft.endsOn,
        'anonymous': draft.anonymous,
        'questionTitle': draft.questionTitle,
        'minLabel': draft.minLabel,
        'maxLabel': draft.maxLabel,
      }),
    );
  }

  Future<void> clearNewSurveyDraft() async {
    final prefs = await _prefs;
    await prefs.remove(_kNewSurveyDraft);
  }

  // ---- 3. New Issue Auto-Save Draft (Feature 3) ----
  Future<IssueDraft> getIssueDraft() async {
    final prefs = await _prefs;
    final raw = prefs.getString(_kIssueDraft);
    if (raw == null || raw.isEmpty) return const IssueDraft();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return IssueDraft(
          surveyId: (decoded['surveyId'] ?? '').toString(),
          title: (decoded['title'] ?? '').toString(),
          description: (decoded['description'] ?? '').toString(),
          priority: (decoded['priority'] ?? 'medium').toString(),
        );
      }
    } catch (_) {}
    return const IssueDraft();
  }

  Future<void> saveIssueDraft(IssueDraft draft) async {
    final prefs = await _prefs;
    if (!draft.hasContent) {
      await prefs.remove(_kIssueDraft);
      return;
    }
    await prefs.setString(
      _kIssueDraft,
      jsonEncode({
        'surveyId': draft.surveyId,
        'title': draft.title,
        'description': draft.description,
        'priority': draft.priority,
      }),
    );
  }

  Future<void> clearIssueDraft() async {
    final prefs = await _prefs;
    await prefs.remove(_kIssueDraft);
  }

  // ---- 3b. New Poll Auto-Save Draft (Feature 4) ----
  Future<NewPollDraft> getNewPollDraft() async {
    final prefs = await _prefs;
    final raw = prefs.getString(_kNewPollDraft);
    if (raw == null || raw.isEmpty) return const NewPollDraft();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final rawOpts = decoded['options'];
        final opts = rawOpts is List
            ? rawOpts.map((e) => e.toString()).toList()
            : const <String>['', ''];
        return NewPollDraft(
          issueId: (decoded['issueId'] ?? '').toString(),
          title: (decoded['title'] ?? '').toString(),
          description: (decoded['description'] ?? '').toString(),
          options: opts.length >= 2 ? opts : const ['', ''],
          closesOn: (decoded['closesOn'] ?? '2026-12-31').toString(),
        );
      }
    } catch (_) {}
    return const NewPollDraft();
  }

  Future<void> saveNewPollDraft(NewPollDraft draft) async {
    final prefs = await _prefs;
    if (!draft.hasContent) {
      await prefs.remove(_kNewPollDraft);
      return;
    }
    await prefs.setString(
      _kNewPollDraft,
      jsonEncode({
        'issueId': draft.issueId,
        'title': draft.title,
        'description': draft.description,
        'options': draft.options,
        'closesOn': draft.closesOn,
      }),
    );
  }

  Future<void> clearNewPollDraft() async {
    final prefs = await _prefs;
    await prefs.remove(_kNewPollDraft);
  }

  // ---- 4. Vote Guards, Participation & Own Responses ----
  Future<Set<String>> getUpvotedIssueIds() async {
    final prefs = await _prefs;
    return (prefs.getStringList(_kUpvotedIssues) ?? const <String>[]).toSet();
  }

  Future<Set<String>> markIssueUpvoted(String issueId) async {
    final prefs = await _prefs;
    final current = (prefs.getStringList(_kUpvotedIssues) ?? const <String>[]).toSet();
    current.add(issueId);
    await prefs.setStringList(_kUpvotedIssues, current.toList()..sort());
    return current;
  }

  Future<Map<String, int>> getPollVotes() async {
    final prefs = await _prefs;
    final raw = prefs.getString(_kPollVotes);
    if (raw == null || raw.isEmpty) return <String, int>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        final out = <String, int>{};
        decoded.forEach((k, v) {
          if (v is int) out[k.toString()] = v;
        });
        return out;
      }
    } catch (_) {}
    return <String, int>{};
  }

  Future<Map<String, int>> markPollVoted(String pollId, int optionIndex) async {
    final prefs = await _prefs;
    final current = await getPollVotes();
    current[pollId] = optionIndex;
    await prefs.setString(_kPollVotes, jsonEncode(current));
    return current;
  }

  Future<Set<String>> getSubmittedSurveyIds() async {
    final prefs = await _prefs;
    return (prefs.getStringList(_kSubmittedSurveys) ?? const <String>[]).toSet();
  }

  Future<Set<String>> markSurveySubmitted(String surveyId) async {
    final prefs = await _prefs;
    final current = (prefs.getStringList(_kSubmittedSurveys) ?? const <String>[]).toSet();
    current.add(surveyId);
    await prefs.setStringList(_kSubmittedSurveys, current.toList()..sort());
    return current;
  }

  Future<Set<String>> getMyResponseIds() async {
    final prefs = await _prefs;
    return (prefs.getStringList(_kMyResponseIds) ?? const <String>[]).toSet();
  }

  Future<Set<String>> addMyResponseId(String responseId) async {
    final prefs = await _prefs;
    final current = (prefs.getStringList(_kMyResponseIds) ?? const <String>[]).toSet();
    current.add(responseId);
    await prefs.setStringList(_kMyResponseIds, current.toList()..sort());
    return current;
  }

  Future<Set<String>> removeMyResponseId(String responseId) async {
    final prefs = await _prefs;
    final current = (prefs.getStringList(_kMyResponseIds) ?? const <String>[]).toSet();
    current.remove(responseId);
    await prefs.setStringList(_kMyResponseIds, current.toList()..sort());
    return current;
  }

  // ---- 5. Optional Saved Team ID Override & Reset ----
  Future<String?> getSavedTeamId() async {
    final prefs = await _prefs;
    final v = prefs.getString(_kTeamIdOverride);
    return (v != null && v.trim().isNotEmpty) ? v.trim() : null;
  }

  Future<void> saveTeamId(String teamId) async {
    final prefs = await _prefs;
    final trimmed = teamId.trim();
    if (trimmed.isEmpty) {
      await prefs.remove(_kTeamIdOverride);
    } else {
      await prefs.setString(_kTeamIdOverride, trimmed);
    }
  }

  Future<void> clearAllLocalData() async {
    final prefs = await _prefs;
    final keys = prefs.getKeys().where((k) => k.startsWith('ce496_')).toList();
    for (final k in keys) {
      await prefs.remove(k);
    }
  }
}
