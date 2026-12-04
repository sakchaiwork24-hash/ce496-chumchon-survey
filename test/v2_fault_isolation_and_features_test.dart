import 'dart:convert';

import 'package:chumchon_survey/models/common_models.dart';
import 'package:chumchon_survey/models/issue.dart';
import 'package:chumchon_survey/models/survey.dart';
import 'package:chumchon_survey/screens/dashboard_tab.dart';
import 'package:chumchon_survey/screens/issues_tab.dart';
import 'package:chumchon_survey/screens/polls_tab.dart';
import 'package:chumchon_survey/screens/survey_detail_screen.dart';
import 'package:chumchon_survey/screens/surveys_tab.dart';
import 'package:chumchon_survey/services/api_service.dart';
import 'package:chumchon_survey/services/error_log_service.dart';
import 'package:chumchon_survey/services/local_storage_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

http.Response _jsonResp(
  Object body, {
  int status = 200,
  Map<String, String>? headers,
}) {
  return http.Response.bytes(
    utf8.encode(jsonEncode(body)),
    status,
    headers: {
      'content-type': 'application/json; charset=utf-8',
      ...?headers,
    },
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('v2.0.0 3-Layer Error Localization & Partial Recovery', () {
    test('Layer 2: skips only 1 corrupted item, keeps valid items, and pinpoints #id + field', () async {
      final log = ErrorLogService();
      final client = MockClient((req) async {
        return _jsonResp({
          'data': [
            {
              'id': '1',
              'title': 'แบบสำรวจปกติ 1',
              'status': 'active',
              'location': {'name': 'ชุมชน A', 'address': ''},
            },
            {
              'id': 'bad-2',
              'title': 12345, // wrong type: int instead of String!
              'status': 'active',
            },
            {
              'id': '3',
              'title': 'แบบสำรวจปกติ 3',
              'status': 'active',
              'location': {'name': 'ชุมชน B', 'address': ''},
            },
          ],
        });
      });

      final api = CommunitySurveyApiService(
        client: client,
        teamId: 'team-2569-0010',
        errorLog: log,
      );
      final result = await api.fetchSurveysDetailed();

      expect(result.items, hasLength(2));
      expect(result.items.map((s) => s.id), ['1', '3']);
      expect(result.hasPartialErrors, isTrue);
      expect(result.issues, hasLength(1));
      expect(result.issues.first.itemIndex, 2);
      expect(result.issues.first.recordId, 'bad-2');
      expect(result.issues.first.fieldPath, 'title');
      expect(result.issues.first.expectedType, 'String');
      expect(log.count, 1);
      expect(log.entries.first.category, ErrorCategory.partialItem);
      expect(log.entries.first.fieldPath, 'title');
    });

    test('Layer 2: throws DataFormatException when ALL items in non-empty list are corrupted', () async {
      final log = ErrorLogService();
      final client = MockClient((req) async {
        return _jsonResp({
          'data': [
            {'id': '1', 'title': 999},
            {'id': '2', 'title': false},
          ],
        });
      });

      final api = CommunitySurveyApiService(
        client: client,
        teamId: 'team-2569-0010',
        errorLog: log,
      );
      await expectLater(
        () => api.fetchSurveysDetailed(),
        throwsA(
          isA<DataFormatException>()
              .having((e) => e.fieldPath, 'fieldPath', 'title')
              .having((e) => e.recordId, 'recordId', '1'),
        ),
      );
      expect(log.count, 1);
      expect(log.entries.first.category, ErrorCategory.parse);
    });

    testWidgets('Layer 1 Widget: SurveyDetailScreen stays usable when /results & /issues fail', (tester) async {
      final log = ErrorLogService();
      final client = MockClient((req) async {
        if (req.url.path.endsWith('/results') || req.url.path.endsWith('/issues')) {
          return _jsonResp(
            {'error': {'code': 'SECTION_DOWN', 'message': 'sub-service down'}},
            status: 503,
          );
        }
        if (req.url.path.endsWith('/questions')) {
          return _jsonResp({
            'data': [
              {
                'id': 'q1',
                'title': 'คำถามยังโหลดได้ปกติ',
                'survey_id': '1',
                'minimum': 1,
                'maximum': 5,
                'required': true,
              }
            ]
          });
        }
        if (req.url.path.endsWith('/responses')) {
          return _jsonResp({'data': []});
        }
        return _jsonResp({'data': []});
      });

      final api = CommunitySurveyApiService(
        client: client,
        teamId: 'team-2569-0010',
        errorLog: log,
      );
      const survey = Survey(
        id: '1',
        title: 'สำรวจความสะอาด',
        description: 'ทดสอบแยกส่วน error',
        status: 'active',
        createdAt: '',
        startsOn: '',
        endsOn: '2026-12-31',
        anonymous: true,
        responseCount: 0,
        location: LocationInfo(name: 'ชุมชนบ้านสวนสุข', address: ''),
        contact: ContactInfo(name: '', email: ''),
        media: MediaAttribution(),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: SurveyDetailScreen(
            survey: survey,
            api: api,
            storage: LocalStorageService(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Failed linked sections show inline SectionErrorBanner
      expect(find.textContaining('ส่วนนี้โหลดไม่สำเร็จ'), findsNWidgets(2));
      expect(find.text('ลองโหลดเฉพาะส่วนนี้'), findsNWidgets(2));
      // Question form STILL renders cleanly and is interactive! (scroll the
      // outer ListView down past the error banners to reach it)
      await tester.scrollUntilVisible(
        find.text('คำถามยังโหลดได้ปกติ'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('คำถามยังโหลดได้ปกติ'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.byKey(const Key('submit_survey_response_btn')),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.byKey(const Key('submit_survey_response_btn')), findsOneWidget);
      expect(log.count, 2);
    });

    testWidgets('Layer 1 Widget: DashboardTab isolates failed /results & /issues while rendering healthy sections', (tester) async {
      final log = ErrorLogService();
      final client = MockClient((req) async {
        if (req.url.path.endsWith('/results') || req.url.path.endsWith('/issues')) {
          return _jsonResp({'error': {'code': 'DOWN', 'message': 'err'}}, status: 503);
        }
        if (req.url.path.endsWith('/surveys')) {
          return _jsonResp({
            'data': [
              {
                'id': '1',
                'title': 'สำรวจ 1',
                'location': {'name': 'ชุมชน A', 'address': ''},
              }
            ]
          });
        }
        if (req.url.path.endsWith('/responses')) {
          return _jsonResp({
            'data': [
              {
                'id': 'r1',
                'title': 'คำตอบ 1',
                'survey_id': '1',
                'rating': 5,
                'comment': 'ส่วนคำตอบยังโหลดได้แม้ results พัง',
              }
            ]
          });
        }
        return _jsonResp({'data': []});
      });

      final api = CommunitySurveyApiService(
        client: client,
        teamId: 'team-2569-0010',
        errorLog: log,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DashboardTab(api: api, refreshSignal: 0),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Inline section error banners for ONLY /results and /issues
      expect(find.textContaining('ส่วนนี้โหลดไม่สำเร็จ'), findsNWidgets(2));
      // Healthy sections STILL display live survey count & comment!
      expect(find.text('1 หัวข้อ'), findsOneWidget);
      expect(find.text('API จริง 1 คำตอบ'), findsOneWidget);
      // The comments feed sits further down the dashboard ListView.
      await tester.scrollUntilVisible(
        find.text('ส่วนคำตอบยังโหลดได้แม้ results พัง'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('ส่วนคำตอบยังโหลดได้แม้ results พัง'), findsOneWidget);
    });

    testWidgets('Layer 2 Widget: SurveysTab displays PartialParseWarningBanner and expands exact #id + field', (tester) async {
      final client = MockClient((req) async {
        return _jsonResp({
          'data': [
            {
              'id': '1',
              'title': 'สำรวจความสะอาดที่ถูกต้อง',
              'location': {'name': 'ชุมชนบ้านสวนสุข', 'address': ''},
            },
            {
              'id': 'broken-7',
              'title': 77777, // corrupted field!
            },
          ],
        });
      });

      final api = CommunitySurveyApiService(
        client: client,
        teamId: 'team-2569-0010',
        errorLog: ErrorLogService(),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: SurveysTab(
            api: api,
            storage: LocalStorageService(),
            refreshSignal: 0,
            onDataMutated: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('สำรวจความสะอาดที่ถูกต้อง'), findsOneWidget);
      expect(find.textContaining('พบข้อมูลผิดรูปแบบ 1 จาก 2 รายการ'), findsOneWidget);

      await tester.tap(find.text('ดูพิกัดผิดพลาด'));
      await tester.pumpAndSettle();

      expect(find.textContaining('id: broken-7'), findsOneWidget);
      expect(find.textContaining('ฟิลด์ "title"'), findsOneWidget);
    });
  });

  group('v2.0.0 Full-Workflow Feature Upgrades (F1, F2, F4, F5)', () {
    testWidgets('F1: 2-step Survey+Question wizard recovers cleanly when Step 2 fails without duplicating Step 1', (tester) async {
      int surveyPostCalls = 0;
      int questionPostCalls = 0;
      final surveys = <Map<String, dynamic>>[
        {
          'id': '1',
          'title': 'แบบสำรวจเดิม',
          'status': 'active',
          'location': {'name': 'ชุมชนบ้านสวนสุข', 'address': ''},
        }
      ];

      final client = MockClient((req) async {
        if (req.method == 'GET' && req.url.path.endsWith('/surveys')) {
          return _jsonResp({'data': surveys});
        }
        if (req.method == 'POST' && req.url.path.endsWith('/surveys')) {
          surveyPostCalls++;
          final body = jsonDecode(utf8.decode(req.bodyBytes)) as Map<String, dynamic>;
          final created = {'id': 's-new', ...body};
          surveys.add(created);
          return _jsonResp({'data': created}, status: 201);
        }
        if (req.method == 'POST' && req.url.path.endsWith('/questions')) {
          questionPostCalls++;
          if (questionPostCalls == 1) {
            return _jsonResp({'error': {'code': 'ERR', 'message': 'step2 fail'}}, status: 500);
          }
          final body = jsonDecode(utf8.decode(req.bodyBytes)) as Map<String, dynamic>;
          return _jsonResp({'data': {'id': 'q-new', ...body}}, status: 201);
        }
        return _jsonResp({'data': []});
      });

      final api = CommunitySurveyApiService(
        client: client,
        teamId: 'team-2569-0010',
        errorLog: ErrorLogService(),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: SurveysTab(
            api: api,
            storage: LocalStorageService(),
            refreshSignal: 0,
            onDataMutated: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Open Create Survey Wizard
      await tester.tap(find.byKey(const Key('open_create_survey_fab')));
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('new_survey_title_field')), 'สำรวจทางม้าลายใหม่');
      await tester.enterText(find.byKey(const Key('new_survey_question_field')), 'ความพึงพอใจทางม้าลาย');

      // First submit: Step 1 succeeds, Step 2 fails!
      await tester.ensureVisible(find.byKey(const Key('submit_new_survey_btn')));
      await tester.tap(find.byKey(const Key('submit_new_survey_btn')));
      await tester.pumpAndSettle();

      expect(surveyPostCalls, 1);
      expect(questionPostCalls, 1);
      expect(find.textContaining('ส่งซ้ำเฉพาะ Step 2'), findsOneWidget);

      // Second submit: retries ONLY Step 2 (does NOT duplicate POST /surveys!)
      await tester.ensureVisible(find.byKey(const Key('submit_new_survey_btn')));
      await tester.tap(find.byKey(const Key('submit_new_survey_btn')));
      await tester.pumpAndSettle();

      expect(surveyPostCalls, 1); // Still 1! Zero duplicate survey!
      expect(questionPostCalls, 2);
      expect(find.text('สำรวจทางม้าลายใหม่'), findsOneWidget);
    });

    testWidgets('F4: PollsTab creates new multi-option poll (POST /polls) and toggles Close/Open (PATCH)', (tester) async {
      final polls = <Map<String, dynamic>>[
        {
          'id': '1',
          'title': 'โพลเดิม',
          'status': 'active',
          'issue_id': '1',
          'options': ['ก', 'ข'],
          'vote_counts': [10, 4],
          'closes_on': '2026-12-31',
          'location': {'name': 'ชุมชนบ้านสวนสุข', 'address': ''},
        }
      ];

      final client = MockClient((req) async {
        if (req.method == 'GET' && req.url.path.endsWith('/polls')) {
          return _jsonResp({'data': polls});
        }
        if (req.method == 'GET' && req.url.path.endsWith('/issues')) {
          return _jsonResp({
            'data': [
              {
                'id': '1',
                'title': 'เพิ่มไฟซอย 3',
                'status': 'approved',
                'priority': 'high',
                'vote_count': 20,
                'survey_id': '1',
                'location': {'name': 'ชุมชนบ้านสวนสุข', 'address': ''},
              }
            ]
          });
        }
        if (req.method == 'POST' && req.url.path.endsWith('/polls')) {
          final body = jsonDecode(utf8.decode(req.bodyBytes)) as Map<String, dynamic>;
          final created = {'id': 'p-new', ...body};
          polls.insert(0, created);
          return _jsonResp({'data': created}, status: 201);
        }
        if (req.method == 'PATCH' && req.url.path.contains('/polls/')) {
          final body = jsonDecode(utf8.decode(req.bodyBytes)) as Map<String, dynamic>;
          final target = polls.firstWhere((p) => req.url.path.endsWith('/${p['id']}'));
          target['status'] = body['status'] ?? target['status'];
          return _jsonResp({'data': target});
        }
        return _jsonResp({'data': []});
      });

      final api = CommunitySurveyApiService(
        client: client,
        teamId: 'team-2569-0010',
        errorLog: ErrorLogService(),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: PollsTab(
            api: api,
            storage: LocalStorageService(),
            refreshSignal: 0,
            onDataMutated: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Winning summary pill visible
      expect(find.textContaining('นำอยู่: ก'), findsOneWidget);

      // Toggle Close on Poll #1
      await tester.tap(find.byKey(const Key('toggle_poll_status_1')));
      await tester.pumpAndSettle();
      expect(find.text('ปิดโหวตแล้ว'), findsOneWidget);

      // Create new Poll via FAB
      await tester.tap(find.byKey(const Key('open_create_poll_fab')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('new_poll_title_field')), 'เลือกชนิดไฟโซลาร์');
      await tester.enterText(find.byKey(const Key('new_poll_option_0')), 'ไฟเสาสูง');
      await tester.enterText(find.byKey(const Key('new_poll_option_1')), 'ไฟติดผนัง');
      await tester.ensureVisible(find.byKey(const Key('submit_new_poll_btn')));
      await tester.tap(find.byKey(const Key('submit_new_poll_btn')));
      await tester.pumpAndSettle();

      expect(find.text('เลือกชนิดไฟโซลาร์'), findsOneWidget);
    });

    testWidgets('F5: DashboardTab renders Side-by-Side Community Comparison & < 3.5 threshold filter', (tester) async {
      final client = MockClient((req) async {
        if (req.url.path.endsWith('/results')) {
          return _jsonResp({
            'data': [
              {
                'id': 'res1',
                'title': 'ความสะอาด · บ้านสวนสุข',
                'survey_id': '1',
                'total_responses': 42,
                'average_rating': 4.2,
                'scale_maximum': 5,
                'location': {'name': 'ชุมชนบ้านสวนสุข', 'address': ''},
              },
              {
                'id': 'res2',
                'title': 'แสงสว่าง · คลองใส',
                'survey_id': '2',
                'total_responses': 36,
                'average_rating': 3.1,
                'scale_maximum': 5,
                'location': {'name': 'ชุมชนคลองใส', 'address': ''},
              },
            ]
          });
        }
        if (req.url.path.endsWith('/surveys')) {
          return _jsonResp({
            'data': [
              {'id': '1', 'title': 'สำรวจ 1'},
              {'id': '2', 'title': 'สำรวจ 2'},
            ]
          });
        }
        return _jsonResp({'data': []});
      });

      final api = CommunitySurveyApiService(
        client: client,
        teamId: 'team-2569-0010',
        errorLog: ErrorLogService(),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DashboardTab(
              api: api,
              refreshSignal: 0,
              onProposeIssueForSurvey: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('dashboard_comparison_card')), findsOneWidget);
      expect(find.textContaining('ส่วนต่างคะแนน (A - B): +1.10 คะแนน'), findsOneWidget);

      // Tap < 3.5 filter chip
      final chip = find.byKey(const Key('dashboard_below_threshold_chip'));
      await tester.scrollUntilVisible(
        chip,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(chip);
      await tester.pumpAndSettle();

      expect(find.text('เปรียบเทียบคะแนนรายหัวข้อ (1)'), findsOneWidget);
    });

    testWidgets('F2: SurveyDetailScreen answers a non-active question then edits & deletes own response', (tester) async {
      final responses = <Map<String, dynamic>>[];
      int postCalls = 0;
      int patchCalls = 0;
      int deleteCalls = 0;

      final client = MockClient((req) async {
        if (req.method == 'GET' && req.url.path.endsWith('/questions')) {
          return _jsonResp({
            'data': [
              {
                'id': 'q1',
                'title': 'คำถามข้อที่ 1: ความสะอาดถนน',
                'survey_id': '1',
                'minimum': 1,
                'maximum': 5,
                'required': false,
              },
              {
                'id': 'q2',
                'title': 'คำถามข้อที่ 2: ความปลอดภัยยามค่ำคืน',
                'survey_id': '1',
                'minimum': 1,
                'maximum': 5,
                'required': false,
              },
            ]
          });
        }
        if (req.method == 'GET' && req.url.path.endsWith('/responses')) {
          return _jsonResp({'data': responses});
        }
        if (req.method == 'POST' && req.url.path.endsWith('/responses')) {
          postCalls++;
          final body = jsonDecode(utf8.decode(req.bodyBytes)) as Map<String, dynamic>;
          final created = {'id': 'r1', ...body};
          responses.add(created);
          return _jsonResp({'data': created}, status: 201);
        }
        if (req.method == 'PATCH' && req.url.path.contains('/responses/')) {
          patchCalls++;
          final body = jsonDecode(utf8.decode(req.bodyBytes)) as Map<String, dynamic>;
          responses[0] = {...responses[0], ...body};
          return _jsonResp({'data': responses[0]});
        }
        if (req.method == 'DELETE' && req.url.path.contains('/responses/')) {
          deleteCalls++;
          responses.clear();
          return _jsonResp({'data': true});
        }
        return _jsonResp({'data': []});
      });

      final api = CommunitySurveyApiService(
        client: client,
        teamId: 'team-2569-0010',
        errorLog: ErrorLogService(),
      );
      const survey = Survey(
        id: '1',
        title: 'สำรวจความปลอดภัยชุมชน',
        description: 'ทดสอบ F2 หลายคำถาม',
        status: 'active',
        createdAt: '',
        startsOn: '',
        endsOn: '2026-12-31',
        anonymous: true,
        responseCount: 0,
        location: LocationInfo(name: 'ชุมชนบ้านสวนสุข', address: ''),
        contact: ContactInfo(name: '', email: ''),
        media: MediaAttribution(),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: SurveyDetailScreen(
            survey: survey,
            api: api,
            storage: LocalStorageService(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Switch to the 2nd question before answering (multi-question navigation)
      final questionChip = find.textContaining('ข้อ 2:');
      await tester.scrollUntilVisible(
        questionChip,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(questionChip);
      await tester.pumpAndSettle();

      final commentField = find.byType(TextField).last;
      await tester.scrollUntilVisible(
        commentField,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.enterText(commentField, 'เดินผ่านตอนกลางคืนรู้สึกไม่ปลอดภัย');
      final submitBtn = find.byKey(const Key('submit_survey_response_btn'));
      await tester.scrollUntilVisible(
        submitBtn,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();
      // Let the success SnackBar fully dismiss so it doesn't intercept the
      // next tap at the same screen offset as the edit/delete buttons below.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      expect(postCalls, 1);
      expect(find.text('เดินผ่านตอนกลางคืนรู้สึกไม่ปลอดภัย'), findsOneWidget);
      // Own response shows edit/delete actions
      final editBtn = find.byKey(const Key('edit_response_r1'));
      await tester.scrollUntilVisible(
        editBtn,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(editBtn, findsOneWidget);
      expect(find.byKey(const Key('delete_response_r1')), findsOneWidget);

      // Edit own response
      await tester.tap(editBtn);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('edit_response_comment_field')),
        'แก้ไข: ควรเพิ่มไฟถนนบริเวณนี้',
      );
      await tester.tap(find.byKey(const Key('confirm_edit_response_btn')));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      // PATCH sent the edited comment, and the re-fetched /responses list
      // (the server's source of truth) reflects it immediately.
      expect(patchCalls, 1);
      expect(responses.single['comment'], 'แก้ไข: ควรเพิ่มไฟถนนบริเวณนี้');

      // Delete own response
      final deleteBtn = find.byKey(const Key('delete_response_r1'));
      await tester.scrollUntilVisible(
        deleteBtn,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(deleteBtn);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm_delete_response_btn')));
      await tester.pumpAndSettle();

      // DELETE hit the API and the server-side list is now empty.
      expect(deleteCalls, 1);
      expect(responses, isEmpty);
    });

    testWidgets('F3: Issue status advances via PATCH and "escalate to poll" hands off a pre-filled Poll draft', (tester) async {
      final issues = <Map<String, dynamic>>[
        {
          'id': '1',
          'title': 'ไฟถนนซอย 3 เสีย',
          'description': 'มืดมากตอนกลางคืน',
          'status': 'proposed',
          'priority': 'high',
          'vote_count': 5,
          'survey_id': '1',
          'location': {'name': 'ชุมชนบ้านสวนสุข', 'address': ''},
        }
      ];
      int patchCalls = 0;

      final client = MockClient((req) async {
        if (req.method == 'GET' && req.url.path.endsWith('/issues')) {
          return _jsonResp({'data': issues});
        }
        if (req.method == 'PATCH' && req.url.path.contains('/issues/')) {
          patchCalls++;
          final body = jsonDecode(utf8.decode(req.bodyBytes)) as Map<String, dynamic>;
          issues[0] = {...issues[0], ...body};
          return _jsonResp({'data': issues[0]});
        }
        return _jsonResp({'data': []});
      });

      final api = CommunitySurveyApiService(
        client: client,
        teamId: 'team-2569-0010',
        errorLog: ErrorLogService(),
      );

      CommunityIssue? escalatedIssue;

      await tester.pumpWidget(
        MaterialApp(
          home: IssuesTab(
            api: api,
            storage: LocalStorageService(),
            refreshSignal: 0,
            onDataMutated: () {},
            onEscalateToPoll: (issue) => escalatedIssue = issue,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // proposed -> reviewing
      expect(find.text('รับพิจารณา'), findsOneWidget);
      await tester.tap(find.byKey(const Key('advance_issue_status_1')));
      await tester.pumpAndSettle();
      expect(patchCalls, 1);
      expect(issues[0]['status'], 'reviewing');

      // reviewing -> approved
      expect(find.text('อนุมัติ'), findsOneWidget);
      await tester.tap(find.byKey(const Key('advance_issue_status_1')));
      await tester.pumpAndSettle();
      expect(patchCalls, 2);
      expect(issues[0]['status'], 'approved');

      // Escalate the approved issue -> IssuesTab hands the issue object off
      // to the caller (main.dart switches tabs & prefills PollsTab with it).
      await tester.tap(find.byKey(const Key('escalate_issue_poll_1')));
      await tester.pumpAndSettle();

      expect(escalatedIssue, isNotNull);
      expect(escalatedIssue!.id, '1');
      expect(escalatedIssue!.title, 'ไฟถนนซอย 3 เสีย');
      expect(escalatedIssue!.status, 'approved');

      // PollsTab consumes a hand-off issue by auto-opening a pre-filled
      // create-poll sheet (same contract main.dart wires via prefillIssue).
      // didUpdateWidget only fires on a token *change*, so pump once at the
      // baseline token first, then again with the hand-off applied.
      await tester.pumpWidget(
        MaterialApp(
          home: PollsTab(
            api: api,
            storage: LocalStorageService(),
            refreshSignal: 0,
            onDataMutated: () {},
            prefillToken: 0,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.pumpWidget(
        MaterialApp(
          home: PollsTab(
            api: api,
            storage: LocalStorageService(),
            refreshSignal: 0,
            onDataMutated: () {},
            prefillIssue: escalatedIssue,
            prefillToken: 1,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('ลงมติแนวทาง: ไฟถนนซอย 3 เสีย'), findsOneWidget);
    });
  });
}
