import 'package:hexa/domain/domain.dart';
import 'package:hexa/infrastructure/ui/game/variant_ui_registry.dart';
import 'package:hexa/l10n/app_localizations.dart';

/// Localized display copy for a registered [IGameVariant].
final class VariantCopy {
  final String title;
  final String description;

  const VariantCopy({required this.title, required this.description});
}

/// Resolves localized display text for a variant `gameId` via
/// [VariantUiRegistry] without embedding UI copy in domain or ViewModels
/// (`BR-G2`, `ADR-0008`).
VariantCopy localizedVariantCopy(
  AppLocalizations l10n,
  String gameId,
  VariantUiRegistry registry,
) {
  final adapter = registry.tryGet(gameId);
  if (adapter != null) {
    return VariantCopy(
      title: adapter.localizedTitle(l10n),
      description: adapter.localizedDescription(l10n),
    );
  }
  return VariantCopy(title: gameId, description: '');
}

/// Resolves a localized label for a [GameMode].
String localizedGameMode(AppLocalizations l10n, GameMode mode) {
  return switch (mode) {
    GameMode.endless => l10n.modeEndless,
    GameMode.levels => l10n.modeLevels,
  };
}
