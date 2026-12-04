import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import '../models/common_models.dart';
import '../models/issue.dart';
import '../models/poll.dart';
import '../models/survey.dart';
import '../models/survey_result.dart';
import 'error_log_service.dart';

/// Client-side fault simulator for demonstrating all 4 required error states
/// PLUS partial section failure and partial item-level corruption localization.
enum DemoFaultMode {
  normal('ปกติ (เชื่อมต่อ API จริง)'),
  empty('จำลองไม่มีข้อมูล (Empty State)'),
  slow('จำลองโหลดช้า 3 วินาที (โชว์ Loading & กันกดส่งซ้ำ)'),
  networkError('จำลอง API ขัดข้องทั้งหน้า / เน็ตล่ม + ปุ่มลองใหม่'),
  malformedJson('จำลอง JSON ผิดรูปแบบทั้งชุด (ต้องไม่แสดงว่าว่าง)'),
  writeFailure('จำลองบันทึกไม่สำเร็จ (เก็บฟอร์มไว้ + กันส่งซ้ำ)'),
  partialSectionError(
    'จำลองพังเฉพาะบางส่วน (/results & /issues พัง — ส่วนอื่นยังใช้งานได้!)',
  ),
  partialItemCorruption(
    'จำลองข้อมูลเสียเฉพาะ 1 รายการ (11 รายการดียังใช้ได้ + ชี้พิกัดฟิลด์ผิด)',
  );

  const DemoFaultMode(this.labelTh);
  final String labelTh;
}

class CommunitySurveyApiService {
  CommunitySurveyApiService({
    http.Client? client,
    String? baseUrl,
    String? teamId,
    ErrorLogService? errorLog,
    this.timeout = AppConfig.requestTimeout,
    this.slowDemoDelay = const Duration(seconds: 3),
  })  : _client = client ?? http.Client(),
        baseUrl = (baseUrl ?? AppConfig.apiBaseUrl).trim(),
        teamId = (teamId ?? AppConfig.defaultTeamId).trim(),
        errorLog = errorLog ?? ErrorLogService.instance;

  final http.Client _client;
  final String baseUrl;
  final ErrorLogService errorLog;
  final Duration timeout;
  final Duration slowDemoDelay;

  String teamId;
  DemoFaultMode faultMode = DemoFaultMode.normal;

  String _endpointPath(String resource, {String? id}) {
    final suffix = id == null ? '' : '/${Uri.encodeComponent(id)}';
    return '/api/v1/${AppConfig.domainSlug}/$resource$suffix';
  }

  Uri _buildUri(String resource, {String? id, Map<String, String>? query}) {
    final base = Uri.parse(baseUrl).resolve(_endpointPath(resource, id: id));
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

  Map<String, dynamic> _decodeJsonObject(
    http.Response response,
    String resource, {
    required String endpoint,
  }) {
    final scenario = response.headers['x-scenario'];
    final requestId = response.headers['x-request-id'];

    final text = utf8.decode(response.bodyBytes, allowMalformed: false);
    dynamic decoded;
    try {
      decoded = jsonDecode(text);
    } on FormatException catch (fe) {
      throw DataFormatException(
        'เซิร์ฟเวอร์ส่งข้อมูล $resource ที่ไม่ใช่ JSON ที่ถูกต้อง',
        endpoint: endpoint,
        fieldPath: '<root>',
        expectedType: 'JSON Object',
        actualValue: 'FormatException (${fe.message})',
        scenario: scenario,
        requestId: requestId,
      );
    }

    if (decoded is! Map<String, dynamic>) {
      throw DataFormatException(
        'โครงสร้างตอบกลับ $resource ผิดรูปแบบ (ไม่ใช่ JSON Object)',
        endpoint: endpoint,
        fieldPath: '<root>',
        expectedType: 'JSON Object',
        actualValue: decoded.runtimeType.toString(),
        scenario: scenario,
        requestId: requestId,
      );
    }
    return decoded;
  }

  void _throwHttpError(
    http.Response response,
    String resource, {
    required String method,
    required String endpoint,
  }) {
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
        friendly = 'ไม่พบข้อมูล $resource ที่ต้องการ (HTTP 404)';
        break;
      case 429:
        friendly = 'ส่งคำขอถี่เกินกำหนด กรุณารอสักครู่แล้วลองใหม่ (HTTP 429)';
        break;
      default:
        friendly = serverMsg != null && serverMsg.isNotEmpty
            ? 'เกิดข้อผิดพลาดจาก API ($resource): $serverMsg'
            : 'โหลดหรือบันทึกข้อมูล $resource ไม่สำเร็จ (HTTP ${response.statusCode})';
    }

    throw ApiException(
      friendly,
      statusCode: response.statusCode,
      errorCode: errorCode,
      scenario: scenario,
      requestId: requestId,
      method: method,
      endpoint: endpoint,
    );
  }

