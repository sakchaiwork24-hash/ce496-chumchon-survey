import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class SurveyDraft {
  const SurveyDraft({this.rating, this.comment = ''});

  final int? rating;
  final String comment;

  bool get hasContent => rating != null || comment.trim().isNotEmpty;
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

/// Persistent local device storage using `shared_preferences`.
/// Works seamlessly on both Android (`SharedPreferences`) and Chrome Web (`localStorage`).
///
/// Stores 3 genuinely useful user-facing datasets that survive app restarts:
/// 1. Bookmarked survey IDs (Feature 1)
/// 2. Auto-saved in-progress drafts for survey responses & new issue forms (Features 2 & 3)
/// 3. Local vote/submission history to prevent duplicate voting & track participation (Features 2, 3 & 4)
class LocalStorageService {
  static const _kBookmarks = 'ce496_bookmarked_surveys';
  static const _kUpvotedIssues = 'ce496_upvoted_issues';
  static const _kSubmittedSurveys = 'ce496_submitted_surveys';
  static const _kPollVotes = 'ce496_poll_votes_json';
  static const _kSurveyDraftPrefix = 'ce496_survey_draft_';
  static const _kIssueDraft = 'ce496_issue_draft_json';
  static const _kTeamIdOverride = 'ce496_team_id_override';

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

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

  // ---- 2. Survey Response Auto-Save Drafts ----
  Future<SurveyDraft> getSurveyDraft(String surveyId) async {
    final prefs = await _prefs;
    final raw = prefs.getString('$_kSurveyDraftPrefix$surveyId');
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
    required int? rating,
    required String comment,
  }) async {
    final prefs = await _prefs;
    final key = '$_kSurveyDraftPrefix$surveyId';
    if (rating == null && comment.trim().isEmpty) {
      await prefs.remove(key);
      return;
    }
    await prefs.setString(
      key,
      jsonEncode({'rating': rating, 'comment': comment}),
    );
  }

  Future<void> clearSurveyDraft(String surveyId) async {
    final prefs = await _prefs;
    await prefs.remove('$_kSurveyDraftPrefix$surveyId');
  }

  // ---- 3. New Issue Auto-Save Draft ----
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

  // ---- 4. Vote Guards & Participation History ----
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
