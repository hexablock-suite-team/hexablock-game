// ignore_for_file: deprecated_member_use
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_es.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('es'),
  ];

  /// Application title shown in the app bar and window title.
  ///
  /// In en, this message translates to:
  /// **'HexaBlock Suite'**
  String get appTitle;

  /// Subtitle displayed on the Home screen header.
  ///
  /// In en, this message translates to:
  /// **'Choose a hexagonal puzzle to play'**
  String get homeSubtitle;

  /// Badge indicating the player is in offline guest mode.
  ///
  /// In en, this message translates to:
  /// **'Guest · Offline'**
  String get guestModeLabel;

  /// Non-blocking warning shown on Home when local progress fails to read.
  ///
  /// In en, this message translates to:
  /// **'Could not load saved progress. You can still play normally.'**
  String get progressLoadWarning;

  /// Shown on a variant card when the player has no recorded progress yet.
  ///
  /// In en, this message translates to:
  /// **'No record yet'**
  String get noRecord;

  /// Shown on a variant card when the player has a recorded high score.
  ///
  /// In en, this message translates to:
  /// **'Best score: {score}'**
  String bestScoreLabel(int score);

  /// Label for an endless game mode.
  ///
  /// In en, this message translates to:
  /// **'Endless'**
  String get modeEndless;

  /// Label for a level-based game mode.
  ///
  /// In en, this message translates to:
  /// **'Levels'**
  String get modeLevels;

  /// Action label inviting the player to start a variant.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get playAction;

  /// Display title for the Hexa Lines variant.
  ///
  /// In en, this message translates to:
  /// **'Hexa Lines'**
  String get variantHexaLinesTitle;

  /// Short description for the Hexa Lines variant.
  ///
  /// In en, this message translates to:
  /// **'Place polyhex pieces on the board and clear full lines across all three axes.'**
  String get variantHexaLinesDescription;

  /// Fallback description for a dynamically registered variant without custom copy.
  ///
  /// In en, this message translates to:
  /// **'Play this hexagonal puzzle variant.'**
  String get variantDefaultDescription;

  /// Message shown if the variant registry has no registered variants.
  ///
  /// In en, this message translates to:
  /// **'No game variants are currently available.'**
  String get emptyVariantsMessage;

  /// Label for the current session score in the game HUD.
  ///
  /// In en, this message translates to:
  /// **'Score'**
  String get scoreLabel;

  /// Label for the player's best score in the game HUD.
  ///
  /// In en, this message translates to:
  /// **'Best'**
  String get bestLabel;

  /// Label above the 3-slot piece tray.
  ///
  /// In en, this message translates to:
  /// **'Pieces'**
  String get trayLabel;

  /// Tooltip for the back navigation button on the Game screen.
  ///
  /// In en, this message translates to:
  /// **'Back to Home'**
  String get backToHomeTooltip;

  /// Fallback message shown if a variant has no registered UI adapter.
  ///
  /// In en, this message translates to:
  /// **'This game variant is not available yet.'**
  String get variantUnavailableMessage;

  /// Badge displaying the active consecutive line-clear streak when greater than 1.
  ///
  /// In en, this message translates to:
  /// **'Streak x{count}'**
  String streakLabel(int count);

  /// Generic localized message shown when a move is rejected by game rules.
  ///
  /// In en, this message translates to:
  /// **'That piece cannot be placed there.'**
  String get rejectionInvalidMove;

  /// Localized rejection message when a placement overflows the board boundary.
  ///
  /// In en, this message translates to:
  /// **'That piece does not fit inside the board.'**
  String get rejectionOutOfBounds;

  /// Localized rejection message when a placement overlaps an occupied cell.
  ///
  /// In en, this message translates to:
  /// **'Those cells are already occupied.'**
  String get rejectionCellOccupied;

  /// Localized rejection message when targeting an already-used tray slot.
  ///
  /// In en, this message translates to:
  /// **'That piece slot is already empty.'**
  String get rejectionEmptySlot;

  /// Localized rejection message when targeting an out-of-range tray slot.
  ///
  /// In en, this message translates to:
  /// **'Please choose a valid piece from the tray.'**
  String get rejectionInvalidSlot;

  /// Localized rejection message when attempting a move after game over or victory.
  ///
  /// In en, this message translates to:
  /// **'The game has ended. No more moves can be made.'**
  String get rejectionGameOver;

  /// Localized rejection message when attempting a move while paused.
  ///
  /// In en, this message translates to:
  /// **'The game is paused.'**
  String get rejectionPaused;

  /// Localized rejection message when attempting a move while resolving.
  ///
  /// In en, this message translates to:
  /// **'Please wait for the current move to finish.'**
  String get rejectionResolving;

  /// Localized rejection message when time has run out.
  ///
  /// In en, this message translates to:
  /// **'Time has expired.'**
  String get rejectionTimeExpired;

  /// Generic localized error message shown when an unexpected exception occurs during turn execution.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong while applying your move. Please try again.'**
  String get unexpectedTurnError;

  /// Non-blocking warning shown on the Game screen when saving terminal progress fails.
  ///
  /// In en, this message translates to:
  /// **'Could not save your progress. Your final score is shown below.'**
  String get progressSaveWarning;

  /// Headline displayed in the terminal overlay when the player loses.
  ///
  /// In en, this message translates to:
  /// **'Game Over'**
  String get gameOverTitle;

  /// Headline displayed in the terminal overlay when the player wins.
  ///
  /// In en, this message translates to:
  /// **'Victory!'**
  String get victoryTitle;

  /// Badge displayed in the terminal overlay when the player beats their prior best score.
  ///
  /// In en, this message translates to:
  /// **'New Record!'**
  String get newRecordBadge;

  /// Label for the final score shown in the terminal game overlay.
  ///
  /// In en, this message translates to:
  /// **'Final Score'**
  String get finalScoreLabel;

  /// Label for the player's best score shown in the terminal game overlay.
  ///
  /// In en, this message translates to:
  /// **'Best Score'**
  String get bestScoreTitle;

  /// Primary button label in the terminal overlay to start a fresh game session.
  ///
  /// In en, this message translates to:
  /// **'Play Again'**
  String get playAgainAction;

  /// Secondary button label in the terminal overlay to return to the Home screen.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get homeAction;

  /// Badge shown on a Home variant card when an unfinished saved session can be resumed.
  ///
  /// In en, this message translates to:
  /// **'In progress'**
  String get savedSessionBadge;

  /// Dialog title asking whether to continue a saved session or start a new game.
  ///
  /// In en, this message translates to:
  /// **'Resume game?'**
  String get resumeSessionTitle;

  /// Dialog message explaining the Continue vs. New Game choice.
  ///
  /// In en, this message translates to:
  /// **'You have an unfinished game. Continue where you left off or start a new game?'**
  String get resumeSessionMessage;

  /// Primary action button to resume a saved game session.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueAction;

  /// Secondary action button to discard the saved session and start fresh.
  ///
  /// In en, this message translates to:
  /// **'New Game'**
  String get newGameAction;

  /// Non-blocking warning shown on the Game screen when auto-saving a mid-session checkpoint fails.
  ///
  /// In en, this message translates to:
  /// **'Could not save your current game. You can keep playing normally.'**
  String get sessionSaveWarning;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'es'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