  /// Layer-2 list loader with pinpoint item-level fault isolation.
  /// - If top-level JSON is broken OR every item in a non-empty list fails,
  ///   throws `DataFormatException` (never disguising faults as Empty).
  /// - If only a subset of items have schema errors, recovers all valid items
  ///   and reports exact `ItemParseIssue` coordinates (index, id, field, type).
  Future<ParsedListResult<T>> _getListDetailed<T>(
    String resource,
    T Function(Map<String, dynamic>) parser, {
    String? search,
    String? status,
    String screen = 'App',
    String? section,
  }) async {
    final endpoint = _endpointPath(resource);
    final secLabel = section ?? 'GET /$resource';

    if (faultMode == DemoFaultMode.empty) {
      return ParsedListResult<T>(items: <T>[], endpoint: endpoint);
    }
    if (faultMode == DemoFaultMode.slow) {
      await Future<void>.delayed(slowDemoDelay);
    }
    if (faultMode == DemoFaultMode.partialSectionError &&
        (resource == 'results' || resource == 'issues')) {
      final err = ApiException(
        'เซิร์ฟเวอร์จำลองขัดข้องเฉพาะเส้น /$resource (ส่วนอื่นของหน้ายังใช้งานได้ตามปกติ)',
        statusCode: 503,
        errorCode: 'PARTIAL_SECTION_FAULT',
        scenario: 'demo_partial_section_error',
        method: 'GET',
        endpoint: endpoint,
        screen: screen,
        section: secLabel,
      );
      errorLog.recordException(err, screen: screen, section: secLabel, method: 'GET', endpoint: endpoint);
      throw err;
    }
    if (faultMode == DemoFaultMode.networkError) {
      final err = ApiException(
        'ไม่สามารถเชื่อมต่อ API กลางได้ หรือตอบสนองเกินเวลาที่กำหนด (โหมดจำลอง)',
        statusCode: 503,
        errorCode: 'DEMO_NETWORK_ERROR',
        scenario: 'demo_slow_or_error',
        method: 'GET',
        endpoint: endpoint,
        screen: screen,
        section: secLabel,
      );
      errorLog.recordException(err, screen: screen, section: secLabel, method: 'GET', endpoint: endpoint);
      throw err;
    }
    if (faultMode == DemoFaultMode.malformedJson) {
      final err = DataFormatException(
        'ข้อมูลที่ได้รับจาก API มีฟิลด์หายหรือชนิดข้อมูลไม่ถูกต้อง (โหมดจำลอง — ต้องไม่แสดงเป็นหน้าไม่มีข้อมูล)',
        endpoint: endpoint,
        screen: screen,
        section: secLabel,
        fieldPath: 'data[*].title',
        expectedType: 'String',
        actualValue: 'null / corrupted JSON',
        scenario: 'demo_malformed_json',
      );
      errorLog.recordException(err, screen: screen, section: secLabel, method: 'GET', endpoint: endpoint);
      throw err;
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
      final err = ApiException(
        'API ตอบสนองช้ากว่าปกติ (หมดเวลา 40 วินาที) กรุณาลองใหม่อีกครั้ง',
        errorCode: 'TIMEOUT',
        method: 'GET',
        endpoint: endpoint,
        screen: screen,
        section: secLabel,
      );
      errorLog.recordException(err, screen: screen, section: secLabel, method: 'GET', endpoint: endpoint);
      throw err;
    } on http.ClientException catch (e) {
      final err = ApiException(
        'ไม่สามารถเชื่อมต่อเซิร์ฟเวอร์ได้: ${e.message}',
        method: 'GET',
        endpoint: endpoint,
        screen: screen,
        section: secLabel,
      );
      errorLog.recordException(err, screen: screen, section: secLabel, method: 'GET', endpoint: endpoint);
      throw err;
    } catch (e) {
      if (e is ApiException || e is DataFormatException) {
        errorLog.recordException(e, screen: screen, section: secLabel, method: 'GET', endpoint: endpoint);
        rethrow;
      }
      final err = ApiException(
        'เกิดข้อผิดพลาดเครือข่าย: $e',
        method: 'GET',
        endpoint: endpoint,
        screen: screen,
        section: secLabel,
      );
      errorLog.recordException(err, screen: screen, section: secLabel, method: 'GET', endpoint: endpoint);
      throw err;
    }

    if (response.statusCode != 200) {
      try {
        _throwHttpError(response, resource, method: 'GET', endpoint: endpoint);
      } catch (e) {
        errorLog.recordException(e, screen: screen, section: secLabel, method: 'GET', endpoint: endpoint);
        rethrow;
      }
    }

    final scenario = response.headers['x-scenario'];
    final requestId = response.headers['x-request-id'];
    late final Map<String, dynamic> decoded;
    try {
      decoded = _decodeJsonObject(response, resource, endpoint: endpoint);
    } catch (e) {
      errorLog.recordException(e, screen: screen, section: secLabel, method: 'GET', endpoint: endpoint);
      rethrow;
    }

    if (!decoded.containsKey('data') || decoded['data'] is! List) {
      final err = DataFormatException(
        'ข้อมูลรายการ $resource ผิดรูปแบบ (ไม่พบลิสต์ "data")',
        endpoint: endpoint,
        screen: screen,
        section: secLabel,
        fieldPath: 'data',
        expectedType: 'List',
        actualValue: decoded['data']?.runtimeType.toString() ?? 'missing',
        scenario: scenario,
        requestId: requestId,
      );
      errorLog.recordException(err, screen: screen, section: secLabel, method: 'GET', endpoint: endpoint);
      throw err;
    }

    final rawList = decoded['data'] as List;
    final items = <T>[];
    final itemIssues = <ItemParseIssue>[];
    DataFormatException? firstItemError;

    for (var idx = 0; idx < rawList.length; idx++) {
      var rawItem = rawList[idx];
      // Demo mode: corrupt ONLY item #3 (index 2) so 11 valid items still render
      // and the app pinpoints the exact record #id + broken field!
      if (faultMode == DemoFaultMode.partialItemCorruption &&
          rawList.length >= 3 &&
          idx == 2 &&
          rawItem is Map) {
        rawItem = Map<String, dynamic>.from(rawItem)..['title'] = 12345;
      }

      String recId = 'unknown';
      if (rawItem is Map && rawItem['id'] != null) {
        recId = rawItem['id'].toString();
      }

      try {
        final map = JsonGuard.asObject(rawItem, resource);
        items.add(parser(map));
      } on DataFormatException catch (e) {
        final enriched = e.withContext(
          endpoint: endpoint,
          screen: screen,
          section: secLabel,
          itemIndex: idx + 1,
          recordId: recId,
          scenario: e.scenario ?? scenario ?? (faultMode == DemoFaultMode.partialItemCorruption ? 'demo_partial_item_fault' : null),
          requestId: e.requestId ?? requestId,
        );
        firstItemError ??= enriched;
        itemIssues.add(
          ItemParseIssue(
            resource: resource,
            endpoint: endpoint,
            itemIndex: idx + 1,
            recordId: recId,
            message: enriched.message,
            fieldPath: enriched.fieldPath,
            expectedType: enriched.expectedType,
            actualValue: enriched.actualValue,
            scenario: enriched.scenario,
            requestId: enriched.requestId,
          ),
        );
      }
    }

    // If EVERY record in a non-empty list failed (e.g., server-wide wrong_type
    // or missing_field fault), throw DataFormatException — NEVER fake Empty State!
    if (rawList.isNotEmpty && items.isEmpty && firstItemError != null) {
      errorLog.recordException(
        firstItemError,
        screen: screen,
        section: secLabel,
        method: 'GET',
        endpoint: endpoint,
      );
      throw firstItemError;
    }

    if (itemIssues.isNotEmpty) {
      errorLog.recordPartialIssues(itemIssues, screen: screen, section: secLabel);
    }

    return ParsedListResult<T>(
      items: items,
      issues: itemIssues,
      totalRawCount: rawList.length,
      endpoint: endpoint,
      scenario: scenario,
      requestId: requestId,
    );
  }

