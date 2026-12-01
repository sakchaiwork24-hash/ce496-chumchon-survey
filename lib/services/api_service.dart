import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import '../models/common_models.dart';
import '../models/issue.dart';
import '../models/poll.dart';
import '../models/survey.dart';
import '../models/survey_result.dart';

/// Client-side fault simulator for demonstrating all 4 required error states
/// during the live Dec 4 presentation without mutating server config.
enum DemoFaultMode {
  normal('ปกติ (เชื่อมต่อ API จริง)'),
  empty('จำลองไม่มีข้อมูล (Empty State)'),
  slow('จำลองโหลดช้า 3 วินาที (โชว์ Loading & กันกดส่งซ้ำ)'),
  networkError('จำลอง API ขัดข้อง / เน็ตล่ม + ปุ่มลองใหม่'),
  malformedJson('จำลอง JSON ผิดรูปแบบ (ต้องไม่แสดงว่าว่าง)'),
  writeFailure('จำลองบันทึกไม่สำเร็จ (เก็บฟอร์มไว้ + กันส่งซ้ำ)');

  const DemoFaultMode(this.labelTh);
  final String labelTh;
}

class CommunitySurveyApiService {
  CommunitySurveyApiService({
    http.Client? client,
    String? baseUrl,
    String? teamId,
    this.timeout = AppConfig.requestTimeout,
    this.slowDemoDelay = const Duration(seconds: 3),
  })  : _client = client ?? http.Client(),
        baseUrl = (baseUrl ?? AppConfig.apiBaseUrl).trim(),
        teamId = (teamId ?? AppConfig.defaultTeamId).trim();

  final http.Client _client;
  final String baseUrl;
  final Duration timeout;
  final Duration slowDemoDelay;

  String teamId;
  DemoFaultMode faultMode = DemoFaultMode.normal;

  Uri _buildUri(String resource, {String? id, Map<String, String>? query}) {
    final suffix = id == null ? '' : '/${Uri.encodeComponent(id)}';
    final path = '/api/v1/${AppConfig.domainSlug}/$resource$suffix';
    final base = Uri.parse(baseUrl).resolve(path);
    if (query == null || query.isEmpty) return base;
    return base.replace(queryParameters: query);
  }

  Map<String, String> _headers({bool jsonBody = false}) {
    final cleanTeam = teamId.trim();
    if (cleanTeam.isEmpty) {
      throw const ApiException(
        'กรุณาระบุ Team ID (ส่งผ่าน --dart-define=TEAM_ID=team-2569-0010 หรือตั้งค่าในเมนูโหมดเดโม)',
        errorCode: 'MISSING_TEAM_ID',
      );
    }
    return {
      'Accept': 'application/json',
      'X-Team-ID': cleanTeam,
      if (jsonBody) 'Content-Type': 'application/json; charset=utf-8',
    };
  }

  Map<String, dynamic> _decodeJsonObject(http.Response response, String context) {
    final scenario = response.headers['x-scenario'];
    final requestId = response.headers['x-request-id'];

    final text = utf8.decode(response.bodyBytes, allowMalformed: false);
    dynamic decoded;
    try {
      decoded = jsonDecode(text);
    } on FormatException {
      throw DataFormatException(
        'เซิร์ฟเวอร์ส่งข้อมูล $context ที่ไม่ใช่ JSON ที่ถูกต้อง',
        scenario: scenario,
        requestId: requestId,
      );
    }

    if (decoded is! Map<String, dynamic>) {
      throw DataFormatException(
        'โครงสร้างตอบกลับ $context ผิดรูปแบบ (ไม่ใช่ JSON Object)',
        scenario: scenario,
        requestId: requestId,
      );
    }
    return decoded;
  }

