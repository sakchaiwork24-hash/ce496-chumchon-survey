// Shared API exception types, strict JSON validators with pinpoint fault
// coordinates, partial-list recovery models, and common sub-models for
// `buapi.gamification.in.th/api/v1/community-surveys/*`.

class ApiException implements Exception {
  const ApiException(
    this.message, {
    this.statusCode,
    this.errorCode,
    this.scenario,
    this.requestId,
    this.method,
    this.endpoint,
    this.screen,
    this.section,
    this.step,
  });

  final String message;
  final int? statusCode;
  final String? errorCode;
  final String? scenario;
  final String? requestId;
  final String? method;
  final String? endpoint;
  final String? screen;
  final String? section;
  final String? step;

  ApiException withContext({
    String? screen,
    String? section,
    String? step,
  }) {
    return ApiException(
      message,
      statusCode: statusCode,
      errorCode: errorCode,
      scenario: scenario,
      requestId: requestId,
      method: method,
      endpoint: endpoint,
      screen: screen ?? this.screen,
      section: section ?? this.section,
      step: step ?? this.step,
    );
  }

  String get locationSummary {
    final parts = <String>[];
    if (screen != null && screen!.isNotEmpty) parts.add(screen!);
    if (section != null && section!.isNotEmpty) parts.add(section!);
    if (step != null && step!.isNotEmpty) parts.add(step!);
    if (method != null && endpoint != null) {
      parts.add('$method $endpoint');
    } else if (endpoint != null && endpoint!.isNotEmpty) {
      parts.add(endpoint!);
    }
    return parts.join(' → ');
  }

  String get referenceSummary {
    final parts = <String>[];
    if (statusCode != null) parts.add('HTTP $statusCode');
    if (errorCode != null && errorCode!.isNotEmpty) parts.add(errorCode!);
    if (endpoint != null && endpoint!.isNotEmpty) {
      parts.add(method != null ? '$method $endpoint' : endpoint!);
    }
    if (scenario != null && scenario!.isNotEmpty) parts.add('X-Scenario: $scenario');
    if (requestId != null && requestId!.isNotEmpty) parts.add('X-Request-ID: $requestId');
    return parts.join(' • ');
  }

  @override
  String toString() =>
      referenceSummary.isEmpty ? message : '$message ($referenceSummary)';
}

/// Thrown when the server returns corrupted JSON, wrong field types, or missing
/// required fields. Carries pinpoint record/field coordinates and must NEVER be
/// disguised as an "Empty" state.
class DataFormatException implements Exception {
  const DataFormatException(
    this.message, {
    this.scenario,
    this.requestId,
    this.endpoint,
    this.screen,
    this.section,
    this.itemIndex,
    this.recordId,
    this.fieldPath,
    this.expectedType,
    this.actualValue,
  });

  final String message;
  final String? scenario;
  final String? requestId;
  final String? endpoint;
  final String? screen;
  final String? section;
  final int? itemIndex;
  final String? recordId;
  final String? fieldPath;
  final String? expectedType;
  final String? actualValue;

  DataFormatException withContext({
    String? endpoint,
    String? screen,
    String? section,
    int? itemIndex,
    String? recordId,
    String? scenario,
    String? requestId,
  }) {
    return DataFormatException(
      message,
      scenario: scenario ?? this.scenario,
      requestId: requestId ?? this.requestId,
      endpoint: endpoint ?? this.endpoint,
      screen: screen ?? this.screen,
      section: section ?? this.section,
      itemIndex: itemIndex ?? this.itemIndex,
      recordId: recordId ?? this.recordId,
      fieldPath: fieldPath,
      expectedType: expectedType,
      actualValue: actualValue,
    );
  }

  String get pinpointSummary {
    final parts = <String>[];
    if (endpoint != null && endpoint!.isNotEmpty) parts.add('Endpoint: $endpoint');
    if (itemIndex != null) parts.add('รายการที่ #$itemIndex');
    if (recordId != null && recordId!.isNotEmpty) parts.add('id: $recordId');
    if (fieldPath != null && fieldPath!.isNotEmpty) parts.add('ฟิลด์: "$fieldPath"');
    if (expectedType != null && actualValue != null) {
      parts.add('คาดหวัง $expectedType แต่ได้ $actualValue');
    }
    return parts.join(' • ');
  }

  String get referenceSummary {
    final parts = <String>[];
    if (pinpointSummary.isNotEmpty) parts.add(pinpointSummary);
    if (scenario != null && scenario!.isNotEmpty) parts.add('X-Scenario: $scenario');
    if (requestId != null && requestId!.isNotEmpty) parts.add('X-Request-ID: $requestId');
    return parts.join(' • ');
  }

