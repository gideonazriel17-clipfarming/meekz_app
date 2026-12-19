import 'dart:math';

import 'package:flutter/material.dart';

import '../../game_content/tap_target_items.dart';
import '../../widgets/meekz_theme.dart';

/// One tappable tile in a tap-target game: a letter, a picture (emoji), a
/// numeral, a group of dots or a countable object. A blank tile is an
/// empty, untappable cell that spreads the objects out in "Count and tap".
///
/// [highlight] marks the right tile during PRACTICE feedback only;
/// [selected] marks an object the child has tapped in "Count and tap".
class TapTargetTile extends StatelessWidget {
  const TapTargetTile({
    super.key,
    required this.tile,
    required this.size,
    this.highlight = false,
    this.selected = false,
    this.onTap,
    this.accent = MeekzColors.primary,
    this.accentBackground = MeekzColors.surfaceContainerLow,
  });

  final TapTile tile;
  final Size size;
  final bool highlight;
  final bool selected;
  final VoidCallback? onTap;
  final Color accent;
  final Color accentBackground;

  @override
  Widget build(BuildContext context) {
    if (tile.kind == TileKind.blank) {
      return SizedBox.fromSize(size: size);
    }
    final radius = BorderRadius.circular(MeekzRadius.lg);
    final Color fill;
    final Color edge;
    final double edgeWidth;
    if (highlight) {
      fill = MeekzColors.indicatorLowBg;
      edge = MeekzColors.success;
      edgeWidth = 4;
    } else if (selected) {
      fill = accentBackground;
      edge = accent;
      edgeWidth = 4;
    } else {
      fill = MeekzColors.surfaceContainerLowest;
      edge = accent.withValues(alpha: 0.55);
      edgeWidth = 2;
    }
    return SizedBox.fromSize(
      size: size,
      child: Material(
        color: fill,
        borderRadius: radius,
        elevation: selected || highlight ? 0 : 2,
        shadowColor: accent.withValues(alpha: 0.3),
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(color: edge, width: edgeWidth),
            ),
            padding: EdgeInsets.all(size.shortestSide * 0.1),
            alignment: Alignment.center,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned.fill(child: _content()),
                if (selected)
                  Positioned(
                    right: 0,
                    top: 0,
                    child: Icon(Icons.check_circle_rounded,
                        color: accent, size: size.shortestSide * 0.26),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _content() {
    final s = size.shortestSide;
    switch (tile.kind) {
      case TileKind.dots:
        return CustomPaint(
          key: ValueKey('dots_${tile.id}'),
          painter: DotsPainter(
            quantity: tile.quantity ?? 0,
            seed: _seed(tile.id),
            color: MeekzColors.ink,
          ),
        );
      case TileKind.picture:
      case TileKind.object:
        return FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(tile.label, style: TextStyle(fontSize: s * 0.5)),
        );
      case TileKind.letter:
      case TileKind.numeral:
        return FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            tile.label,
            style: TextStyle(
              fontSize: s * (tile.label.length > 1 ? 0.48 : 0.62),
              fontWeight: FontWeight.w800,
              color: MeekzColors.ink,
              height: 1.1,
            ),
          ),
        );
      case TileKind.blank:
        return const SizedBox.shrink();
    }
  }

  /// A stable seed from the tile ID, so the same dot group always looks
  /// the same (on every device and every run).
  static int _seed(String id) =>
      id.codeUnits.fold(17, (h, c) => (h * 31 + c) & 0x7fffffff);
}

/// Draws [quantity] equal dots scattered over a 5 × 5 grid (6 × 6 above 16
/// dots), one dot per cell with a small random shift, so dots never touch
/// and the pattern is not a familiar dice shape. [seed] fixes the layout.
///
/// Dots are all the same size, so a larger group also covers more area; a
/// known simplification for a screening prototype (noted for the report).
class DotsPainter extends CustomPainter {
  const DotsPainter({
    required this.quantity,
    required this.seed,
    required this.color,
  });

  final int quantity;
  final int seed;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final grid = quantity > 16 ? 6 : 5;
    final cell = size.shortestSide / grid;
    final origin = Offset((size.width - cell * grid) / 2,
        (size.height - cell * grid) / 2);
    final random = Random(seed);
    final cells = List.generate(grid * grid, (i) => i)..shuffle(random);
    final paint = Paint()..color = color;
    final radius = cell * 0.3;
    for (final index in cells.take(quantity)) {
      final col = index % grid;
      final row = index ~/ grid;
      final jitter = Offset(
        (random.nextDouble() - 0.5) * cell * 0.3,
        (random.nextDouble() - 0.5) * cell * 0.3,
      );
      canvas.drawCircle(
        origin + Offset((col + 0.5) * cell, (row + 0.5) * cell) + jitter,
        radius,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(DotsPainter oldDelegate) =>
      oldDelegate.quantity != quantity ||
      oldDelegate.seed != seed ||
      oldDelegate.color != color;
}
