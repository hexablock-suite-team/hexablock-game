/// Optional capability for games supporting undo and redo operations.
abstract interface class IUndoable {
  bool undo();

  bool redo();

  bool get canUndo;

  bool get canRedo;
}
