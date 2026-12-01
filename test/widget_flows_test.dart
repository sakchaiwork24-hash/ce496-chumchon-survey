import 'dart:convert';

import 'package:chumchon_survey/main.dart';
import 'package:chumchon_survey/models/common_models.dart';
import 'package:chumchon_survey/models/survey.dart';
import 'package:chumchon_survey/screens/dashboard_tab.dart';
import 'package:chumchon_survey/screens/issues_tab.dart';
import 'package:chumchon_survey/screens/polls_tab.dart';
import 'package:chumchon_survey/screens/survey_detail_screen.dart';
import 'package:chumchon_survey/services/api_service.dart';
import 'package:chumchon_survey/services/local_storage_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

http.Response _okJson(Object body, {int status = 200}) => http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  MockClient buildMockBackend({
    List<Map<String, dynamic>>? responsesStore,
    List<Map<String, dynamic>>? issuesStore,
    List<Map<String, dynamic>>? pollsStore,
    bool Function()? shouldFailGet,
    bool malformedGet = false,
    bool emptyGet = false,
  }) {
    final responses = responsesStore ??
        [
          {
            'id': '1',
            'title': 'คำตอบเดิม',
            'description': 'เดิม',
            'survey_id': '1',
            'question_id': '1',
            'rating': 4,
            'comment': 'ทางเดินสะอาดขึ้น',
          }
        ];

    final issues = issuesStore ??
        [
          {
            'id': '1',
            'title': 'เพิ่มถังขยะปลายซอย',
            'description': 'ข้อเสนอเพิ่มจุดทิ้งขยะ',
            'status': 'proposed',
            'priority': 'high',
            'vote_count': 24,
            'survey_id': '1',
            'location': {'name': 'ชุมชนบ้านสวนสุข', 'address': 'ซอย 1'},
          }
        ];

    final polls = pollsStore ??
        [
          {
            'id': '1',
            'title': 'เลือกจุดติดตั้งถังขยะ',
            'description': 'โหวตเลือกจุดติดตั้งที่เหมาะสม',
            'status': 'active',
            'issue_id': '1',
            'options': ['หน้าตลาด', 'ปลายซอย'],
            'vote_counts': [18, 12],
            'closes_on': '2026-12-30',
            'location': {'name': 'ชุมชนบ้านสวนสุข', 'address': 'ซอย 1'},
          }
        ];

    return MockClient((req) async {
      if (req.method == 'GET') {
        if (shouldFailGet != null && shouldFailGet()) {
          return _okJson(
            {'error': {'code': 'DOWN', 'message': 'err'}},
            status: 500,
          );
        }
        if (malformedGet) {
          return http.Response.bytes(utf8.encode('<<<broken>>>'), 200);
        }
        if (emptyGet) {
          return _okJson({'data': [], 'meta': {'total': 0}});
        }

        if (req.url.path.endsWith('/surveys')) {
          return _okJson({
            'data': [
              {
                'id': '1',
                'title': 'สำรวจความสะอาดในซอย',
                'description': 'รายละเอียดแบบสำรวจ',
                'status': 'active',
                'starts_on': '2026-11-01',
                'ends_on': '2026-12-30',
                'anonymous': true,
                'response_count': 42,
                'location': {'name': 'ชุมชนบ้านสวนสุข', 'address': 'ซอย 1'},
              }
            ]
          });
        }
        if (req.url.path.endsWith('/questions')) {
          return _okJson({
            'data': [
              {
                'id': '1',
                'title': 'ความพึงพอใจต่อความสะอาด',
                'description': 'เลือก 1 ถึง 5',
                'survey_id': '1',
                'question_type': 'rating',
                'minimum': 1,
                'maximum': 5,
                'required': true,
                'labels': {'1': 'น้อยมาก', '5': 'มากที่สุด'},
              }
            ]
          });
        }
        if (req.url.path.endsWith('/responses')) {
          return _okJson({'data': responses});
        }
        if (req.url.path.endsWith('/issues')) {
          return _okJson({'data': issues});
        }
        if (req.url.path.endsWith('/polls')) {
          return _okJson({'data': polls});
        }
        if (req.url.path.endsWith('/results')) {
          return _okJson({
            'data': [
              {
                'id': '1',
                'title': 'สรุปคะแนนความสะอาด',
                'survey_id': '1',
                'total_responses': 42,
                'average_rating': 4.1,
                'scale_maximum': 5,
                'location': {'name': 'ชุมชนบ้านสวนสุข', 'address': 'ซอย 1'},
              }
            ]
          });
        }
      }

      if (req.method == 'POST' && req.url.path.endsWith('/responses')) {
        final body = jsonDecode(utf8.decode(req.bodyBytes)) as Map<String, dynamic>;
        final created = {
          ...body,
          'id': '99',
        };
        responses.add(created);
        return _okJson({'data': created}, status: 201);
      }

      if (req.method == 'POST' && req.url.path.endsWith('/issues')) {
        final body = jsonDecode(utf8.decode(req.bodyBytes)) as Map<String, dynamic>;
        final created = {
          ...body,
          'id': '55',
        };
        issues.add(created);
        return _okJson({'data': created}, status: 201);
      }

      if (req.method == 'PATCH' && req.url.path.contains('/issues/')) {
        final id = req.url.pathSegments.last;
        final body = jsonDecode(utf8.decode(req.bodyBytes)) as Map<String, dynamic>;
        final idx = issues.indexWhere((i) => i['id'] == id);
        if (idx >= 0) {
          issues[idx] = {...issues[idx], ...body};
          return _okJson({'data': issues[idx]});
        }
        return _okJson({'error': {'code': 'NOT_FOUND'}}, status: 404);
      }

      if (req.method == 'PATCH' && req.url.path.contains('/polls/')) {
        final id = req.url.pathSegments.last;
        final body = jsonDecode(utf8.decode(req.bodyBytes)) as Map<String, dynamic>;
        final idx = polls.indexWhere((p) => p['id'] == id);
        if (idx >= 0) {
          polls[idx] = {...polls[idx], ...body};
          return _okJson({'data': polls[idx]});
        }
        return _okJson({'error': {'code': 'NOT_FOUND'}}, status: 404);
      }

      return _okJson({'data': {}});
    });
  }

  testWidgets('displays distinct Malformed Data error (not Empty State)', (tester) async {
    final api = CommunitySurveyApiService(
      client: buildMockBackend(malformedGet: true),
      teamId: 'team-2569-0010',
    );
    await tester.pumpWidget(
      ChumchonSurveyApp(apiService: api, storageService: LocalStorageService()),
    );
    await tester.pumpAndSettle();

    expect(find.text('ข้อมูลจาก API ผิดรูปแบบ'), findsOneWidget);
    expect(find.text('ลองใหม่อีกครั้ง'), findsOneWidget);
  });

  testWidgets('displays Empty State with actionable button when API returns []',
      (tester) async {
    final api = CommunitySurveyApiService(
      client: buildMockBackend(emptyGet: true),
      teamId: 'team-2569-0010',
    );
    await tester.pumpWidget(
      ChumchonSurveyApp(apiService: api, storageService: LocalStorageService()),
    );
    await tester.pumpAndSettle();

    expect(find.text('ยังไม่มีแบบสำรวจชุมชนในขณะนี้'), findsOneWidget);
    expect(find.text('โหลดข้อมูลใหม่'), findsOneWidget);
  });

  testWidgets('network error shows Retry button and recovers when retried',
      (tester) async {
    var failNetwork = true;
    final api = CommunitySurveyApiService(
      client: buildMockBackend(shouldFailGet: () => failNetwork),
      teamId: 'team-2569-0010',
    );
    await tester.pumpWidget(
      ChumchonSurveyApp(apiService: api, storageService: LocalStorageService()),
    );
    await tester.pumpAndSettle();

    expect(find.text('ไม่สามารถเชื่อมต่อ API ได้'), findsOneWidget);
    failNetwork = false;
    await tester.tap(find.text('ลองใหม่อีกครั้ง').first);
    await tester.pumpAndSettle();

    expect(find.text('สำรวจความสะอาดในซอย'), findsOneWidget);
  });

  testWidgets(
      'Feature 2: shows linked context, preserves form on write failure, then succeeds',
      (tester) async {
    final storage = LocalStorageService();
    final api = CommunitySurveyApiService(
      client: buildMockBackend(),
      teamId: 'team-2569-0010',
    );
    const survey = Survey(
      id: '1',
      title: 'สำรวจความสะอาดในซอย',
      description: 'รายละเอียด',
      status: 'active',
      createdAt: '',
      startsOn: '2026-11-01',
      endsOn: '2026-12-30',
      anonymous: true,
      responseCount: 42,
      location: LocationInfo(name: 'ชุมชนบ้านสวนสุข', address: 'ซอย 1'),
      contact: ContactInfo(name: '', email: ''),
      media: MediaAttribution(),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: SurveyDetailScreen(survey: survey, api: api, storage: storage),
      ),
    );
    await tester.pumpAndSettle();

    // Linked results & issues context card is visible
    expect(find.text('ความเชื่อมโยงกับข้อมูลอื่นของแบบสำรวจนี้'), findsOneWidget);
    expect(find.textContaining('คะแนนเฉลี่ย 4.1/5'), findsOneWidget);
    expect(find.textContaining('ประเด็นเด่น: เพิ่มถังขยะปลายซอย'), findsOneWidget);

    // Select rating 5 and enter Thai comment
    await tester.ensureVisible(find.text('5'));
    await tester.tap(find.text('5'));
    await tester.ensureVisible(find.byType(TextField));
    await tester.enterText(find.byType(TextField), 'สะอาดมากแต่ควรเพิ่มไฟ');
    await tester.pumpAndSettle();

    // Simulate Write Failure
    api.faultMode = DemoFaultMode.writeFailure;
    await tester.ensureVisible(find.byKey(const Key('submit_survey_response_btn')));
    await tester.tap(find.byKey(const Key('submit_survey_response_btn')));
    await tester.pumpAndSettle();

    // Verify error shown AND typed comment is retained in TextField + LocalStorage!
    expect(find.textContaining('บันทึกคำตอบไม่สำเร็จ'), findsOneWidget);
    expect(find.text('สะอาดมากแต่ควรเพิ่มไฟ'), findsOneWidget);
    final savedDraft = await storage.getSurveyDraft('1');
    expect(savedDraft.rating, 5);
    expect(savedDraft.comment, 'สะอาดมากแต่ควรเพิ่มไฟ');

    // Recover API -> retry submit -> succeeds, clears draft, verifies response #99 on screen
    api.faultMode = DemoFaultMode.normal;
    await tester.ensureVisible(find.byKey(const Key('submit_survey_response_btn')));
    await tester.tap(find.byKey(const Key('submit_survey_response_btn')));
    await tester.pumpAndSettle();

    expect(find.textContaining('รหัส #99'), findsWidgets);
    expect((await storage.getSurveyDraft('1')).hasContent, isFalse);
  });

  testWidgets(
      'Feature 3: IssuesTab creates issue (preserving draft on failure) & upvotes once',
      (tester) async {
    final storage = LocalStorageService();
    final api = CommunitySurveyApiService(
      client: buildMockBackend(),
      teamId: 'team-2569-0010',
    );
    var mutatedCount = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: IssuesTab(
          api: api,
          storage: storage,
          refreshSignal: 0,
          onDataMutated: () => mutatedCount++,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('เพิ่มถังขยะปลายซอย'), findsOneWidget);
    expect(find.text('24 เสียงสนับสนุน'), findsOneWidget);

    // 1. Upvote existing issue (PATCH /issues/1)
    await tester.tap(find.text('สนับสนุน (+1)'));
    await tester.pumpAndSettle();

    expect(find.text('25 เสียงสนับสนุน'), findsOneWidget);
    expect(find.text('โหวตแล้ว'), findsOneWidget);
    expect(await storage.getUpvotedIssueIds(), contains('1'));
    expect(mutatedCount, 1);

    // 2. Open Create Issue BottomSheet -> test validation -> test write failure -> recover
    await tester.tap(find.byKey(const Key('open_create_issue_fab')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('issue_title_field')),
      'เพิ่มไฟทางเดินซอย 3',
    );
    await tester.enterText(
      find.byKey(const Key('issue_desc_field')),
      'ช่วงค่ำมืดมาก ควรเพิ่มโคมไฟโซลาร์เซลล์',
    );
    await tester.pumpAndSettle();

    // Write failure retains form & saves draft
    api.faultMode = DemoFaultMode.writeFailure;
    await tester.ensureVisible(find.byKey(const Key('submit_issue_btn')));
    await tester.tap(find.byKey(const Key('submit_issue_btn')));
    await tester.pumpAndSettle();

    expect(find.textContaining('บันทึกข้อเสนอไม่สำเร็จ'), findsOneWidget);
    expect(find.text('เพิ่มไฟทางเดินซอย 3'), findsOneWidget);
    expect((await storage.getIssueDraft()).title, 'เพิ่มไฟทางเดินซอย 3');

    // Recover & submit POST /issues
    api.faultMode = DemoFaultMode.normal;
    await tester.ensureVisible(find.byKey(const Key('submit_issue_btn')));
    await tester.tap(find.byKey(const Key('submit_issue_btn')));
    await tester.pumpAndSettle();

    expect(find.text('เพิ่มไฟทางเดินซอย 3'), findsOneWidget);
    expect((await storage.getIssueDraft()).hasContent, isFalse);
    expect(mutatedCount, 2);
  });

  testWidgets(
      'Feature 4: PollsTab retains choice on write failure, votes PATCH /polls/:id, locks duplicate vote',
      (tester) async {
    final storage = LocalStorageService();
    final api = CommunitySurveyApiService(
      client: buildMockBackend(),
      teamId: 'team-2569-0010',
    );
    var mutatedCount = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: PollsTab(
          api: api,
          storage: storage,
          refreshSignal: 0,
          onDataMutated: () => mutatedCount++,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('เลือกจุดติดตั้งถังขยะ'), findsOneWidget);
    expect(find.text('จากประเด็น: เพิ่มถังขยะปลายซอย'), findsOneWidget);

    // Select option 1 ('ปลายซอย')
    await tester.tap(find.text('ปลายซอย'));
    await tester.pumpAndSettle();

    // Write failure keeps selection & displays error
    api.faultMode = DemoFaultMode.writeFailure;
    await tester.ensureVisible(find.text('ยืนยันโหวต'));
    await tester.tap(find.text('ยืนยันโหวต'));
    await tester.pumpAndSettle();

    expect(find.textContaining('บันทึกโหวตไม่สำเร็จ'), findsOneWidget);
    expect(await storage.getPollVotes(), isEmpty);

    // Recover & submit PATCH /polls/1
    api.faultMode = DemoFaultMode.normal;
    await tester.ensureVisible(find.text('ยืนยันโหวต'));
    await tester.tap(find.text('ยืนยันโหวต'));
    await tester.pumpAndSettle();

    expect(find.text('คุณโหวตแล้ว'), findsOneWidget);
    expect(find.text('บันทึกโหวตแล้ว'), findsOneWidget);
    expect(find.text('13 (42%)'), findsOneWidget);
    expect(await storage.getPollVotes(), {'1': 1});
    expect(mutatedCount, 1);
  });

  testWidgets(
      'Feature 5: DashboardTab displays both synthetic summary KPIs and live /responses metrics',
      (tester) async {
    final api = CommunitySurveyApiService(
      client: buildMockBackend(),
      teamId: 'team-2569-0010',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DashboardTab(api: api, refreshSignal: 0),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('4.10 / 5'), findsOneWidget);
    expect(find.text('API จริง 4.00/5'), findsOneWidget);
    expect(find.text('42'), findsOneWidget);
    expect(find.text('API จริง 1 คำตอบ'), findsOneWidget);
    expect(find.text('ทางเดินสะอาดขึ้น'), findsOneWidget);
  });
}
