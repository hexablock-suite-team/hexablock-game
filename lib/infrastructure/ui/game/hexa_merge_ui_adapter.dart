import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_merge/hexa_merge.dart';
import 'package:hexa/infrastructure/di/providers.dart';
import 'package:hexa/infrastructure/ui/theme/app_theme.dart';
import 'package:hexa/infrastructure/ui/widgets/hex_board.dart';
import 'package:hexa/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import 'variant_ui_adapter.dart';

/// Strongly-typed session controller bridging the generic [GameViewModel] for
/// `hexa_merge` to the shared [GameScreen] shell (`ADR-0008`).
final class HexaMergeSessionController implements IGameSessionController {
  final GameViewModel<Tile, Slide, MergeState<Tile>, HexaMergeBoardView>
  viewModel;
  final Map<GameSessionStateListener, GameStateListener<HexaMergeBoardView>>
  _listenerMap =
      <GameSessionStateListener, GameStateListener<HexaMergeBoardView>>{};

  HexaMergeSessionController({required this.viewModel});

  @override
  GameViewState<Object?> get state => viewModel.state;

  @override
  void addListener(GameSessionStateListener listener) {
    void wrapped(GameViewState<HexaMergeBoardView> next) => listener(next);
    _listenerMap[listener] = wrapped;
    viewModel.addListener(wrapped);
  }

  @override
  void removeListener(GameSessionStateListener listener) {
    final wrapped = _listenerMap.remove(listener);
    if (wrapped != null) {
      viewModel.removeListener(wrapped);
    }
  }

  @override
  Future<void> start({bool resume = false}) async {
    await viewModel.start(resume: resume);
  }

  @override
  Future<void> playAgain() async {
    await viewModel.playAgain();
  }

  @override
  Future<void> undo() async {
    await viewModel.undo();
  }

  /// Submits a directional [Slide] move along [direction].
  Future<void> submitSlide(HexDirection direction) async {
    await viewModel.submitMove(Slide(direction));
  }

  @override
  void completeResolution() {
    viewModel.completeResolution();
  }

  @override
  void dispose() {
    _listenerMap.clear();
    viewModel.dispose();
  }
}

/// Registered [IVariantUiAdapter] for `hexa_merge` (`ADR-0008`).
///
/// Renders the shared pointy-top [HexBoardWidget] with numbered power-of-two
/// tiles styled by [HexaMergePalette] and a compact localized target tile HUD
/// badge.
final class HexaMergeUiAdapter extends IVariantUiAdapter {
  final HexaMergeFactory _factory;
  final HexaMergePresenter _presenter;

  HexaMergeUiAdapter({
    HexaMergeFactory? factory,
    this._presenter = const HexaMergePresenter(),
  }) : _factory = factory ?? HexaMergeFactory();

  @override
  String get gameId => _factory.gameId;

  @override
  String localizedTitle(AppLocalizations l10n) => l10n.variantHexaMergeTitle;

  @override
  String localizedDescription(AppLocalizations l10n) =>
      l10n.variantHexaMergeDescription;

  @override
  Widget? buildHudAccessory(
    BuildContext context,
    IGameSessionController controller,
  ) {
    final boardView = controller.state.boardView;
    if (boardView is! HexaMergeBoardView) {
      return null;
    }
    final l10n = AppLocalizations.of(context)!;
    return _TargetTileBadge(label: l10n.targetTileLabel(boardView.targetValue));
  }

  @override
  IGameSessionController createController(WidgetRef ref) {
    final persistSessionUseCase = ref.read(persistSessionUseCaseProvider);
    final startGameUseCase = StartGameUseCase<Tile, Slide, MergeState<Tile>>(
      progressRepository: ref.read(progressRepositoryProvider),
      seedGenerator: ref.read(seedGeneratorProvider),
      savedSessionRepository: ref.read(savedSessionRepositoryProvider),
      persistSessionUseCase: persistSessionUseCase,
    );
    final submitMoveUseCase = SubmitMoveUseCase<Tile, Slide, MergeState<Tile>>(
      recordGameResultUseCase: ref.read(recordGameResultUseCaseProvider),
      persistSessionUseCase: persistSessionUseCase,
    );
    final undoMoveUseCase = UndoMoveUseCase<Tile, Slide, MergeState<Tile>>(
      persistSessionUseCase: persistSessionUseCase,
    );
    final viewModel =
        GameViewModel<Tile, Slide, MergeState<Tile>, HexaMergeBoardView>(
          gameId: _factory.gameId,
          factory: _factory,
          startGameUseCase: startGameUseCase,
          submitMoveUseCase: submitMoveUseCase,
          undoMoveUseCase: undoMoveUseCase,
          presenter: _presenter,
        );
    return HexaMergeSessionController(viewModel: viewModel);
  }

  @override
  Widget buildPlayArea(
    BuildContext context,
    IGameSessionController controller,
    GameViewState<Object?> state,
  ) {
    final boardView = state.boardView;
    if (boardView is! HexaMergeBoardView ||
        controller is! HexaMergeSessionController) {
      return const SizedBox.shrink();
    }

    final theme = Theme.of(context);
    final palette =
        theme.extension<HexaMergePalette>() ??
        (theme.brightness == Brightness.dark
            ? HexaMergePalette.dark
            : HexaMergePalette.light);

    final cellColors = <Coord, Color>{};
    final cellLabels = <Coord, String>{};
    final cellLabelColors = <Coord, Color>{};

    for (final entry in boardView.tiles.entries) {
      final style = palette.styleFor(entry.value);
      cellColors[entry.key] = style.background;
      cellLabels[entry.key] = '${entry.value}';
      cellLabelColors[entry.key] = style.foreground;
    }

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: HexBoardWidget(
          radius: boardView.boardRadius,
          coords: boardView.boardCoords,
          cellColors: cellColors,
          cellLabels: cellLabels,
          cellLabelColors: cellLabelColors,
        ),
      ),
    );
  }
}

final class _TargetTileBadge extends StatelessWidget {
  final String label;

  const _TargetTileBadge({required this.label});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
      key: const Key('hexa_merge_target_badge'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: colors.secondaryContainer,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.flag_rounded,
            size: 16,
            color: colors.onSecondaryContainer,
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: theme.textTheme.labelMedium?.copyWith(
              color: colors.onSecondaryContainer,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
