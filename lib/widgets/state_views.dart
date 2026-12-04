import 'package:material_ui/material_ui.dart';

import '../models/common_models.dart';

/// Empty state with a clear next action (criteria.pdf p. 4).
class EmptyStateView extends StatelessWidget {
  const EmptyStateView({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: scheme.surfaceContainerHighest,
              child: Icon(icon, size: 28, color: scheme.primary),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              message,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
              textAlign: TextAlign.center,
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 14),
              FilledButton.tonalIcon(
                onPressed: onAction,
                icon: const Icon(Icons.arrow_forward),
                label: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Distinct full-view error UI that clearly separates Malformed Data
/// (`DataFormatException`) from Network/HTTP errors (`ApiException`) and
/// displays pinpoint fault coordinates (Screen / Section / Endpoint / Field).
class ErrorRetryView extends StatelessWidget {
  const ErrorRetryView({
    super.key,
    required this.error,
    required this.onRetry,
    this.onOpenDiagnostics,
  });

  final Object error;
  final VoidCallback onRetry;
  final VoidCallback? onOpenDiagnostics;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isMalformed = error is DataFormatException;

    String title;
    String message;
    String pinpoint = '';
    String ref = '';
    if (error is DataFormatException) {
      final df = error as DataFormatException;
      title = 'ข้อมูลจาก API ผิดรูปแบบ';
      message =
          '${df.message}\n(ระบบแยกกรณีข้อมูลเสียออกจากกรณีไม่มีข้อมูลเพื่อไม่ให้สับสน)';
      pinpoint = df.pinpointSummary;
      ref = df.referenceSummary;
    } else if (error is ApiException) {
      final ae = error as ApiException;
      title = ae.statusCode == 403
          ? 'ตรวจสอบสิทธิ์ Team ID ไม่ผ่าน'
          : 'ไม่สามารถเชื่อมต่อ API ได้';
      message = ae.message;
      pinpoint = ae.locationSummary;
      ref = ae.referenceSummary;
    } else {
      title = 'เกิดข้อผิดพลาดที่ไม่คาดคิด';
      message = error.toString();
    }

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Card(
          color: isMalformed ? scheme.tertiaryContainer : scheme.errorContainer,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  isMalformed ? Icons.data_object_outlined : Icons.cloud_off_outlined,
                  size: 36,
                  color: isMalformed
                      ? scheme.onTertiaryContainer
                      : scheme.onErrorContainer,
                ),
                const SizedBox(height: 10),
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: isMalformed
                            ? scheme.onTertiaryContainer
                            : scheme.onErrorContainer,
                      ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  message,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: isMalformed
                            ? scheme.onTertiaryContainer
                            : scheme.onErrorContainer,
                      ),
                  textAlign: TextAlign.center,
                ),
                if (pinpoint.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: scheme.surface.withAlpha(220),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'พิกัดจุดที่ผิดพลาด:',
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                        ),
                        const SizedBox(height: 2),
                        SelectableText(
                          pinpoint,
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                fontFamily: 'monospace',
                              ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (ref.isNotEmpty && ref != pinpoint) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: scheme.surface.withAlpha(190),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: SelectableText(
                      ref,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            fontFamily: 'monospace',
                          ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    FilledButton.icon(
                      onPressed: onRetry,
                      icon: const Icon(Icons.refresh),
                      label: const Text('ลองใหม่อีกครั้ง'),
                    ),
                    if (onOpenDiagnostics != null)
                      OutlinedButton.icon(
                        onPressed: onOpenDiagnostics,
                        icon: const Icon(Icons.bug_report_outlined, size: 18),
                        label: const Text('ดู Diagnostic Log'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Layer-1 Inline Section Error Banner: isolates a failing API section on a
/// multi-resource page so healthy sections keep working normally!
class SectionErrorBanner extends StatelessWidget {
  const SectionErrorBanner({
    super.key,
    required this.sectionName,
    required this.endpoint,
    required this.error,
    required this.onRetry,
    this.onInspectLog,
  });

  final String sectionName;
  final String endpoint;
  final Object error;
  final VoidCallback onRetry;
  final VoidCallback? onInspectLog;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isMalformed = error is DataFormatException;
    final bg = isMalformed ? scheme.tertiaryContainer : scheme.errorContainer;
    final fg = isMalformed ? scheme.onTertiaryContainer : scheme.onErrorContainer;

    String detail = error.toString();
    String meta = endpoint;
    if (error is DataFormatException) {
      final df = error as DataFormatException;
      detail = df.message;
      if (df.pinpointSummary.isNotEmpty) meta = df.pinpointSummary;
    } else if (error is ApiException) {
      final ae = error as ApiException;
      detail = ae.message;
      meta = ae.referenceSummary.isNotEmpty ? ae.referenceSummary : endpoint;
    }

    return Card(
      color: bg,
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  isMalformed ? Icons.data_object : Icons.warning_amber_rounded,
                  size: 18,
                  color: fg,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'ส่วนนี้โหลดไม่สำเร็จ: $sectionName',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: fg,
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '$detail (ส่วนอื่นในหน้านี้ยังใช้งานได้ตามปกติ)',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: fg),
            ),
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              decoration: BoxDecoration(
                color: scheme.surface.withAlpha(210),
                borderRadius: BorderRadius.circular(6),
              ),
              child: SelectableText(
                'พิกัด: $meta',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      fontFamily: 'monospace',
                      fontSize: 11,
                    ),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                FilledButton.tonalIcon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh, size: 16),
                  label: const Text('ลองโหลดเฉพาะส่วนนี้'),
                ),
                if (onInspectLog != null)
                  TextButton.icon(
                    onPressed: onInspectLog,
                    icon: const Icon(Icons.bug_report_outlined, size: 16),
                    label: const Text('ดู Log'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Layer-2 Expandable Partial List Corruption Banner: informs the user when
/// some records had schema/type errors while the rest of the list loaded fine.
class PartialParseWarningBanner extends StatefulWidget {
  const PartialParseWarningBanner({
    super.key,
    required this.sectionName,
    required this.validCount,
    required this.issues,
    this.onInspectLog,
  });

  final String sectionName;
  final int validCount;
  final List<ItemParseIssue> issues;
  final VoidCallback? onInspectLog;

  @override
  State<PartialParseWarningBanner> createState() =>
      _PartialParseWarningBannerState();
}

class _PartialParseWarningBannerState extends State<PartialParseWarningBanner> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    if (widget.issues.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final total = widget.validCount + widget.issues.length;

    return Card(
      color: Colors.amber.withAlpha(42),
      margin: const EdgeInsets.fromLTRB(16, 6, 16, 4),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.find_in_page_outlined, size: 18, color: Colors.deepOrange),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'พบข้อมูลผิดรูปแบบ ${widget.issues.length} จาก $total รายการใน "${widget.sectionName}" '
                    '(แสดง ${widget.validCount} รายการปกติให้ใช้งานต่อได้)',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() => _expanded = !_expanded),
                  child: Text(_expanded ? 'ซ่อนพิกัด' : 'ดูพิกัดผิดพลาด'),
                ),
              ],
            ),
            if (_expanded) ...[
              const Divider(height: 12),
              for (final issue in widget.issues)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: SelectableText(
                    '• ${issue.endpoint} → ${issue.conciseLabel}',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          fontFamily: 'monospace',
                          color: scheme.onSurface,
                        ),
                  ),
                ),
              if (widget.onInspectLog != null)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: widget.onInspectLog,
                    icon: const Icon(Icons.bug_report_outlined, size: 16),
                    label: const Text('เปิด Diagnostic Log ทั้งหมด'),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Renders optional API images (resolving relative URLs against `apiBaseUrl`)
/// with mandatory credit/license caption, or a clean civic header when `image_url == null`.
class MediaHeaderBanner extends StatelessWidget {
  const MediaHeaderBanner({
    super.key,
    required this.media,
    required this.apiBaseUrl,
    required this.fallbackIcon,
    required this.fallbackLabel,
    this.compact = false,
  });

  final MediaAttribution media;
  final String apiBaseUrl;
  final IconData fallbackIcon;
  final String fallbackLabel;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final resolved = media.resolveImageUrl(apiBaseUrl);

    if (resolved == null) {
      if (compact) return const SizedBox.shrink();
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              scheme.primaryContainer,
              scheme.secondaryContainer,
            ],
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(fallbackIcon, color: scheme.onPrimaryContainer),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                fallbackLabel,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: scheme.onPrimaryContainer,
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: Image.network(
              resolved,
              fit: BoxFit.cover,
              semanticLabel: media.imageAlt ?? fallbackLabel,
              errorBuilder: (_, _, _) => Container(
                color: scheme.surfaceContainerHighest,
                alignment: Alignment.center,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(fallbackIcon, color: scheme.onSurfaceVariant),
                    const SizedBox(height: 4),
                    Text(
                      'ไม่สามารถโหลดภาพประกอบได้',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (media.imageCredit != null ||
            media.imageLicense != null ||
            media.imageSourceUrl != null ||
            media.imageLicenseUrl != null) ...[
          const SizedBox(height: 6),
          Text(
            [
              if (media.imageCredit != null) 'ภาพประกอบ: ${media.imageCredit}',
              if (media.imageLicense != null) 'ใบอนุญาต: ${media.imageLicense}',
              if (media.imageSourceUrl != null) 'แหล่งที่มา: ${media.imageSourceUrl}',
              if (media.imageLicenseUrl != null) 'ลิงก์ใบอนุญาต: ${media.imageLicenseUrl}',
            ].join(' • '),
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
          ),
        ],
      ],
    );
  }
}

class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.label,
    required this.color,
    this.icon,
  });

  final String label;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withAlpha(30),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withAlpha(90)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ],
      ),
    );
  }
}
