import 'package:hexa/domain/domain.dart';

/// Maps one entry of a `gameId` section of the level catalog document into
/// the variant's [LevelConfig] (ADR-0011). One mapper per level-based variant.
abstract interface class ILevelMapper {
  /// The catalog section this mapper reads.
  String get gameId;

  /// Builds the level config from a decoded JSON entry.
  ///
  /// Throws [FormatException] when the entry is malformed or invalid, so the
  /// catalog can skip it (`UC-002 E1`).
  LevelConfig<Object?> map(Map<String, Object?> json);
}
