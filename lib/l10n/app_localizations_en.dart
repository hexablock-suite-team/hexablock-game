// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'HexaBlock Suite';

  @override
  String get homeSubtitle => 'Choose a hexagonal puzzle to play';

  @override
  String get guestModeLabel => 'Guest · Offline';

  @override
  String get progressLoadWarning =>
      'Could not load saved progress. You can still play normally.';

  @override
  String get noRecord => 'No record yet';

  @override
  String bestScoreLabel(int score) {
    return 'Best score: $score';
  }

  @override
  String get modeEndless => 'Endless';

  @override
  String get modeLevels => 'Levels';

  @override
  String get playAction => 'Play';

  @override
  String get variantHexaLinesTitle => 'Hexa Lines';

  @override
  String get variantHexaLinesDescription =>
      'Place polyhex pieces on the board and clear full lines across all three axes.';

  @override
  String get variantDefaultDescription => 'Play this hexagonal puzzle variant.';

  @override
  String get emptyVariantsMessage =>
      'No game variants are currently available.';

  @override
  String get scoreLabel => 'Score';

  @override
  String get bestLabel => 'Best';

  @override
  String get trayLabel => 'Pieces';

  @override
  String get backToHomeTooltip => 'Back to Home';

  @override
  String get variantUnavailableMessage =>
      'This game variant is not available yet.';
}