  void _throwHttpError(http.Response response, String context) {
    final scenario = response.headers['x-scenario'];
    final requestId = response.headers['x-request-id'];
    String? errorCode;
    String? serverMsg;

    try {
      final body = jsonDecode(utf8.decode(response.bodyBytes, allowMalformed: true));
      if (body is Map<String, dynamic> && body['error'] is Map) {
        final err = body['error'] as Map;
        errorCode = err['code']?.toString();
        serverMsg = err['message']?.toString();
      }
    } catch (_) {
      // Ignore unparseable error body; fall back to HTTP status text.
    }

    String friendly;
    switch (response.statusCode) {
      case 401:
        friendly = 'ไม่ได้รับอนุญาตให้เข้าถึง API (HTTP 401)';
        break;
      case 403:
        friendly =
            'ไม่พบ Team ID หรือยังไม่ได้ยืนยันอีเมลสมาชิกกลุ่ม (HTTP 403 · ตรวจสอบ X-Team-ID)';
        break;
      case 404:
        friendly = 'ไม่พบข้อมูล $context ที่ต้องการ (HTTP 404)';
        break;
      case 429:
        friendly = 'ส่งคำขอถี่เกินกำหนด กรุณารอสักครู่แล้วลองใหม่ (HTTP 429)';
        break;
      default:
        friendly = serverMsg != null && serverMsg.isNotEmpty
            ? 'เกิดข้อผิดพลาดจาก API ($context): $serverMsg'
            : 'โหลดหรือบันทึกข้อมูล $context ไม่สำเร็จ (HTTP ${response.statusCode})';
    }

    throw ApiException(
      friendly,
      statusCode: response.statusCode,
      errorCode: errorCode,
      scenario: scenario,
      requestId: requestId,
    );
  }

  Future<List<T>> _getList<T>(
    String resource,
    T Function(Map<String, dynamic>) parser, {
    String? search,
    String? status,
  }) async {
    if (faultMode == DemoFaultMode.empty) {
      return <T>[];
    }
    if (faultMode == DemoFaultMode.slow) {
      await Future<void>.delayed(slowDemoDelay);
    }
    if (faultMode == DemoFaultMode.networkError) {
      throw const ApiException(
        'ไม่สามารถเชื่อมต่อ API กลางได้ หรือตอบสนองเกินเวลาที่กำหนด (โหมดจำลอง)',
        statusCode: 503,
        errorCode: 'DEMO_NETWORK_ERROR',
        scenario: 'demo_slow_or_error',
      );
    }
    if (faultMode == DemoFaultMode.malformedJson) {
      throw const DataFormatException(
        'ข้อมูลที่ได้รับจาก API มีฟิลด์หายหรือชนิดข้อมูลไม่ถูกต้อง (โหมดจำลอง — ต้องไม่แสดงเป็นหน้าไม่มีข้อมูล)',
        scenario: 'demo_malformed_json',
      );
    }

    final query = <String, String>{
      'page': '1',
      'limit': AppConfig.defaultPageLimit.toString(),
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
      if (status != null && status.trim().isNotEmpty) 'status': status.trim(),
    };

    final uri = _buildUri(resource, query: query);
    http.Response response;
    try {
      response = await _client.get(uri, headers: _headers()).timeout(timeout);
    } on TimeoutException {
      throw const ApiException(
        'API ตอบสนองช้ากว่าปกติ (หมดเวลา 40 วินาที) กรุณาลองใหม่อีกครั้ง',
        errorCode: 'TIMEOUT',
      );
    } on http.ClientException catch (e) {
      throw ApiException('ไม่สามารถเชื่อมต่อเซิร์ฟเวอร์ได้: ${e.message}');
    } catch (e) {
      if (e is ApiException || e is DataFormatException) rethrow;
      throw ApiException('เกิดข้อผิดพลาดเครือข่าย: $e');
    }

    if (response.statusCode != 200) {
      _throwHttpError(response, resource);
    }

    final scenario = response.headers['x-scenario'];
    final requestId = response.headers['x-request-id'];
    final decoded = _decodeJsonObject(response, resource);

    if (!decoded.containsKey('data') || decoded['data'] is! List) {
      throw DataFormatException(
        'ข้อมูลรายการ $resource ผิดรูปแบบ (ไม่พบลิสต์ "data")',
        scenario: scenario,
        requestId: requestId,
      );
    }

    final rawList = decoded['data'] as List;
    final items = <T>[];
    for (final rawItem in rawList) {
      try {
        final map = JsonGuard.asObject(rawItem, resource);
        items.add(parser(map));
      } on DataFormatException catch (e) {
        throw DataFormatException(
          e.message,
          scenario: e.scenario ?? scenario,
          requestId: e.requestId ?? requestId,
        );
      }
    }
    return items;
  }

