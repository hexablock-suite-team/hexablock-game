import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/infrastructure/ui/theme/app_theme.dart';
import 'package:hexa/infrastructure/ui/widgets/hex_board.dart';
import 'package:hexa/infrastructure/ui/widgets/hex_geometry.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('HexGeometry (ADR-0005 pointy-top +r down)', () {
    test(
      'should_round_trip_every_coord_of_radius_4_board_when_converting_axial_and_pixel',
      () {
        // Given
        final shape = HexagonShape(4);
        final geometry = HexGeometry.fitRadius(
          radius: 4,
          viewportSize: const Size(360, 360),
        );

        // When / Then
        final coords = shape.cells().toList();
        expect(coords.length, 61);
        for (final coord in coords) {
          final center = geometry.axialToPixel(coord);
          expect(geometry.pixelToAxial(center), coord);
        }
      },
    );

    test(
      'should_map_six_clockwise_directions_with_screen_down_r_axis_when_projecting_neighbors',
      () {
        // Given
        const geometry = HexGeometry(hexSize: 20, origin: Offset(100, 100));

        // When
        final origin = geometry.axialToPixel(const Coord(0, 0));
        final east = geometry.axialToPixel(HexDirection.e.delta);
        final southEast = geometry.axialToPixel(HexDirection.se.delta);
        final southWest = geometry.axialToPixel(HexDirection.sw.delta);
        final west = geometry.axialToPixel(HexDirection.w.delta);
        final northWest = geometry.axialToPixel(HexDirection.nw.delta);
        final northEast = geometry.axialToPixel(HexDirection.ne.delta);

        // Then (ADR-0005: +r points down on screen)
        expect(east.dx, greaterThan(origin.dx));
        expect(east.dy, closeTo(origin.dy, 1e-6));

        expect(southEast.dx, greaterThan(origin.dx));
        expect(southEast.dy, greaterThan(origin.dy));

        expect(southWest.dx, lessThan(origin.dx));
        expect(southWest.dy, greaterThan(origin.dy));

        expect(west.dx, lessThan(origin.dx));
        expect(west.dy, closeTo(origin.dy, 1e-6));

        expect(northWest.dx, lessThan(origin.dx));
        expect(northWest.dy, lessThan(origin.dy));

        expect(northEast.dx, greaterThan(origin.dx));
        expect(northEast.dy, lessThan(origin.dy));
      },
    );

    test(
      'should_round_off_center_pixels_to_nearest_axial_coord_when_hit_testing',
      () {
        // Given
        const geometry = HexGeometry(hexSize: 24, origin: Offset(200, 200));
        const target = Coord(2, -1);
        final center = geometry.axialToPixel(target);

        // When
        final slightlyRight = geometry.pixelToAxial(center + const Offset(5, 3));
        final slightlyLeft = geometry.pixelToAxial(center + const Offset(-4, -5));

        // Then
        expect(slightlyRight, target);
        expect(slightlyLeft, target);
      },
    );

    test(
      'should_fit_all_61_hex_vertices_inside_mobile_and_web_viewports_when_using_fit_radius',
      () {
        // Given
        final shape = HexagonShape(4);
        const viewports = <Size>[
          Size(320, 320),
          Size(390, 420),
          Size(900, 540),
        ];

        // When / Then
        for (final viewport in viewports) {
          final geometry = HexGeometry.fitRadius(
            radius: 4,
            viewportSize: viewport,
            padding: 8,
          );
          expect(geometry.hexSize, greaterThan(0));
          for (final coord in shape.cells()) {
            for (final vertex in geometry.hexVertices(coord)) {
              expect(vertex.dx, greaterThanOrEqualTo(0));
              expect(vertex.dx, lessThanOrEqualTo(viewport.width));
              expect(vertex.dy, greaterThanOrEqualTo(0));
              expect(vertex.dy, lessThanOrEqualTo(viewport.height));
            }
          }
        }
      },
    );
  });

  group('HexBoardWidget', () {
    testWidgets(
      'should_render_61_cells_and_report_tapped_coord_when_user_taps_board_center',
      (tester) async {
        // Given
        Coord? tappedCoord;

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 360,
                  height: 360,
                  child: HexBoardWidget(
                    radius: 4,
                    cellColors: const <Coord, Color>{},
                    onCellTap: (coord) => tappedCoord = coord,
                  ),
                ),
              ),
            ),
          ),
        );

        // When
        final boardFinder = find.byType(HexBoardWidget);
        final widget = tester.widget<HexBoardWidget>(boardFinder);
        await tester.tap(boardFinder);
        await tester.pump();

        // Then
        expect(widget.coords.length, 61);
        expect(tappedCoord, const Coord(0, 0));
      },
    );
  });
}
