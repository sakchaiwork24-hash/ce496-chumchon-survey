import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../services/error_log_service.dart';
import 'state_views.dart';

/// Layer-3 In-App Black-Box Error Diagnostics Viewer.
/// Shows the exact Screen, Section, Endpoint, HTTP Status, Record #id,
/// Field Path, Expected vs Actual Type, X-Scenario, and X-Request-ID of every
/// error captured during the session.
class ErrorDiagnosticsSheet extends StatefulWidget {
  const ErrorDiagnosticsSheet({
    super.key,
    required this.errorLog,
  });

  final ErrorLogService errorLog;

  @override
  State<ErrorDiagnosticsSheet> createState() => _ErrorDiagnosticsSheetState();
}

class _ErrorDiagnosticsSheetState extends State<ErrorDiagnosticsSheet> {
  ErrorCategory? _filter;

  Color _catColor(ErrorCategory cat) {
    switch (cat) {
      case ErrorCategory.api:
        return Colors.red;
      case ErrorCategory.parse:
        return Colors.purple;
      case ErrorCategory.partialItem:
        return Colors.deepOrange;
      case ErrorCategory.validation:
        return Colors.amber.shade800;
      case ErrorCategory.runtime:
        return Colors.indigo;
    }
  }

  Future<void> _copyReport() async {
    final text = widget.errorLog.exportFormattedReport();
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('คัดลอกรายงานจุดผิดพลาดทั้งหมดลงคลิปบอร์ดแล้ว')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SafeArea(
      child: ValueListenableBuilder<int>(
        valueListenable: widget.errorLog.version,
        builder: (context, _, _) {
          final all = widget.errorLog.entries;
          final filtered = _filter == null
              ? all
              : all.where((e) => e.category == _filter).toList();

          return SizedBox(
            height: MediaQuery.of(context).size.height * 0.78,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
                  child: Row(
                    children: [
                      const Icon(Icons.bug_report_outlined),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Error Diagnostics Log (${all.length})',
                              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                            ),
                            Text(
                              'ระบุพิกัดจุดผิดพลาดระดับ Screen → Section → Endpoint → Field',
                              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'คัดลอกรายงานทั้งหมด',
                        onPressed: all.isEmpty ? null : _copyReport,
                        icon: const Icon(Icons.copy_all_outlined),
                      ),
                      IconButton(
                        tooltip: 'ล้าง Log',
                        onPressed: all.isEmpty ? null : widget.errorLog.clear,
                        icon: const Icon(Icons.delete_outline),
                      ),
                    ],
                  ),
                ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  child: Row(
                    children: [
                      ChoiceChip(
                        label: Text('ทั้งหมด (${all.length})'),
                        selected: _filter == null,
                        onSelected: (_) => setState(() => _filter = null),
                      ),
                      const SizedBox(width: 8),
                      for (final cat in ErrorCategory.values) ...[
                        ChoiceChip(
                          label: Text(cat.label),
                          selected: _filter == cat,
                          onSelected: (_) => setState(() => _filter = cat),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),
                const Divider(height: 12),
                Expanded(
                  child: filtered.isEmpty
                      ? const EmptyStateView(
                          icon: Icons.verified_outlined,
                          title: 'ไม่พบข้อผิดพลาดในหมวดนี้',
                          message:
                              'หากเกิดข้อผิดพลาดระดับ API, ฟิลด์ JSON เสีย หรือ UI Runtime ระบบจะบันทึกพิกัดไว้ที่นี่อัตโนมัติ',
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final item = filtered[index];
                            return Card(
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        StatusPill(
                                          label: item.category.label,
                                          color: _catColor(item.category),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          item.formattedTime,
                                          style: Theme.of(context).textTheme.labelSmall,
                                        ),
                                        const Spacer(),
                                        Text(
                                          '#${item.id}',
                                          style: Theme.of(context).textTheme.labelSmall,
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: scheme.surfaceContainerHighest,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: SelectableText(
                                        item.pinpointLine,
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelSmall
                                            ?.copyWith(
                                              fontFamily: 'monospace',
                                              fontWeight: FontWeight.bold,
                                            ),
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      item.message,
                                      style: Theme.of(context).textTheme.bodySmall,
                                    ),
                                    if (item.scenario != null || item.requestId != null) ...[
                                      const SizedBox(height: 4),
                                      SelectableText(
                                        [
                                          if (item.scenario != null)
                                            'X-Scenario: ${item.scenario}',
                                          if (item.requestId != null)
                                            'X-Request-ID: ${item.requestId}',
                                        ].join(' • '),
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelSmall
                                            ?.copyWith(
                                              color: scheme.onSurfaceVariant,
                                              fontFamily: 'monospace',
                                            ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