  Future<T> _writeItem<T>({
    required String method, // 'POST' or 'PATCH'
    required String resource,
    String? id,
    required Map<String, dynamic> payload,
    required T Function(Map<String, dynamic>) parser,
    String screen = 'App',
    String? section,
    String? step,
  }) async {
    final endpoint = _endpointPath(resource, id: id);
    final secLabel = section ?? '$method /$resource';

    if (faultMode == DemoFaultMode.writeFailure) {
      final err = ApiException(
        'บันทึกข้อมูลไม่สำเร็จเนื่องจากเซิร์ฟเวอร์ขัดข้อง (โหมดจำลอง — ข้อมูลที่คุณกรอกยังถูกเก็บไว้)',
        statusCode: 500,
        errorCode: 'DEMO_WRITE_FAILURE',
        scenario: 'demo_write_failure',
        method: method,
        endpoint: endpoint,
        screen: screen,
        section: secLabel,
        step: step,
      );
      errorLog.recordException(err, screen: screen, section: secLabel, method: method, endpoint: endpoint);
      throw err;
    }
    if (faultMode == DemoFaultMode.slow) {
      await Future<void>.delayed(slowDemoDelay);
    }
    if (faultMode == DemoFaultMode.networkError) {
      final err = ApiException(
        'ไม่สามารถส่งข้อมูลไปยัง API ได้ กรุณาตรวจสอบอินเทอร์เน็ตแล้วลองใหม่',
        statusCode: 503,
        errorCode: 'DEMO_NETWORK_ERROR',
        scenario: 'demo_slow_or_error',
        method: method,
        endpoint: endpoint,
        screen: screen,
        section: secLabel,
        step: step,
      );
      errorLog.recordException(err, screen: screen, section: secLabel, method: method, endpoint: endpoint);
      throw err;
    }
    if (faultMode == DemoFaultMode.malformedJson) {
      final err = DataFormatException(
        'คำตอบหลังบันทึกข้อมูลผิดรูปแบบ ไม่สามารถยืนยันการบันทึกได้',
        endpoint: endpoint,
        screen: screen,
        section: secLabel,
        fieldPath: 'data',
        expectedType: 'Map<String, dynamic>',
        actualValue: 'malformed',
        scenario: 'demo_malformed_json',
      );
      errorLog.recordException(err, screen: screen, section: secLabel, method: method, endpoint: endpoint);
      throw err;
    }

    // Per BU API guide Card 03: BOTH POST and PATCH must include non-empty title.
    final title = payload['title'];
    if (title is! String || title.trim().isEmpty) {
      final err = ApiException(
        'ต้องระบุชื่อเรื่อง (title) ที่ไม่ว่างก่อนส่งข้อมูลไปยัง API',
        errorCode: 'VALIDATION_ERROR',
        method: method,
        endpoint: endpoint,
        screen: screen,
        section: secLabel,
        step: step,
      );
      errorLog.recordException(err, screen: screen, section: secLabel, method: method, endpoint: endpoint);
      throw err;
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
      final err = ApiException(
        'การบันทึกข้อมูลหมดเวลา (40 วินาที) ข้อมูลที่คุณกรอกยังคงอยู่ กรุณาลองใหม่',
        errorCode: 'TIMEOUT',
        method: method,
        endpoint: endpoint,
        screen: screen,
        section: secLabel,
        step: step,
      );
      errorLog.recordException(err, screen: screen, section: secLabel, method: method, endpoint: endpoint);
      throw err;
    } on http.ClientException catch (e) {
      final err = ApiException(
        'ส่งข้อมูลไม่สำเร็จ: ${e.message}',
        method: method,
        endpoint: endpoint,
        screen: screen,
        section: secLabel,
        step: step,
      );
      errorLog.recordException(err, screen: screen, section: secLabel, method: method, endpoint: endpoint);
      throw err;
    } catch (e) {
      if (e is ApiException || e is DataFormatException) {
        errorLog.recordException(e, screen: screen, section: secLabel, method: method, endpoint: endpoint);
        rethrow;
      }
      final err = ApiException(
        'เกิดข้อผิดพลาดระหว่างบันทึกข้อมูล: $e',
        method: method,
        endpoint: endpoint,
        screen: screen,
        section: secLabel,
        step: step,
      );
      errorLog.recordException(err, screen: screen, section: secLabel, method: method, endpoint: endpoint);
      throw err;
    }

    if (response.statusCode != 200 && response.statusCode != 201) {
      try {
        _throwHttpError(response, resource, method: method, endpoint: endpoint);
      } catch (e) {
        errorLog.recordException(e, screen: screen, section: secLabel, method: method, endpoint: endpoint);
        rethrow;
      }
    }

    final scenario = response.headers['x-scenario'];
    final requestId = response.headers['x-request-id'];
    final decoded = _decodeJsonObject(response, resource, endpoint: endpoint);

    // Per BU API guide Card 04: Do NOT trust HTTP 200 alone!
    if (!decoded.containsKey('data') || decoded['data'] is! Map) {
      final err = DataFormatException(
        'เซิร์ฟเวอร์ตอบกลับผิดรูปแบบหรือไม่ยืนยันข้อมูลที่บันทึก (ห้ามถือว่าบันทึกสำเร็จ)',
        endpoint: endpoint,
        screen: screen,
        section: secLabel,
        fieldPath: 'data',
        expectedType: 'Map<String, dynamic>',
        actualValue: decoded['data']?.runtimeType.toString() ?? 'missing',
        scenario: scenario,
        requestId: requestId,
      );
      errorLog.recordException(err, screen: screen, section: secLabel, method: method, endpoint: endpoint);
      throw err;
    }

    try {
      final dataMap = JsonGuard.asObject(decoded['data'], resource);
      return parser(dataMap);
    } on DataFormatException catch (e) {
      final enriched = e.withContext(
        endpoint: endpoint,
        screen: screen,
        section: secLabel,
        scenario: e.scenario ?? scenario,
        requestId: e.requestId ?? requestId,
      );
      errorLog.recordException(enriched, screen: screen, section: secLabel, method: method, endpoint: endpoint);
      throw enriched;
    }
  }