  Future<T> _writeItem<T>({
    required String method, // 'POST' or 'PATCH'
    required String resource,
    String? id,
    required Map<String, dynamic> payload,
    required T Function(Map<String, dynamic>) parser,
  }) async {
    if (faultMode == DemoFaultMode.writeFailure) {
      throw const ApiException(
        'บันทึกข้อมูลไม่สำเร็จเนื่องจากเซิร์ฟเวอร์ขัดข้อง (โหมดจำลอง — ข้อมูลที่คุณกรอกยังถูกเก็บไว้)',
        statusCode: 500,
        errorCode: 'DEMO_WRITE_FAILURE',
        scenario: 'demo_write_failure',
      );
    }
    if (faultMode == DemoFaultMode.slow) {
      await Future<void>.delayed(slowDemoDelay);
    }
    if (faultMode == DemoFaultMode.networkError) {
      throw const ApiException(
        'ไม่สามารถส่งข้อมูลไปยัง API ได้ กรุณาตรวจสอบอินเทอร์เน็ตแล้วลองใหม่',
        statusCode: 503,
        errorCode: 'DEMO_NETWORK_ERROR',
        scenario: 'demo_slow_or_error',
      );
    }
    if (faultMode == DemoFaultMode.malformedJson) {
      throw const DataFormatException(
        'คำตอบหลังบันทึกข้อมูลผิดรูปแบบ ไม่สามารถยืนยันการบันทึกได้',
        scenario: 'demo_malformed_json',
      );
    }

    // Per BU API guide Card 03: BOTH POST and PATCH must include non-empty title.
    final title = payload['title'];
    if (title is! String || title.trim().isEmpty) {
      throw const ApiException(
        'ต้องระบุชื่อเรื่อง (title) ที่ไม่ว่างก่อนส่งข้อมูลไปยัง API',
        errorCode: 'VALIDATION_ERROR',
      );
    }

    final uri = _buildUri(resource, id: id);
    final encoded = utf8.encode(jsonEncode(payload));
    http.Response response;
    try {
      if (method == 'POST') {
        response = await _client
            .post(uri, headers: _headers(jsonBody: true), body: encoded)
            .timeout(timeout);
      } else {
        response = await _client
            .patch(uri, headers: _headers(jsonBody: true), body: encoded)
            .timeout(timeout);
      }
    } on TimeoutException {
      throw const ApiException(
        'การบันทึกข้อมูลหมดเวลา (40 วินาที) ข้อมูลที่คุณกรอกยังคงอยู่ กรุณาลองใหม่',
        errorCode: 'TIMEOUT',
      );
    } on http.ClientException catch (e) {
      throw ApiException('ส่งข้อมูลไม่สำเร็จ: ${e.message}');
    } catch (e) {
      if (e is ApiException || e is DataFormatException) rethrow;
      throw ApiException('เกิดข้อผิดพลาดระหว่างบันทึกข้อมูล: $e');
    }

    if (response.statusCode != 200 && response.statusCode != 201) {
      _throwHttpError(response, resource);
    }

    final scenario = response.headers['x-scenario'];
    final requestId = response.headers['x-request-id'];
    final decoded = _decodeJsonObject(response, resource);

    // Per BU API guide Card 04: Do NOT trust HTTP 200 alone!
    // Under empty / wrong_type / missing_field faults, server may return HTTP 200
    // with [] or malformed data without persisting the write.
    if (!decoded.containsKey('data') || decoded['data'] is! Map) {
      throw DataFormatException(
        'เซิร์ฟเวอร์ตอบกลับผิดรูปแบบหรือไม่ยืนยันข้อมูลที่บันทึก (ห้ามถือว่าบันทึกสำเร็จ)',
        scenario: scenario,
        requestId: requestId,
      );
    }

    try {
      final dataMap = JsonGuard.asObject(decoded['data'], resource);
      return parser(dataMap);
    } on DataFormatException catch (e) {
      throw DataFormatException(
        'ไม่สามารถยืนยันผลลัพธ์หลังบันทึก: ${e.message}',
        scenario: e.scenario ?? scenario,
        requestId: e.requestId ?? requestId,
      );
    }
  }

  // ---- 1. Surveys ----
  Future<List<Survey>> fetchSurveys({String? search}) =>
      _getList('surveys', Survey.fromJson, search: search);

