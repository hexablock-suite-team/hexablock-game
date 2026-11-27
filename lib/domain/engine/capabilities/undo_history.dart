import 'move_command.dart';

/// Strategy managing undo and redo command stacks for [UndoableEngine].
abstract interface class IUndoHistory<TState> {
  void push(MoveCommand<TState> command);

  MoveCommand<TState>? popUndo();

  MoveCommand<TState>? popRedo();

  bool get canUndo;

  bool get canRedo;

  void clear();
}

/// Configurable undo history parameterized by optional depth [limit] (`null` =
/// unlimited) and [allowRedo] policy (ADR-0006).
class BoundedUndoHistory<TState> implements IUndoHistory<TState> {
  final int? limit;
  final bool allowRedo;

  final List<MoveCommand<TState>> _undoStack = [];
  final List<MoveCommand<TState>> _redoStack = [];

  BoundedUndoHistory({this.limit, this.allowRedo = true}) {
    if (limit != null && limit! <= 0) {
      throw ArgumentError.value(limit, 'limit', 'Must be positive or null.');
    }
  }

  @override
  bool get canUndo => _undoStack.isNotEmpty;

  @override
  bool get canRedo => allowRedo && _redoStack.isNotEmpty;

  @override
  void push(MoveCommand<TState> command) {
    _undoStack.add(command);
    if (limit != null && _undoStack.length > limit!) {
      _undoStack.removeAt(0);
    }
    _redoStack.clear();
  }

  @override
  MoveCommand<TState>? popUndo() {
    if (_undoStack.isEmpty) {
      return null;
    }
    final command = _undoStack.removeLast();
    if (allowRedo) {
      _redoStack.add(command);
    }
    return command;
  }

  @override
  MoveCommand<TState>? popRedo() {
    if (!allowRedo || _redoStack.isEmpty) {
      return null;
    }
    final command = _redoStack.removeLast();
    _undoStack.add(command);
    if (limit != null && _undoStack.length > limit!) {
      _undoStack.removeAt(0);
    }
    return command;
  }

  @override
  void clear() {
    _undoStack.clear();
    _redoStack.clear();
  }
}