  @override
  String toString() =>
      referenceSummary.isEmpty ? message : '$message ($referenceSummary)';
}

/// Pinpoint record of a single corrupted item skipped during partial list recovery.
class ItemParseIssue {
  const ItemParseIssue({
    required this.resource,
    required this.endpoint,
    required this.itemIndex,
    required this.recordId,
    required this.message,
    this.fieldPath,
    this.expectedType,
    this.actualValue,
    this.scenario,
    this.requestId,
  });

  final String resource;
  final String endpoint;
  final int itemIndex; // 1-based position in JSON array
  final String recordId;
  final String message;
  final String? fieldPath;
  final String? expectedType;
  final String? actualValue;
  final String? scenario;
  final String? requestId;

  String get conciseLabel {
    final buf = StringBuffer('รายการ #$itemIndex');
    if (recordId.isNotEmpty && recordId != 'unknown') {
      buf.write(' (id: $recordId)');
    }
    if (fieldPath != null && fieldPath!.isNotEmpty) {
      buf.write(' • ฟิลด์ "$fieldPath"');
    }
    if (expectedType != null && actualValue != null) {
      buf.write(' [คาดหวัง $expectedType แต่ได้ $actualValue]');
    } else {
      buf.write(' — $message');
    }
    return buf.toString();
  }
}

/// Result of parsing an API list endpoint with Layer-2 item-level fault isolation.
class ParsedListResult<T> {
  const ParsedListResult({
    required this.items,
    this.issues = const [],
    this.totalRawCount = 0,
    this.endpoint = '',
    this.scenario,
    this.requestId,
  });

  final List<T> items;
  final List<ItemParseIssue> issues;
  final int totalRawCount;
  final String endpoint;
  final String? scenario;
  final String? requestId;

  bool get hasPartialErrors => issues.isNotEmpty;

  ParsedListResult<T> whereItems(bool Function(T) test) {
    return ParsedListResult<T>(
      items: items.where(test).toList(),
      issues: issues,
      totalRawCount: totalRawCount,
      endpoint: endpoint,
      scenario: scenario,
      requestId: requestId,
    );
  }
}

/// Layer-1 independent loading state per UI section so one failing endpoint
/// never crashes unrelated sections on the same screen.
class SectionState<T> {
  const SectionState({
    required this.sectionName,
    required this.endpoint,
    this.loading = true,
    this.data,
    this.error,
    this.itemIssues = const [],
  });

  final String sectionName;
  final String endpoint;
  final bool loading;
  final T? data;
  final Object? error;
  final List<ItemParseIssue> itemIssues;

  bool get hasError => error != null;
  bool get hasPartialIssues => itemIssues.isNotEmpty;

  SectionState<T> asLoading() => SectionState<T>(
        sectionName: sectionName,
        endpoint: endpoint,
        loading: true,
        data: data,
        error: null,
        itemIssues: const [],
      );

  SectionState<T> asLoaded(T value, {List<ItemParseIssue> issues = const []}) =>
      SectionState<T>(
        sectionName: sectionName,
        endpoint: endpoint,
        loading: false,
        data: value,
        error: null,
        itemIssues: issues,
      );

  SectionState<T> asFailed(Object err) => SectionState<T>(
        sectionName: sectionName,
        endpoint: endpoint,
        loading: false,
        data: data,
        error: err,
        itemIssues: const [],
      );
}

/// Strict parsing utilities that detect `missing_field` and `wrong_type` faults
/// with exact field path, expected type, and actual value diagnostics.
class JsonGuard {
  static String _describeValue(dynamic raw) {
    if (raw == null) return 'null';
    final s = raw.toString();
    final preview = s.length > 36 ? '${s.substring(0, 36)}…' : s;
    return '${raw.runtimeType}($preview)';
  }

