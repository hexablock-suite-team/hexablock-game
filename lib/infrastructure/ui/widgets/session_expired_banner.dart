import 'package:hexa/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Localized non-blocking banner shown when the player's **AuthSession**
/// expires locally or via HTTP `401`, offering a direct "Sign in" action
/// (`UC-014 A2`, `AC-014-2`, `UC-016 E2`, `ADR-0012`).
final class SessionExpiredBanner extends StatelessWidget {
  final Key signInButtonKey;
  final Key dismissButtonKey;
  final VoidCallback onSignIn;
  final VoidCallback onDismiss;

  const SessionExpiredBanner({
    super.key,
    required this.signInButtonKey,
    required this.dismissButtonKey,
    required this.onSignIn,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Material(
      color: colors.errorContainer,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.lock_clock_outlined,
                  color: colors.onErrorContainer,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.sessionExpiredTitle,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: colors.onErrorContainer,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        l10n.sessionExpiredMessage,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onErrorContainer,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                FilledButton.icon(
                  key: signInButtonKey,
                  onPressed: onSignIn,
                  icon: const Icon(Icons.login_rounded, size: 18),
                  label: Text(l10n.signInAction),
                ),
                TextButton(
                  key: dismissButtonKey,
                  onPressed: onDismiss,
                  style: TextButton.styleFrom(
                    foregroundColor: colors.onErrorContainer,
                  ),
                  child: Text(l10n.dismissAction),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