  Future<void> _deleteItem({
    required String resource,
    required String id,
    String screen = 'App',
    String? section,
  }) async {
    final endpoint = _endpointPath(resource, id: id);
    final secLabel = section ?? 'DELETE /$resource';

    if (faultMode == DemoFaultMode.writeFailure) {
      final err = ApiException(
        'ลบข้อมูลไม่สำเร็จเนื่องจากเซิร์ฟเวอร์ขัดข้อง (โหมดจำลอง)',
        statusCode: 500,
        errorCode: 'DEMO_WRITE_FAILURE',
        scenario: 'demo_write_failure',
        method: 'DELETE',
        endpoint: endpoint,
        screen: screen,
        section: secLabel,
      );
      errorLog.recordException(err, screen: screen, section: secLabel, method: 'DELETE', endpoint: endpoint);
      throw err;
    }
    if (faultMode == DemoFaultMode.slow) {
      await Future<void>.delayed(slowDemoDelay);
    }
    if (faultMode == DemoFaultMode.networkError) {
      final err = ApiException(
        'ไม่สามารถเชื่อมต่อ API เพื่อลบข้อมูลได้',
        statusCode: 503,
        errorCode: 'DEMO_NETWORK_ERROR',
        scenario: 'demo_slow_or_error',
        method: 'DELETE',
        endpoint: endpoint,
        screen: screen,
        section: secLabel,
      );
      errorLog.recordException(err, screen: screen, section: secLabel, method: 'DELETE', endpoint: endpoint);
      throw err;
    }

    final uri = _buildUri(resource, id: id);
    http.Response response;
    try {
      response = await _client.delete(uri, headers: _headers()).timeout(timeout);
    } on TimeoutException {
      final err = ApiException(
        'การลบข้อมูลหมดเวลา (40 วินาที)',
        errorCode: 'TIMEOUT',
        method: 'DELETE',
        endpoint: endpoint,
        screen: screen,
        section: secLabel,
      );
      errorLog.recordException(err, screen: screen, section: secLabel, method: 'DELETE', endpoint: endpoint);
      throw err;
    } catch (e) {
      if (e is ApiException) rethrow;
      final err = ApiException(
        'ลบข้อมูลไม่สำเร็จ: $e',
        method: 'DELETE',
        endpoint: endpoint,
        screen: screen,
        section: secLabel,
      );
      errorLog.recordException(err, screen: screen, section: secLabel, method: 'DELETE', endpoint: endpoint);
      throw err;
    }

    if (response.statusCode != 200 && response.statusCode != 204) {
      try {
        _throwHttpError(response, resource, method: 'DELETE', endpoint: endpoint);
      } catch (e) {
        errorLog.recordException(e, screen: screen, section: secLabel, method: 'DELETE', endpoint: endpoint);
        rethrow;
      }
    }
  }