  static Map<String, dynamic> asObject(dynamic value, String context) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) {
      return value.map((k, v) => MapEntry(k.toString(), v));
    }
    throw DataFormatException(
      'ข้อมูล $context ไม่ใช่ JSON Object ที่ถูกต้อง',
      fieldPath: context,
      expectedType: 'Object',
      actualValue: _describeValue(value),
    );
  }

  static String requireId(Map<String, dynamic> json, String context) {
    final raw = json['id'];
    if (raw is String && raw.trim().isNotEmpty) return raw.trim();
    if (raw is int) return raw.toString();
    throw DataFormatException(
      'ข้อมูล $context ขาดฟิลด์ id หรือชนิดข้อมูลไม่ถูกต้อง',
      fieldPath: 'id',
      expectedType: 'String|int',
      actualValue: _describeValue(raw),
    );
  }

  static String requireString(
    Map<String, dynamic> json,
    String key,
    String context, {
    bool allowEmpty = false,
  }) {
    if (!json.containsKey(key) || json[key] == null) {
      throw DataFormatException(
        'ข้อมูล $context ขาดฟิลด์ "$key"',
        fieldPath: key,
        expectedType: 'String (จำเป็น)',
        actualValue: 'missing/null',
      );
    }
    final raw = json[key];
    if (raw is! String) {
      throw DataFormatException(
        'ฟิลด์ "$key" ใน $context มีชนิดข้อมูลผิด (คาดหวังข้อความ)',
        fieldPath: key,
        expectedType: 'String',
        actualValue: _describeValue(raw),
      );
    }
    if (!allowEmpty && raw.trim().isEmpty) {
      throw DataFormatException(
        'ฟิลด์ "$key" ใน $context เป็นข้อความว่าง',
        fieldPath: key,
        expectedType: 'non-empty String',
        actualValue: '""',
      );
    }
    return raw;
  }

  static String optionalString(
    Map<String, dynamic> json,
    String key,
    String context, {
    String fallback = '',
  }) {
    final raw = json[key];
    if (raw == null) return fallback;
    if (raw is! String) {
      throw DataFormatException(
        'ฟิลด์ "$key" ใน $context มีชนิดข้อมูลผิด (คาดหวังข้อความ)',
        fieldPath: key,
        expectedType: 'String',
        actualValue: _describeValue(raw),
      );
    }
    return raw;
  }

  static String? nullableString(
    Map<String, dynamic> json,
    String key,
    String context,
  ) {
    final raw = json[key];
    if (raw == null) return null;
    if (raw is! String) {
      throw DataFormatException(
        'ฟิลด์ "$key" ใน $context มีชนิดข้อมูลผิด (คาดหวังข้อความหรือ null)',
        fieldPath: key,
        expectedType: 'String|null',
        actualValue: _describeValue(raw),
      );
    }
    final trimmed = raw.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  static int optionalInt(
    Map<String, dynamic> json,
    String key,
    String context, {
    int fallback = 0,
  }) {
    final raw = json[key];
    if (raw == null) return fallback;
    if (raw is int) return raw;
    if (raw is num && raw == raw.roundToDouble()) return raw.toInt();
    throw DataFormatException(
      'ฟิลด์ "$key" ใน $context มีชนิดข้อมูลผิด (คาดหวังจำนวนเต็ม)',
      fieldPath: key,
      expectedType: 'int',
      actualValue: _describeValue(raw),
    );
  }

  static double optionalDouble(
    Map<String, dynamic> json,
    String key,
    String context, {
    double fallback = 0.0,
  }) {
    final raw = json[key];
    if (raw == null) return fallback;
    if (raw is num) return raw.toDouble();
    throw DataFormatException(
      'ฟิลด์ "$key" ใน $context มีชนิดข้อมูลผิด (คาดหวังตัวเลข)',
      fieldPath: key,
      expectedType: 'double/num',
      actualValue: _describeValue(raw),
    );
  }

  static bool optionalBool(
    Map<String, dynamic> json,
    String key,
    String context, {
    bool fallback = false,
  }) {
    final raw = json[key];
    if (raw == null) return fallback;
    if (raw is bool) return raw;
    throw DataFormatException(
      'ฟิลด์ "$key" ใน $context มีชนิดข้อมูลผิด (คาดหวัง true/false)',
      fieldPath: key,
      expectedType: 'bool',
      actualValue: _describeValue(raw),
    );
  }

  static List<String> requireStringList(
    Map<String, dynamic> json,
    String key,
    String context,
  ) {
    final raw = json[key];
    if (raw is! List) {
      throw DataFormatException(
        'ฟิลด์ "$key" ใน $context ไม่ใช่รายการข้อความ',
        fieldPath: key,
        expectedType: 'List<String>',
        actualValue: _describeValue(raw),
      );
    }
    final out = <String>[];
    for (var i = 0; i < raw.length; i++) {
      final item = raw[i];
      if (item is! String) {
        throw DataFormatException(
          'สมาชิกใน "$key[$i]" ของ $context ไม่ใช่ข้อความ',
          fieldPath: '$key[$i]',
          expectedType: 'String',
          actualValue: _describeValue(item),
        );
      }
      out.add(item);
    }
    return out;
  }

  static List<int> requireIntList(
    Map<String, dynamic> json,
    String key,
    String context,
  ) {
    final raw = json[key];
    if (raw is! List) {
      throw DataFormatException(
        'ฟิลด์ "$key" ใน $context ไม่ใช่รายการตัวเลข',
        fieldPath: key,
        expectedType: 'List<int>',
        actualValue: _describeValue(raw),
      );
    }
    final out = <int>[];
    for (var i = 0; i < raw.length; i++) {
      final item = raw[i];
      if (item is int) {
        out.add(item);
      } else if (item is num && item == item.roundToDouble()) {
        out.add(item.toInt());
      } else {
        throw DataFormatException(
          'สมาชิกใน "$key[$i]" ของ $context ไม่ใช่จำนวนเต็ม',
          fieldPath: '$key[$i]',
          expectedType: 'int',
          actualValue: _describeValue(item),
        );
      }
    }
    return out;
  }

  static String extractRelatedId(
    Map<String, dynamic> json,
    String directKey,
    String relatedKey,
    String context,
  ) {
    final direct = json[directKey];
    if (direct is String && direct.trim().isNotEmpty) return direct.trim();
    if (direct is int) return direct.toString();
    final related = json['related'];
    if (related is Map) {
      final relVal = related[relatedKey];
      if (relVal is String && relVal.trim().isNotEmpty) return relVal.trim();
      if (relVal is int) return relVal.toString();
    }
    return '';
  }
}

