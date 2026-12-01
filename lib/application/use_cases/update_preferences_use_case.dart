import '../ports/preferences_repository.dart';
import '../preferences/app_preferences.dart';
import 'use_case.dart';

/// Result of [UpdatePreferencesUseCase] preserving the requested [preferences]
/// for the current session even when persistence fails (`UC-018 E1`).
final class UpdatePreferencesOutput {
  final AppPreferences preferences;
  final bool saveFailed;

  const UpdatePreferencesOutput({
    required this.preferences,
    this.saveFailed = false,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is UpdatePreferencesOutput &&
          other.preferences == preferences &&
          other.saveFailed == saveFailed;

  @override
  int get hashCode => Object.hash(preferences, saveFailed);

  @override
  String toString() =>
      'UpdatePreferencesOutput(preferences: $preferences, saveFailed: $saveFailed)';
}

/// Persists updated device-global [AppPreferences] while reporting write
/// failures non-blockingly (`UC-018 E1`).
final class UpdatePreferencesUseCase
    implements IUseCase<AppPreferences, UpdatePreferencesOutput> {
  final IPreferencesRepository _preferencesRepository;

  const UpdatePreferencesUseCase({
    required IPreferencesRepository preferencesRepository,
  }) : _preferencesRepository = preferencesRepository;

  @override
  Future<UpdatePreferencesOutput> call(AppPreferences input) async {
    try {
      await _preferencesRepository.save(input);
      return UpdatePreferencesOutput(preferences: input, saveFailed: false);
    } catch (_) {
      return UpdatePreferencesOutput(preferences: input, saveFailed: true);
    }
  }
}
