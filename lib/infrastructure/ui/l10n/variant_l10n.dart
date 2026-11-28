import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_lines/hexa_lines_factory.dart';
import 'package:hexa/l10n/app_localizations.dart';

/// Localized display copy for a registered [IGameVariant].
final class VariantCopy {
  final String title;
  final String description;

  const VariantCopy({required this.title, required this.description});
}

/// Resolves localized display text for a variant `gameId` and [GameMode]
/// without embedding UI copy in domain or ViewModels (`BR-G2`).
VariantCopy localizedVariantCopy(AppLocalizations l10n, String gameId) {
  switch (gameId) {
    case HexaLinesFactory.defaultGameId:
      return VariantCopy(
        title: l10n.variantHexaLinesTitle,
        description: l10n.variantHexaLinesDescription,
      );
    default:
      return VariantCopy(
        title: gameId,
        description: l10n.variantDefaultDescription,
      );
  }
}

/// Resolves a localized label for a [GameMode].
String localizedGameMode(AppLocalizations l10n, GameMode mode) {
  return switch (mode) {
    GameMode.endless => l10n.modeEndless,
    GameMode.levels => l10n.modeLevels,
  };
}
