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

/// Distinct error UI that clearly separates Malformed Data (`DataFormatException`)
/// from Network/HTTP errors (`ApiException`) and never disguises errors as Empty.
class ErrorRetryView extends StatelessWidget {
  const ErrorRetryView({
    super.key,
    required this.error,
    required this.onRetry,
  });

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isMalformed = error is DataFormatException;

    String title;
    String message;
    String ref = '';
    if (error is DataFormatException) {
      final df = error as DataFormatException;
      title = 'ข้อมูลจาก API ผิดรูปแบบ';
      message =
          '${df.message}\n(ระบบแยกกรณีข้อมูลเสียออกจากกรณีไม่มีข้อมูลเพื่อไม่ให้สับสน)';
      ref = df.referenceSummary;
    } else if (error is ApiException) {
      final ae = error as ApiException;
      title = ae.statusCode == 403
          ? 'ตรวจสอบสิทธิ์ Team ID ไม่ผ่าน'
          : 'ไม่สามารถเชื่อมต่อ API ได้';
      message = ae.message;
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
                if (ref.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: scheme.surface.withAlpha(200),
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
                FilledButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh),
                  label: const Text('ลองใหม่อีกครั้ง'),
                ),
              ],
            ),
          ),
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