  // ---- 1. Surveys (GET + POST + PATCH status) ----
  Future<ParsedListResult<Survey>> fetchSurveysDetailed({
    String? search,
    String screen = 'SurveysTab',
    String section = 'รายการแบบสำรวจ',
  }) =>
      _getListDetailed(
        'surveys',
        Survey.fromJson,
        search: search,
        screen: screen,
        section: section,
      );

  Future<List<Survey>> fetchSurveys({String? search}) async =>
      (await fetchSurveysDetailed(search: search)).items;

  Future<Survey> createSurvey({
    required String title,
    required String description,
    required String communityName,
    required String endsOn,
    required bool anonymous,
    String screen = 'SurveysTab',
  }) {
    final today = DateTime.now().toIso8601String().split('T').first;
    return _writeItem<Survey>(
      method: 'POST',
      resource: 'surveys',
      screen: screen,
      section: 'สร้างแบบสำรวจ (Step 1/2)',
      step: 'Step 1/2: POST /surveys',
      payload: {
        'title': title.trim(),
        'description': description.trim(),
        'status': 'active',
        'starts_on': today,
        'ends_on': endsOn.trim(),
        'anonymous': anonymous,
        'response_count': 0,
        'location': {
          'name': communityName.trim(),
          'address': '${communityName.trim()} เขตเมืองสาธิต กรุงเทพมหานคร 10000',
        },
      },
      parser: Survey.fromJson,
    );
  }

