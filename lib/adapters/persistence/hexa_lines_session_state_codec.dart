import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_lines/hexa_lines.dart';

import 'hex_board_json_codec.dart';
import 'saved_session_format_exception.dart';
import 'session_state_codec.dart';

/// Pure-Dart [ISessionStateCodec] for Hexa Lines (`hexa_lines`) [LinesState]
/// serialization (`ADR-0009`).
final class HexaLinesSessionStateCodec extends ISessionStateCodec<LinesState> {
  static const String _keyTray = 'tray';
  static const String _keyStreak = 'streak';
  static const String _keyColor = 'color';

  const HexaLinesSessionStateCodec();

  @override
  String get gameId => HexaLinesFactory.defaultGameId;

  @override
  Map<String, Object?> encode(LinesState state) {
    final radius = HexBoardJsonCodec.requireHexagonRadius(
      state.board,
      codecName: 'HexaLinesSessionStateCodec',
    );
    return <String, Object?>{
      HexBoardJsonCodec.keyBoardRadius: radius,
      HexBoardJsonCodec.keyCells: HexBoardJsonCodec.encodeCells(
        state.board.cells,
        valueKey: _keyColor,
        encodeValue: (color) => color.name,
      ),
      _keyTray: <Object?>[
        for (final piece in state.tray)
          if (piece == null)
            null
          else
            <String, Object?>{
              HexBoardJsonCodec.keyCells: HexBoardJsonCodec.encodeCells(
                piece.cells,
                valueKey: _keyColor,
                encodeValue: (color) => color.name,
              ),
            },
      ],
      _keyStreak: state.streak,
    };
  }

  @override
  LinesState decode(Map<String, Object?> json) {
    final radius = HexBoardJsonCodec.readNonNegativeInt(
      json,
      HexBoardJsonCodec.keyBoardRadius,
      stateName: 'LinesState',
    );
    final streak = HexBoardJsonCodec.readNonNegativeInt(
      json,
      _keyStreak,
      stateName: 'LinesState',
    );
    final rawTray = json[_keyTray];
    if (rawTray is! List<Object?>) {
      throw const SavedSessionFormatException(
        'LinesState field "tray" must be a JSON list.',
      );
    }

    final shape = HexagonShape(radius);
    final boardCells = HexBoardJsonCodec.decodeCells<HexColor>(
      json[HexBoardJsonCodec.keyCells],
      valueKey: _keyColor,
      context: 'LinesState.board.cells',
      shape: shape,
      decodeValue: _decodeColor,
    );

    final tray = <Piece<HexColor>?>[];
    for (var i = 0; i < rawTray.length; i++) {
      final slot = rawTray[i];
      if (slot == null) {
        tray.add(null);
        continue;
      }
      if (slot is! Map<Object?, Object?>) {
        throw SavedSessionFormatException(
          'Tray slot $i must be null or a JSON object.',
        );
      }
      final pieceCells = HexBoardJsonCodec.decodeCells<HexColor>(
        slot[HexBoardJsonCodec.keyCells],
        valueKey: _keyColor,
        context: 'LinesState.tray[$i].cells',
        decodeValue: _decodeColor,
      );
      if (pieceCells.isEmpty) {
        throw SavedSessionFormatException(
          'Tray slot $i must contain at least one cell.',
        );
      }
      tray.add(Piece<HexColor>(pieceCells));
    }

    return LinesState(
      board: HexBoard<HexColor>(shape: shape, cells: boardCells),
      tray: tray,
      streak: streak,
    );
  }

  static HexColor _decodeColor(Object? rawValue, Coord coord, int index) {
    if (rawValue is! String) {
      throw SavedSessionFormatException(
        'Cell at $coord (index $index) must contain string "$_keyColor".',
      );
    }
    try {
      return HexColor.values.byName(rawValue);
    } on ArgumentError {
      throw SavedSessionFormatException(
        'Unknown HexColor "$rawValue" at $coord (index $index).',
      );
    }
  }
}
