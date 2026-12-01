import 'package:hexa/application/application.dart';

/// Immutable presentation state exposed by [SettingsViewModel] (`ADR-0003`,
/// `ADR-0010`).
final class SettingsViewState {
  final AppPreferences preferences;
  final bool isLoading;
  final bool loadFailed;
  final bool saveFailed;

  const SettingsViewState({
    this.preferences = const AppPreferences(),
    this.isLoading = false,
    this.loadFailed = false,
    this.saveFailed = false,
  });

  factory SettingsViewState.initial() =>
      const SettingsViewState(isLoading: true);

  SettingsViewState copyWith({
    AppPreferences? preferences,
    bool? isLoading,
    bool? loadFailed,
    bool? saveFailed,
  }) {
    return SettingsViewState(
      preferences: preferences ?? this.preferences,
      isLoading: isLoading ?? this.isLoading,
      loadFailed: loadFailed ?? this.loadFailed,
      saveFailed: saveFailed ?? this.saveFailed,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SettingsViewState &&
          other.preferences == preferences &&
          other.isLoading == isLoading &&
          other.loadFailed == loadFailed &&
          other.saveFailed == saveFailed;

  @override
  int get hashCode =>
      Object.hash(preferences, isLoading, loadFailed, saveFailed);

  @override
  String toString() =>
      'SettingsViewState(preferences: $preferences, isLoading: $isLoading, '
      'loadFailed: $loadFailed, saveFailed: $saveFailed)';
}
