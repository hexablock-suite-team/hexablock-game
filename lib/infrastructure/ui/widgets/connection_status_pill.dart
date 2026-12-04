import 'package:hexa/infrastructure/ui/theme/app_theme.dart';
import 'package:hexa/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Stateless connectivity status pill supporting both warm Offline and cool
/// Online visual states in light and dark themes.
final class ConnectionStatusPill extends StatelessWidget {
  final bool isOnline;

  const ConnectionStatusPill({super.key, required this.isOnline});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final tokens = HexaUiTokens.of(context);
    final badgeColors = isOnline ? tokens.onlineBadge : tokens.offlineBadge;
    final icon = isOnline
        ? Icons.cloud_done_outlined
        : Icons.cloud_off_outlined;
    final label = isOnline ? l10n.statusOnline : l10n.statusOffline;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: badgeColors.background,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: badgeColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: badgeColors.foreground),
          const SizedBox(width: 6),
          Text(
            label,
            style: theme.textTheme.labelMedium?.copyWith(
              color: badgeColors.foreground,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
