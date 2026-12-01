// Shared API exception types, strict JSON validators, and common sub-models
// for `buapi.gamification.in.th/api/v1/community-surveys/*`.

class ApiException implements Exception {
  const ApiException(
    this.message, {
    this.statusCode,
    this.errorCode,
    this.scenario,
    this.requestId,
  });

  final String message;
  final int? statusCode;
  final String? errorCode;
  final String? scenario;
  final String? requestId;

  String get referenceSummary {
    final parts = <String>[];
    if (statusCode != null) parts.add('HTTP $statusCode');
    if (errorCode != null && errorCode!.isNotEmpty) parts.add(errorCode!);
    if (scenario != null && scenario!.isNotEmpty) parts.add('X-Scenario: $scenario');
    if (requestId != null && requestId!.isNotEmpty) parts.add('X-Request-ID: $requestId');
    return parts.join(' • ');
  }

  @override
  String toString() =>
      referenceSummary.isEmpty ? message : '$message ($referenceSummary)';
}

/// Thrown when the server returns corrupted JSON, wrong field types, or missing
/// required fields. Must NEVER be disguised as an "Empty" state.
class DataFormatException implements Exception {
  const DataFormatException(
    this.message, {
    this.scenario,
    this.requestId,
  });

  final String message;
  final String? scenario;
  final String? requestId;

  String get referenceSummary {
    final parts = <String>[];
    if (scenario != null && scenario!.isNotEmpty) parts.add('X-Scenario: $scenario');
    if (requestId != null && requestId!.isNotEmpty) parts.add('X-Request-ID: $requestId');
    return parts.join(' • ');
  }

  @override
  String toString() =>
      referenceSummary.isEmpty ? message : '$message ($referenceSummary)';
}

/// Strict parsing utilities that detect `missing_field` and `wrong_type` faults.
class JsonGuard {
  static Map<String, dynamic> asObject(dynamic value, String context) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) {
      return value.map((k, v) => MapEntry(k.toString(), v));
    }
    throw DataFormatException('ข้อมูล $context ไม่ใช่ JSON Object ที่ถูกต้อง');
  }

  static String requireId(Map<String, dynamic> json, String context) {
    final raw = json['id'];
    if (raw is String && raw.trim().isNotEmpty) return raw.trim();
    if (raw is int) return raw.toString();
    throw DataFormatException('ข้อมูล $context ขาดฟิลด์ id หรือชนิดข้อมูลไม่ถูกต้อง');
  }

  static String requireString(
    Map<String, dynamic> json,
    String key,
    String context, {
    bool allowEmpty = false,
  }) {
    if (!json.containsKey(key) || json[key] == null) {
      throw DataFormatException('ข้อมูล $context ขาดฟิลด์ "$key"');
    }
    final raw = json[key];
    if (raw is! String) {
      throw DataFormatException(
        'ฟิลด์ "$key" ใน $context มีชนิดข้อมูลผิด (คาดหวังข้อความ)',
      );
    }
    if (!allowEmpty && raw.trim().isEmpty) {
      throw DataFormatException('ฟิลด์ "$key" ใน $context เป็นข้อความว่าง');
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
    );
  }

  static List<String> requireStringList(
    Map<String, dynamic> json,
    String key,
    String context,
  ) {
    final raw = json[key];
    if (raw is! List) {
      throw DataFormatException('ฟิลด์ "$key" ใน $context ไม่ใช่รายการข้อความ');
    }
    final out = <String>[];
    for (final item in raw) {
      if (item is! String) {
        throw DataFormatException('สมาชิกใน "$key" ของ $context ไม่ใช่ข้อความ');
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
      throw DataFormatException('ฟิลด์ "$key" ใน $context ไม่ใช่รายการตัวเลข');
    }
    final out = <int>[];
    for (final item in raw) {
      if (item is int) {
        out.add(item);
      } else if (item is num && item == item.roundToDouble()) {
        out.add(item.toInt());
      } else {
        throw DataFormatException('สมาชิกใน "$key" ของ $context ไม่ใช่จำนวนเต็ม');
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
