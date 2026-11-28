// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppLocalizationsEs extends AppLocalizations {
  AppLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String get appTitle => 'HexaBlock Suite';

  @override
  String get homeSubtitle => 'Elige un rompecabezas hexagonal para jugar';

  @override
  String get guestModeLabel => 'Invitado · Sin conexión';

  @override
  String get progressLoadWarning =>
      'No se pudo cargar el progreso guardado. Puedes seguir jugando con normalidad.';

  @override
  String get noRecord => 'Sin récord';

  @override
  String bestScoreLabel(int score) {
    return 'Mejor puntuación: $score';
  }

  @override
  String get modeEndless => 'Infinito';

  @override
  String get modeLevels => 'Niveles';

  @override
  String get playAction => 'Jugar';

  @override
  String get variantHexaLinesTitle => 'Hexa Lines';

  @override
  String get variantHexaLinesDescription =>
      'Coloca piezas polihexagonales en el tablero y completa líneas en los tres ejes.';

  @override
  String get variantDefaultDescription =>
      'Juega esta variante de rompecabezas hexagonal.';

  @override
  String get emptyVariantsMessage =>
      'No hay variantes de juego disponibles en este momento.';

  @override
  String get scoreLabel => 'Puntuación';

  @override
  String get bestLabel => 'Mejor';

  @override
  String get trayLabel => 'Piezas';

  @override
  String get backToHomeTooltip => 'Volver al inicio';

  @override
  String get variantUnavailableMessage =>
      'Esta variante de juego aún no está disponible.';
}
