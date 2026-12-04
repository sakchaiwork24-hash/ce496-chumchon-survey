import 'package:flutter/foundation.dart';

import '../models/common_models.dart';

enum ErrorCategory {
  api('API / Network'),
  parse('JSON / Schema'),
  partialItem('Partial Item Fault'),
  validation('Form Validation'),
  runtime('UI / Runtime');

  const ErrorCategory(this.label);
  final String label;
}

class DiagnosticErrorEntry {
  const DiagnosticErrorEntry({
    required this.id,
    required this.timestamp,
    required this.category,
    required this.screen,
    required this.section,
    required this.message,
    this.method,
    this.endpoint,
    this.statusCode,
    this.errorCode,
    this.itemIndex,
    this.recordId,
    this.fieldPath,
    this.expectedType,
    this.actualValue,
    this.scenario,
    this.requestId,
    this.stackPreview,
  });

  final int id;
  final DateTime timestamp;
  final ErrorCategory category;
  final String screen;
  final String section;
  final String message;
  final String? method;
  final String? endpoint;
  final int? statusCode;
  final String? errorCode;
  final int? itemIndex;
  final String? recordId;
  final String? fieldPath;
  final String? expectedType;
  final String? actualValue;
  final String? scenario;
  final String? requestId;
  final String? stackPreview;

  String get formattedTime {
    final h = timestamp.hour.toString().padLeft(2, '0');
    final m = timestamp.minute.toString().padLeft(2, '0');
    final s = timestamp.second.toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  String get pinpointLine {
    final parts = <String>[
      if (screen.isNotEmpty) screen,
      if (section.isNotEmpty) section,
      if (method != null && endpoint != null)
        '$method $endpoint'
      else if (endpoint != null && endpoint!.isNotEmpty)
        endpoint!,
      if (statusCode != null) 'HTTP $statusCode',
      if (itemIndex != null) 'รายการ #$itemIndex',
      if (recordId != null && recordId!.isNotEmpty && recordId != 'unknown')
        'id=$recordId',
      if (fieldPath != null && fieldPath!.isNotEmpty) 'field="$fieldPath"',
      if (expectedType != null && actualValue != null)
        'expected $expectedType, got $actualValue',
    ];
    return parts.join(' • ');
  }

  String toClipboardBlock() {
    final lines = <String>[
      '[$formattedTime] [${category.label}] $pinpointLine',
      '  Message: $message',
      if (errorCode != null && errorCode!.isNotEmpty) '  Code: $errorCode',
      if (scenario != null && scenario!.isNotEmpty) '  X-Scenario: $scenario',
      if (requestId != null && requestId!.isNotEmpty) '  X-Request-ID: $requestId',
      if (stackPreview != null && stackPreview!.isNotEmpty) '  Trace: $stackPreview',
    ];
    return lines.join('\n');
  }
}

/// Layer-3 In-App Black-Box Error Diagnostics Service.
/// Captures API errors, section failures, item/field schema faults, and Flutter
/// runtime errors with exact coordinates so developers and evaluators can see
/// *exactly which section/endpoint/record/field failed* without guessing.
class ErrorLogService {
  ErrorLogService({this.maxEntries = 60});

  static final ErrorLogService instance = ErrorLogService();

  final int maxEntries;
  final List<DiagnosticErrorEntry> _entries = [];
  final ValueNotifier<int> version = ValueNotifier<int>(0);
  int _nextId = 1;

  List<DiagnosticErrorEntry> get entries => List.unmodifiable(_entries);
  int get count => _entries.length;

  void _push(DiagnosticErrorEntry entry) {
    _entries.insert(0, entry);
    if (_entries.length > maxEntries) {
      _entries.removeRange(maxEntries, _entries.length);
    }
    version.value++;
    debugPrint('[CE496-DIAG] ${entry.toClipboardBlock()}');
  }

  void recordException(
    Object error, {
    required String screen,
    required String section,
    String? method,
    String? endpoint,
    StackTrace? stackTrace,
  }) {
    final stackLine = stackTrace?.toString().split('\n').take(3).join(' | ');

    if (error is DataFormatException) {
      _push(
        DiagnosticErrorEntry(
          id: _nextId++,
          timestamp: DateTime.now(),
          category: ErrorCategory.parse,
          screen: error.screen ?? screen,
          section: error.section ?? section,
          message: error.message,
          method: method ?? 'GET',
          endpoint: error.endpoint ?? endpoint,
          itemIndex: error.itemIndex,
          recordId: error.recordId,
          fieldPath: error.fieldPath,
          expectedType: error.expectedType,
          actualValue: error.actualValue,
          scenario: error.scenario,
          requestId: error.requestId,
          stackPreview: stackLine,
        ),
      );
      return;
    }

    if (error is ApiException) {
      _push(
        DiagnosticErrorEntry(
          id: _nextId++,
          timestamp: DateTime.now(),
          category: ErrorCategory.api,
          screen: error.screen ?? screen,
          section: error.section ?? section,
          message: error.message,
          method: error.method ?? method,
          endpoint: error.endpoint ?? endpoint,
          statusCode: error.statusCode,
          errorCode: error.errorCode,
          scenario: error.scenario,
          requestId: error.requestId,
          stackPreview: stackLine,
        ),
      );
      return;
    }

    _push(
      DiagnosticErrorEntry(
        id: _nextId++,
        timestamp: DateTime.now(),
        category: ErrorCategory.runtime,
        screen: screen,
        section: section,
        message: error.toString(),
        method: method,
        endpoint: endpoint,
        stackPreview: stackLine,
      ),
    );
  }

  void recordPartialIssues(
    List<ItemParseIssue> issues, {
    required String screen,
    required String section,
  }) {
    for (final issue in issues) {
      _push(
        DiagnosticErrorEntry(
          id: _nextId++,
          timestamp: DateTime.now(),
          category: ErrorCategory.partialItem,
          screen: screen,
          section: section,
          message: issue.message,
          method: 'GET',
          endpoint: issue.endpoint,
          itemIndex: issue.itemIndex,
          recordId: issue.recordId,
          fieldPath: issue.fieldPath,
          expectedType: issue.expectedType,
          actualValue: issue.actualValue,
          scenario: issue.scenario,
          requestId: issue.requestId,
        ),
      );
    }
  }

  void recordFlutterError(FlutterErrorDetails details) {
    final stackLine = details.stack?.toString().split('\n').take(3).join(' | ');
    _push(
      DiagnosticErrorEntry(
        id: _nextId++,
        timestamp: DateTime.now(),
        category: ErrorCategory.runtime,
        screen: details.library ?? 'FlutterFramework',
        section: details.context?.toDescription() ?? 'WidgetBuild/Runtime',
        message: details.exceptionAsString(),
        stackPreview: stackLine,
      ),
    );
  }

  void clear() {
    _entries.clear();
    version.value++;
  }

  String exportFormattedReport() {
    if (_entries.isEmpty) {
      return 'ไม่พบข้อผิดพลาดในเซสชันนี้ (0 errors logged)';
    }
    return _entries.map((e) => e.toClipboardBlock()).join('\n\n');
  }
}
