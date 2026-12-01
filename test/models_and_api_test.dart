import 'dart:convert';

import 'package:chumchon_survey/models/common_models.dart';
import 'package:chumchon_survey/models/issue.dart';
import 'package:chumchon_survey/models/poll.dart';
import 'package:chumchon_survey/models/survey.dart';
import 'package:chumchon_survey/services/api_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

http.Response _utf8Json(
  Object body, {
  int statusCode = 200,
  Map<String, String>? headers,
}) {
  return http.Response.bytes(
    utf8.encode(jsonEncode(body)),
    statusCode,
    headers: {
      'content-type': 'application/json; charset=utf-8',
      ...?headers,
    },
  );
}

void main() {
  group('CommunitySurveyApiService & Strict Models', () {
    test('parses Thai UTF-8 surveys and sends X-Team-ID header', () async {
      String? capturedTeamHeader;
      final client = MockClient((req) async {
        capturedTeamHeader = req.headers['X-Team-ID'];
        return _utf8Json({
          'data': [
            {
              'id': '1',
              'title': 'สำรวจความสะอาดในซอย · บ้านสวนสุข',
              'description': 'แบบสำรวจความเห็นสมาชิก',
              'status': 'active',
              'created_at': '2026-10-01T02:00:00Z',
              'starts_on': '2026-11-01',
              'ends_on': '2026-11-30',
              'anonymous': true,
              'response_count': 42,
              'location': {'name': 'ชุมชนบ้านสวนสุข', 'address': 'ซอย 1'},
              'contact': {'name': 'ผู้ประสานงาน', 'email': 'a@example.org'},
              'image_url': '/media/sample.jpg',
              'image_credit': 'Wikimedia Author',
              'image_license': 'CC BY-SA 4.0',
            }
          ],
          'meta': {'total': 1, 'page': 1, 'limit': 100},
        });
      });

      final api = CommunitySurveyApiService(
        client: client,
        teamId: 'team-2569-0010',
      );
      final surveys = await api.fetchSurveys();

      expect(capturedTeamHeader, 'team-2569-0010');
      expect(surveys, hasLength(1));
      expect(surveys.first.title, 'สำรวจความสะอาดในซอย · บ้านสวนสุข');
      expect(surveys.first.responseCount, 42);
      expect(
        surveys.first.media.resolveImageUrl(api.baseUrl),
        'https://buapi.gamification.in.th/media/sample.jpg',
      );
      expect(surveys.first.media.imageCredit, 'Wikimedia Author');
    });

    test('throws DataFormatException on invalid_json (never empty)', () async {
      final client = MockClient((_) async {
        return http.Response.bytes(
          utf8.encode('{not valid json'),
          200,
          headers: {
            'x-scenario': 'invalid_json',
            'x-request-id': 'req-123',
          },
        );
      });

      final api = CommunitySurveyApiService(client: client, teamId: 'team-2569-0010');
      expect(
        () => api.fetchSurveys(),
        throwsA(
          isA<DataFormatException>()
              .having((e) => e.scenario, 'scenario', 'invalid_json')
              .having((e) => e.requestId, 'requestId', 'req-123'),
        ),
      );
    });

    test('throws DataFormatException on wrong_type and missing_field', () async {
      final wrongTypeClient = MockClient((_) async {
        return _utf8Json({
          'data': [
            {
              'id': '1',
              'title': 99999, // wrong type: int instead of String
            }
          ]
        }, headers: {'x-scenario': 'wrong_type'});
      });
      final api1 =
          CommunitySurveyApiService(client: wrongTypeClient, teamId: 'team-2569-0010');
      await expectLater(
        () => api1.fetchIssues(),
        throwsA(isA<DataFormatException>()),
      );

      final missingDataClient = MockClient((_) async {
        return _utf8Json({'meta': {'total': 0}}, headers: {'x-scenario': 'missing_field'});
      });
      final api2 =
          CommunitySurveyApiService(client: missingDataClient, teamId: 'team-2569-0010');
      await expectLater(
        () => api2.fetchPolls(),
        throwsA(isA<DataFormatException>()),
      );
    });

    test('throws ApiException with metadata on HTTP 403 TEAM_NOT_REGISTERED', () async {
      final client = MockClient((_) async {
        return _utf8Json(
          {
            'error': {
              'code': 'TEAM_NOT_REGISTERED',
              'message': 'Team ID not found',
            }
          },
          statusCode: 403,
          headers: {'x-request-id': 'req-403'},
        );
      });

      final api = CommunitySurveyApiService(client: client, teamId: 'bad-id');
      await expectLater(
        () => api.fetchResults(),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', 403)
              .having((e) => e.errorCode, 'errorCode', 'TEAM_NOT_REGISTERED')
              .having((e) => e.requestId, 'requestId', 'req-403'),
        ),
      );
    });

    test('PATCH /issues/:id and PATCH /polls/:id always send non-empty title', () async {
      final sentPayloads = <String, Map<String, dynamic>>{};
      final client = MockClient((req) async {
        final decoded = jsonDecode(utf8.decode(req.bodyBytes)) as Map<String, dynamic>;
        sentPayloads[req.url.path] = decoded;

        if (req.url.path.endsWith('/issues/7')) {
          return _utf8Json({
            'data': {
              'id': '7',
              'title': decoded['title'],
              'description': 'desc',
              'status': 'proposed',
              'priority': 'high',
              'vote_count': decoded['vote_count'],
              'survey_id': '1',
            }
          });
        }
        return _utf8Json({
          'data': {
            'id': '3',
            'title': decoded['title'],
            'description': 'poll desc',
            'status': 'active',
            'issue_id': '7',
            'options': decoded['options'],
            'vote_counts': decoded['vote_counts'],
            'closes_on': '2026-12-30',
          }
        });
      });

      final api = CommunitySurveyApiService(client: client, teamId: 'team-2569-0010');

      const issue = CommunityIssue(
        id: '7',
        title: 'เพิ่มถังขยะปลายซอย',
        description: 'desc',
        status: 'proposed',
        priority: 'high',
        voteCount: 24,
        surveyId: '1',
        createdAt: '',
        location: LocationInfo(name: 'ชุมชน', address: ''),
        contact: ContactInfo(name: '', email: ''),
        media: MediaAttribution(),
      );
      final updatedIssue = await api.upvoteIssue(issue);
      expect(updatedIssue.voteCount, 25);
      expect(
        sentPayloads['/api/v1/community-surveys/issues/7']?['title'],
        'เพิ่มถังขยะปลายซอย',
      );

      const poll = CommunityPoll(
        id: '3',
        title: 'เลือกจุดติดตั้งถังขยะ',
        description: 'poll desc',
        status: 'active',
        issueId: '7',
        options: ['หน้าตลาด', 'ปลายซอย'],
        voteCounts: [18, 12],
        closesOn: '2026-12-30',
        createdAt: '',
        location: LocationInfo(name: 'ชุมชน', address: ''),
        media: MediaAttribution(),
      );
      final updatedPoll = await api.votePoll(poll, 1);
      expect(updatedPoll.voteCounts, [18, 13]);
      expect(
        sentPayloads['/api/v1/community-surveys/polls/3']?['title'],
        'เลือกจุดติดตั้งถังขยะ',
      );
    });

    test('does not trust HTTP 200 with empty list on POST write fault', () async {
      final client = MockClient((_) async {
        // Server under `empty` scenario returns HTTP 200 with data: [] without persisting
        return _utf8Json(
          {'data': [], 'meta': {'total': 0}},
          statusCode: 200,
          headers: {'x-scenario': 'empty'},
        );
      });

      final api = CommunitySurveyApiService(client: client, teamId: 'team-2569-0010');
      const survey = Survey(
        id: '1',
        title: 'สำรวจความสะอาด',
        description: '',
        status: 'active',
        createdAt: '',
        startsOn: '',
        endsOn: '',
        anonymous: true,
        responseCount: 10,
        location: LocationInfo(name: 'บ้านสวนสุข', address: ''),
        contact: ContactInfo(name: '', email: ''),
        media: MediaAttribution(),
      );
      const q = SurveyQuestion(
        id: '1',
        title: 'ความพึงพอใจ',
        description: '',
        surveyId: '1',
        questionType: 'rating',
        minimum: 1,
        maximum: 5,
        requiredField: true,
        labels: {'1': 'น้อย', '5': 'มาก'},
        media: MediaAttribution(),
      );

      await expectLater(
        () => api.submitResponse(survey: survey, question: q, rating: 5, comment: 'ดีมาก'),
        throwsA(isA<DataFormatException>()),
      );
    });

    test('DemoFaultMode.slow delays GET and POST then completes cleanly', () async {
      final client = MockClient((req) async {
        if (req.method == 'GET') {
          return _utf8Json({
            'data': [
              {
                'id': '1',
                'title': 'สำรวจความสะอาด',
                'status': 'active',
                'image_url': '/media/pic.jpg',
                'image_credit': 'Author A',
                'image_license': 'CC BY 4.0',
                'image_source_url': 'https://example.org/src',
                'image_license_url': 'https://creativecommons.org/licenses/by/4.0/',
              }
            ]
          });
        }
        final body = jsonDecode(utf8.decode(req.bodyBytes)) as Map<String, dynamic>;
        return _utf8Json({'data': {...body, 'id': 'slow-1'}}, statusCode: 201);
      });

      final api = CommunitySurveyApiService(
        client: client,
        teamId: 'team-2569-0010',
        slowDemoDelay: const Duration(milliseconds: 40),
      )..faultMode = DemoFaultMode.slow;

      final sw = Stopwatch()..start();
      final surveys = await api.fetchSurveys();
      sw.stop();

      expect(sw.elapsedMilliseconds, greaterThanOrEqualTo(30));
      expect(surveys, hasLength(1));
      expect(
        surveys.first.media.imageLicenseUrl,
        'https://creativecommons.org/licenses/by/4.0/',
      );

      const q = SurveyQuestion(
        id: '1',
        title: 'คะแนน',
        description: '',
        surveyId: '1',
        questionType: 'rating',
        minimum: 1,
        maximum: 5,
        requiredField: true,
        labels: {'1': 'น้อย', '5': 'มาก'},
        media: MediaAttribution(),
      );
      final swPost = Stopwatch()..start();
      final resp = await api.submitResponse(
        survey: surveys.first,
        question: q,
        rating: 4,
        comment: 'ทดสอบโหลดช้า',
      );
      swPost.stop();
      expect(swPost.elapsedMilliseconds, greaterThanOrEqualTo(30));
      expect(resp.id, 'slow-1');
    });
  });
}