  Future<Survey> updateSurveyStatus(
    Survey survey,
    String nextStatus, {
    String screen = 'SurveysTab',
  }) {
    return _writeItem<Survey>(
      method: 'PATCH',
      resource: 'surveys',
      id: survey.id,
      screen: screen,
      section: 'เปลี่ยนสถานะแบบสำรวจ',
      payload: {
        'title': survey.title,
        'status': nextStatus,
      },
      parser: Survey.fromJson,
    );
  }

  // ---- 2. Questions (GET + POST) ----
  Future<ParsedListResult<SurveyQuestion>> fetchQuestionsDetailed({
    String? surveyId,
    String screen = 'SurveyDetailScreen',
    String section = 'ชุดคำถามแบบสำรวจ',
  }) async {
    final res = await _getListDetailed(
      'questions',
      SurveyQuestion.fromJson,
      screen: screen,
      section: section,
    );
    if (surveyId == null || surveyId.isEmpty) return res;
    return res.whereItems((q) => q.surveyId == surveyId);
  }

  Future<List<SurveyQuestion>> fetchQuestions({String? surveyId}) async =>
      (await fetchQuestionsDetailed(surveyId: surveyId)).items;

  Future<SurveyQuestion> createQuestion({
    required Survey survey,
    required String title,
    required String description,
    String minLabel = 'ควรปรับปรุงมาก',
    String maxLabel = 'พึงพอใจมาก',
    int minimum = 1,
    int maximum = 5,
    bool requiredField = true,
    String screen = 'SurveysTab',
  }) {
    return _writeItem<SurveyQuestion>(
      method: 'POST',
      resource: 'questions',
      screen: screen,
      section: 'สร้างคำถามแบบสำรวจ (Step 2/2)',
      step: 'Step 2/2: POST /questions',
      payload: {
        'title': title.trim(),
        'description': description.trim().isEmpty
            ? 'ให้คะแนนตามประสบการณ์จริงของลูกบ้าน ($minimum–$maximum)'
            : description.trim(),
        'status': 'active',
        'survey_id': survey.id,
        'related': {'surveys_id': survey.id},
        'question_type': 'rating',
        'minimum': minimum,
        'maximum': maximum,
        'required': requiredField,
        'labels': {
          '$minimum': minLabel.trim().isEmpty ? 'น้อยที่สุด' : minLabel.trim(),
          '$maximum': maxLabel.trim().isEmpty ? 'มากที่สุด' : maxLabel.trim(),
        },
        'location': {
          'name': survey.location.name,
          'address': survey.location.address,
        },
      },
      parser: SurveyQuestion.fromJson,
    );
  }