class LocationInfo {
  const LocationInfo({
    required this.name,
    required this.address,
    this.latitude,
    this.longitude,
  });

  final String name;
  final String address;
  final double? latitude;
  final double? longitude;

  factory LocationInfo.fromJson(dynamic raw) {
    if (raw == null) {
      return const LocationInfo(name: 'ไม่ระบุชุมชน', address: '');
    }
    final map = JsonGuard.asObject(raw, 'location');
    return LocationInfo(
      name: JsonGuard.optionalString(map, 'name', 'location', fallback: 'ไม่ระบุชุมชน'),
      address: JsonGuard.optionalString(map, 'address', 'location'),
      latitude: map['latitude'] is num ? (map['latitude'] as num).toDouble() : null,
      longitude: map['longitude'] is num ? (map['longitude'] as num).toDouble() : null,
    );
  }
}

class ContactInfo {
  const ContactInfo({required this.name, required this.email});

  final String name;
  final String email;

  factory ContactInfo.fromJson(dynamic raw) {
    if (raw == null) {
      return const ContactInfo(name: '', email: '');
    }
    final map = JsonGuard.asObject(raw, 'contact');
    return ContactInfo(
      name: JsonGuard.optionalString(map, 'name', 'contact'),
      email: JsonGuard.optionalString(map, 'email', 'contact'),
    );
  }
}

/// Captures optional media fields & attribution/license metadata per BU API spec.
class MediaAttribution {
  const MediaAttribution({
    this.imageUrl,
    this.imageAlt,
    this.imageCredit,
    this.imageSourceUrl,
    this.imageLicense,
    this.imageLicenseUrl,
    this.imageUsage,
  });

  final String? imageUrl;
  final String? imageAlt;
  final String? imageCredit;
  final String? imageSourceUrl;
  final String? imageLicense;
  final String? imageLicenseUrl;
  final String? imageUsage;

  bool get hasImage => imageUrl != null && imageUrl!.isNotEmpty;

  String? resolveImageUrl(String apiBaseUrl) {
    if (!hasImage) return null;
    final raw = imageUrl!;
    if (raw.startsWith('http://') || raw.startsWith('https://')) {
      return raw;
    }
    return Uri.parse(apiBaseUrl).resolve(raw).toString();
  }

  factory MediaAttribution.fromJson(Map<String, dynamic> json) {
    return MediaAttribution(
      imageUrl: JsonGuard.nullableString(json, 'image_url', 'media'),
      imageAlt: JsonGuard.nullableString(json, 'image_alt', 'media'),
      imageCredit: JsonGuard.nullableString(json, 'image_credit', 'media'),
      imageSourceUrl: JsonGuard.nullableString(json, 'image_source_url', 'media'),
      imageLicense: JsonGuard.nullableString(json, 'image_license', 'media'),
      imageLicenseUrl: JsonGuard.nullableString(json, 'image_license_url', 'media'),
      imageUsage: JsonGuard.nullableString(json, 'image_usage', 'media'),
    );
  }
}
