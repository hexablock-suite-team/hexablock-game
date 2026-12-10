import 'package:material_ui/material_ui.dart';

/// Shared Material 3 notice banner used on authentication screens to display
/// either validation/conflict errors or non-blocking offline connectivity
/// notices (`UC-012`, `UC-013`).
final class AuthNoticeBanner extends StatelessWidget {
  final String message;
  final bool isConnectivityNotice;

  const AuthNoticeBanner({
    super.key,
    required this.message,
    required this.isConnectivityNotice,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final background = isConnectivityNotice
        ? colors.secondaryContainer
        : colors.errorContainer;
    final foreground = isConnectivityNotice
        ? colors.onSecondaryContainer
        : colors.onErrorContainer;
    final icon = isConnectivityNotice
        ? Icons.cloud_off_rounded
        : Icons.error_outline_rounded;

    return Material(
      color: background,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: foreground, size: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(color: foreground),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