  // ---- 3. Responses (GET + POST + PATCH + DELETE) ----
  Future<ParsedListResult<SurveyResponseItem>> fetchResponsesDetailed({
    String? surveyId,
    String screen = 'SurveyDetailScreen',
    String section = 'คำตอบจากเซิร์ฟเวอร์',
  }) async {
    final res = await _getListDetailed(
      'responses',
      SurveyResponseItem.fromJson,
      screen: screen,
      section: section,
    );
    if (surveyId == null || surveyId.isEmpty) return res;
    return res.whereItems((r) => r.surveyId == surveyId);
  }

  Future<List<SurveyResponseItem>> fetchResponses({String? surveyId}) async =>
      (await fetchResponsesDetailed(surveyId: surveyId)).items;

  Future<SurveyResponseItem> submitResponse({
    required Survey survey,
    required SurveyQuestion question,
    required int rating,
    required String comment,
    String screen = 'SurveyDetailScreen',
  }) {
    final cleanComment = comment.trim();
    return _writeItem<SurveyResponseItem>(
      method: 'POST',
      resource: 'responses',
      screen: screen,
      section: 'ส่งคำตอบแบบสำรวจ',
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

  Future<SurveyResponseItem> updateResponse({
    required SurveyResponseItem existing,
    required int rating,
    required String comment,
    String screen = 'SurveyDetailScreen',
  }) {
    final cleanComment = comment.trim();
    return _writeItem<SurveyResponseItem>(
      method: 'PATCH',
      resource: 'responses',
      id: existing.id,
      screen: screen,
      section: 'แก้ไขคำตอบแบบสำรวจ',
      payload: {
        'title': existing.title,
        'rating': rating,
        'comment': cleanComment,
        'description': cleanComment.isEmpty ? 'แก้ไขคะแนน $rating/5' : cleanComment,
      },
      parser: SurveyResponseItem.fromJson,
    );
  }

  Future<void> deleteResponse(
    String responseId, {
    String screen = 'SurveyDetailScreen',
  }) {
    return _deleteItem(
      resource: 'responses',
      id: responseId,
      screen: screen,
      section: 'ลบคำตอบของตนเอง',
    );
  }

  // ---- 4. Issues (GET + POST + PATCH upvote + PATCH status) ----
  Future<ParsedListResult<CommunityIssue>> fetchIssuesDetailed({
    String? surveyId,
    String screen = 'IssuesTab',
    String section = 'ประเด็นชุมชน',
  }) async {
    final res = await _getListDetailed(
      'issues',
      CommunityIssue.fromJson,
      screen: screen,
      section: section,
    );
    if (surveyId == null || surveyId.isEmpty) return res;
    return res.whereItems((i) => i.surveyId == surveyId);
  }

  Future<List<CommunityIssue>> fetchIssues({String? surveyId}) async =>
      (await fetchIssuesDetailed(surveyId: surveyId)).items;

  Future<CommunityIssue> createIssue({
    required Survey survey,
    required String title,
    required String description,
    required String priority,
    String screen = 'IssuesTab',
  }) {
    return _writeItem<CommunityIssue>(
      method: 'POST',
      resource: 'issues',
      screen: screen,
      section: 'เสนอประเด็นชุมชนใหม่',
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

  Future<CommunityIssue> upvoteIssue(
    CommunityIssue issue, {
    String screen = 'IssuesTab',
  }) {
    return _writeItem<CommunityIssue>(
      method: 'PATCH',
      resource: 'issues',
      id: issue.id,
      screen: screen,
      section: 'โหวตสนับสนุนประเด็น',
      payload: {
        'title': issue.title,
        'vote_count': issue.voteCount + 1,
      },
      parser: CommunityIssue.fromJson,
    );
  }

  Future<CommunityIssue> updateIssueStatus(
    CommunityIssue issue,
    String nextStatus, {
    String screen = 'IssuesTab',
  }) {
    return _writeItem<CommunityIssue>(
      method: 'PATCH',
      resource: 'issues',
      id: issue.id,
      screen: screen,
      section: 'อัปเดตสถานะประเด็น',
      payload: {
        'title': issue.title,
        'status': nextStatus,
      },
      parser: CommunityIssue.fromJson,
    );
  }

  // ---- 5. Polls (GET + POST + PATCH vote + PATCH status) ----
  Future<ParsedListResult<CommunityPoll>> fetchPollsDetailed({
    String? issueId,
    String screen = 'PollsTab',
    String section = 'โพลตัดสินใจชุมชน',
  }) async {
    final res = await _getListDetailed(
      'polls',
      CommunityPoll.fromJson,
      screen: screen,
      section: section,
    );
    if (issueId == null || issueId.isEmpty) return res;
    return res.whereItems((p) => p.issueId == issueId);
  }

  Future<List<CommunityPoll>> fetchPolls({String? issueId}) async =>
      (await fetchPollsDetailed(issueId: issueId)).items;

  Future<CommunityPoll> createPoll({
    required CommunityIssue issue,
    required String title,
    required String description,
    required List<String> options,
    required String closesOn,
    String screen = 'PollsTab',
  }) {
    final cleanOpts = options.map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    if (cleanOpts.length < 2) {
      throw const ApiException(
        'โพลต้องมีอย่างน้อย 2 ตัวเลือกที่ไม่ว่าง',
        errorCode: 'VALIDATION_ERROR',
      );
    }
    return _writeItem<CommunityPoll>(
      method: 'POST',
      resource: 'polls',
      screen: screen,
      section: 'สร้างโพลตัดสินใจใหม่',
      payload: {
        'title': title.trim(),
        'description': description.trim().isEmpty
            ? 'โพลลงมติชุมชนจากประเด็น: ${issue.title}'
            : description.trim(),
        'status': 'active',
        'issue_id': issue.id,
        'related': {'issues_id': issue.id},
        'options': cleanOpts,
        'vote_counts': List<int>.filled(cleanOpts.length, 0),
        'closes_on': closesOn.trim().isEmpty ? '2026-12-31' : closesOn.trim(),
        'location': {
          'name': issue.location.name,
          'address': issue.location.address,
        },
      },
      parser: CommunityPoll.fromJson,
    );
  }

  Future<CommunityPoll> votePoll(
    CommunityPoll poll,
    int optionIndex, {
    String screen = 'PollsTab',
  }) {
    if (optionIndex < 0 || optionIndex >= poll.voteCounts.length) {
      throw const ApiException('ตัวเลือกโหวตไม่ถูกต้อง', errorCode: 'INVALID_OPTION');
    }
    final nextCounts = List<int>.from(poll.voteCounts);
    nextCounts[optionIndex] = nextCounts[optionIndex] + 1;
    return _writeItem<CommunityPoll>(
      method: 'PATCH',
      resource: 'polls',
      id: poll.id,
      screen: screen,
      section: 'ส่งผลโหวตโพล',
      payload: {
        'title': poll.title,
        'options': poll.options,
        'vote_counts': nextCounts,
      },
      parser: CommunityPoll.fromJson,
    );
  }

  Future<CommunityPoll> updatePollStatus(
    CommunityPoll poll,
    String nextStatus, {
    String screen = 'PollsTab',
  }) {
    return _writeItem<CommunityPoll>(
      method: 'PATCH',
      resource: 'polls',
      id: poll.id,
      screen: screen,
      section: 'เปลี่ยนสถานะเปิด/ปิดโพล',
      payload: {
        'title': poll.title,
        'status': nextStatus,
      },
      parser: CommunityPoll.fromJson,
    );
  }

  // ---- 6. Results ----
  Future<ParsedListResult<SurveyResult>> fetchResultsDetailed({
    String? surveyId,
    String screen = 'DashboardTab',
    String section = 'สรุปผลคะแนน (/results)',
  }) async {
    final res = await _getListDetailed(
      'results',
      SurveyResult.fromJson,
      screen: screen,
      section: section,
    );
    if (surveyId == null || surveyId.isEmpty) return res;
    return res.whereItems((r) => r.surveyId == surveyId);
  }

  Future<List<SurveyResult>> fetchResults({String? surveyId}) async =>
      (await fetchResultsDetailed(surveyId: surveyId)).items;
}
