import '../ports/preferences_repository.dart';
import '../preferences/app_preferences.dart';
import 'use_case.dart';

/// Result of [LoadPreferencesUseCase] containing hydrated [preferences] and
/// whether reading from storage failed (`UC-015`).
final class LoadPreferencesOutput {
  final AppPreferences preferences;
  final bool loadFailed;

  const LoadPreferencesOutput({
    required this.preferences,
    this.loadFailed = false,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LoadPreferencesOutput &&
          other.preferences == preferences &&
          other.loadFailed == loadFailed;

  @override
  int get hashCode => Object.hash(preferences, loadFailed);

  @override
  String toString() =>
      'LoadPreferencesOutput(preferences: $preferences, loadFailed: $loadFailed)';
}

/// Loads device-global [AppPreferences] asynchronously, degrading safely to
/// defaults if storage fails (`UC-015`).
final class LoadPreferencesUseCase
    implements IUseCase<NoParams, LoadPreferencesOutput> {
  final IPreferencesRepository _preferencesRepository;

  const LoadPreferencesUseCase({
    required IPreferencesRepository preferencesRepository,
  }) : _preferencesRepository = preferencesRepository;

  @override
  Future<LoadPreferencesOutput> call([
    NoParams input = const NoParams(),
  ]) async {
    try {
      final loaded = await _preferencesRepository.load();
      return LoadPreferencesOutput(preferences: loaded, loadFailed: false);
    } catch (_) {
      return const LoadPreferencesOutput(
        preferences: AppPreferences(),
        loadFailed: true,
      );
    }
  }
}