  // ---- 2. Questions ----
  Future<List<SurveyQuestion>> fetchQuestions({String? surveyId}) async {
    final all = await _getList('questions', SurveyQuestion.fromJson);
    if (surveyId == null || surveyId.isEmpty) return all;
    return all.where((q) => q.surveyId == surveyId).toList();
  }

  // ---- 3. Responses (GET + POST) ----
  Future<List<SurveyResponseItem>> fetchResponses({String? surveyId}) async {
    final all = await _getList('responses', SurveyResponseItem.fromJson);
    if (surveyId == null || surveyId.isEmpty) return all;
    return all.where((r) => r.surveyId == surveyId).toList();
  }

  Future<SurveyResponseItem> submitResponse({
    required Survey survey,
    required SurveyQuestion question,
    required int rating,
    required String comment,
  }) {
    final cleanComment = comment.trim();
    return _writeItem<SurveyResponseItem>(
      method: 'POST',
      resource: 'responses',
      payload: {
        'title': 'คำตอบ: ${survey.title}',
        'description': cleanComment.isEmpty
            ? 'ประเมินคะแนน $rating/${question.maximum}'
            : cleanComment,
        'status': 'active',
        'survey_id': survey.id,
        'question_id': question.id,
        'related': {
          'surveys_id': survey.id,
          'questions_id': question.id,
        },
        'rating': rating,
        'comment': cleanComment,
        'submitted_at': DateTime.now().toUtc().toIso8601String(),
        'location': {
          'name': survey.location.name,
          'address': survey.location.address,
        },
      },
      parser: SurveyResponseItem.fromJson,
    );
  }

  // ---- 4. Issues (GET + POST + PATCH upvote) ----
  Future<List<CommunityIssue>> fetchIssues({String? surveyId}) async {
    final all = await _getList('issues', CommunityIssue.fromJson);
    if (surveyId == null || surveyId.isEmpty) return all;
    return all.where((i) => i.surveyId == surveyId).toList();
  }

  Future<CommunityIssue> createIssue({
    required Survey survey,
    required String title,
    required String description,
    required String priority,
  }) {
    return _writeItem<CommunityIssue>(
      method: 'POST',
      resource: 'issues',
      payload: {
        'title': title.trim(),
        'description': description.trim(),
        'status': 'proposed',
        'priority': priority,
        'vote_count': 1,
        'survey_id': survey.id,
        'related': {'surveys_id': survey.id},
        'location': {
          'name': survey.location.name,
          'address': survey.location.address,
        },
      },
      parser: CommunityIssue.fromJson,
    );
  }

  Future<CommunityIssue> upvoteIssue(CommunityIssue issue) {
    return _writeItem<CommunityIssue>(
      method: 'PATCH',
      resource: 'issues',
      id: issue.id,
      payload: {
        'title': issue.title,
        'vote_count': issue.voteCount + 1,
      },
      parser: CommunityIssue.fromJson,
    );
  }

  // ---- 5. Polls (GET + PATCH vote) ----
  Future<List<CommunityPoll>> fetchPolls({String? issueId}) async {
    final all = await _getList('polls', CommunityPoll.fromJson);
    if (issueId == null || issueId.isEmpty) return all;
    return all.where((p) => p.issueId == issueId).toList();
  }

  Future<CommunityPoll> votePoll(CommunityPoll poll, int optionIndex) {
    if (optionIndex < 0 || optionIndex >= poll.voteCounts.length) {
      throw const ApiException('ตัวเลือกโหวตไม่ถูกต้อง', errorCode: 'INVALID_OPTION');
    }
    final nextCounts = List<int>.from(poll.voteCounts);
    nextCounts[optionIndex] = nextCounts[optionIndex] + 1;
    return _writeItem<CommunityPoll>(
      method: 'PATCH',
      resource: 'polls',
      id: poll.id,
      payload: {
        'title': poll.title,
        'options': poll.options,
        'vote_counts': nextCounts,
      },
      parser: CommunityPoll.fromJson,
    );
  }

  // ---- 6. Results ----
  Future<List<SurveyResult>> fetchResults({String? surveyId}) async {
    final all = await _getList('results', SurveyResult.fromJson);
    if (surveyId == null || surveyId.isEmpty) return all;
    return all.where((r) => r.surveyId == surveyId).toList();
  }
}
