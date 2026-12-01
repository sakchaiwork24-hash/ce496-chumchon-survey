import 'package:chumchon_survey/services/local_storage_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('LocalStorageService (Persistent across restarts)', () {
    test('bookmarks persist across separate service instances', () async {
      final s1 = LocalStorageService();
      await s1.toggleSurveyBookmark('3');
      await s1.toggleSurveyBookmark('7');

      // Simulate cold restart with fresh service instance
      final s2 = LocalStorageService();
      expect(await s2.getBookmarkedSurveyIds(), {'3', '7'});

      await s2.toggleSurveyBookmark('3');
      expect(await s2.getBookmarkedSurveyIds(), {'7'});
    });

    test('survey draft auto-save restores and clears properly', () async {
      final s1 = LocalStorageService();
      await s1.saveSurveyDraft('1', rating: 4, comment: 'ควรเพิ่มไฟทางเดิน');

      final s2 = LocalStorageService();
      final restored = await s2.getSurveyDraft('1');
      expect(restored.hasContent, isTrue);
      expect(restored.rating, 4);
      expect(restored.comment, 'ควรเพิ่มไฟทางเดิน');

      await s2.clearSurveyDraft('1');
      final afterClear = await s2.getSurveyDraft('1');
      expect(afterClear.hasContent, isFalse);
    });

    test('issue draft and vote guards persist reliably', () async {
      final s1 = LocalStorageService();
      await s1.saveIssueDraft(
        const IssueDraft(
          surveyId: '2',
          title: 'ซ่อมฝาท่อชำรุด',
          description: 'หน้าปากซอย 4',
          priority: 'high',
        ),
      );
      await s1.markIssueUpvoted('5');
      await s1.markPollVoted('9', 1);

      final s2 = LocalStorageService();
      final draft = await s2.getIssueDraft();
      expect(draft.title, 'ซ่อมฝาท่อชำรุด');
      expect(draft.priority, 'high');
      expect(await s2.getUpvotedIssueIds(), {'5'});
      expect(await s2.getPollVotes(), {'9': 1});

      await s2.clearAllLocalData();
      expect(await s2.getUpvotedIssueIds(), isEmpty);
      expect(await s2.getPollVotes(), isEmpty);
      expect((await s2.getIssueDraft()).hasContent, isFalse);
    });
  });
}
