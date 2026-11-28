import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_lines/hexa_lines.dart';
import 'package:hexa/infrastructure/di/providers.dart';
import 'package:hexa/infrastructure/ui/theme/app_theme.dart';
import 'package:hexa/infrastructure/ui/widgets/hex_board.dart';
import 'package:hexa/infrastructure/ui/widgets/hex_piece_preview.dart';
import 'package:hexa/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import 'variant_ui_adapter.dart';

/// Strongly-typed session controller bridging the generic [GameViewModel] for
/// `hexa_lines` to the shared [GameScreen] shell (`ADR-0008`).
final class HexaLinesSessionController implements IGameSessionController {
  final GameViewModel<HexColor, PlacePiece, LinesState, HexaLinesBoardView>
  viewModel;
  final Map<
    GameSessionStateListener,
    GameStateListener<HexaLinesBoardView>
  >
  _listenerMap =
      <GameSessionStateListener, GameStateListener<HexaLinesBoardView>>{};

  HexaLinesSessionController({required this.viewModel});

  @override
  GameViewState<Object?> get state => viewModel.state;

  @override
  void addListener(GameSessionStateListener listener) {
    void wrapped(GameViewState<HexaLinesBoardView> next) => listener(next);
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
  Future<void> startNewGame() async {
    await viewModel.start();
  }

  @override
  void dispose() {
    _listenerMap.clear();
    viewModel.dispose();
  }
}

/// Registered [IVariantUiAdapter] for `hexa_lines` (`ADR-0008`).
///
/// Renders the shared pointy-top [HexBoardWidget] and the fixed 3-slot [Tray]
/// across responsive mobile and desktop/web viewports.
final class HexaLinesUiAdapter implements IVariantUiAdapter {
  static const double _wideBreakpoint = 680.0;

  final HexaLinesFactory _factory;
  final HexaLinesPresenter _presenter;

  HexaLinesUiAdapter({
    HexaLinesFactory? factory,
    this._presenter = const HexaLinesPresenter(),
  }) : _factory = factory ?? HexaLinesFactory();

  @override
  String get gameId => _factory.gameId;

  @override
  IGameSessionController createController(WidgetRef ref) {
    final startGameUseCase = StartGameUseCase<HexColor, PlacePiece, LinesState>(
      progressRepository: ref.read(progressRepositoryProvider),
      seedGenerator: ref.read(seedGeneratorProvider),
    );
    final viewModel =
        GameViewModel<HexColor, PlacePiece, LinesState, HexaLinesBoardView>(
          gameId: _factory.gameId,
          factory: _factory,
          startGameUseCase: startGameUseCase,
          presenter: _presenter,
        );
    return HexaLinesSessionController(viewModel: viewModel);
  }

  @override
  Widget buildPlayArea(
    BuildContext context,
    IGameSessionController controller,
    GameViewState<Object?> state,
  ) {
    final boardView = state.boardView;
    if (boardView is! HexaLinesBoardView) {
      return const SizedBox.shrink();
    }

    final theme = Theme.of(context);
    final palette =
        theme.extension<HexaPalette>() ??
        (theme.brightness == Brightness.dark
            ? HexaPalette.dark
            : HexaPalette.light);
    final l10n = AppLocalizations.of(context)!;

    final cellColors = <Coord, Color>{
      for (final entry in boardView.occupiedCells.entries)
        entry.key: palette.colorFor(entry.value),
    };

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide =
            constraints.maxWidth > _wideBreakpoint &&
            constraints.maxWidth > constraints.maxHeight;

        final boardWidget = HexBoardWidget(
          radius: boardView.boardRadius,
          coords: boardView.boardCoords,
          cellColors: cellColors,
        );

        final trayPanel = _HexaLinesTray(
          label: l10n.trayLabel,
          tray: boardView.tray,
          palette: palette,
          vertical: isWide,
        );

        if (isWide) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(flex: 3, child: boardWidget),
                const SizedBox(width: 20),
                SizedBox(width: 260, child: trayPanel),
              ],
            ),
          );
        }

        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: boardWidget),
              const SizedBox(height: 12),
              SizedBox(height: 148, child: trayPanel),
            ],
          ),
        );
      },
    );
  }
}

final class _HexaLinesTray extends StatelessWidget {
  final String label;
  final List<Piece<HexColor>?> tray;
  final HexaPalette palette;
  final bool vertical;

  const _HexaLinesTray({
    required this.label,
    required this.tray,
    required this.palette,
    required this.vertical,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final slots = List<Widget>.generate(tray.length, (index) {
      final piece = tray[index];
      final slotCard = Container(
        key: Key('tray_slot_$index'),
        decoration: BoxDecoration(
          color: colors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: colors.outlineVariant),
        ),
        padding: const EdgeInsets.all(8),
        child: piece == null
            ? const SizedBox.expand()
            : HexPiecePreview(
                cells: <Coord, Color>{
                  for (final entry in piece.cells.entries)
                    entry.key: palette.colorFor(entry.value),
                },
              ),
      );
      return Expanded(
        child: Padding(
          padding: vertical
              ? EdgeInsets.only(bottom: index < tray.length - 1 ? 10 : 0)
              : EdgeInsets.only(right: index < tray.length - 1 ? 10 : 0),
          child: slotCard,
        ),
      );
    });

    return Container(
      key: const Key('hexa_lines_tray'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surfaceContainer,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.labelLarge?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: vertical
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: slots,
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: slots,
                  ),
          ),
        ],
      ),
    );
  }
}
