import 'dart:math';

import 'package:flutter/material.dart';

/// One dot for every app, or for every antivirus engine. The dots shrink until all of
/// them fit into [maxRows] rows.
class DotGrid extends StatelessWidget {
  const DotGrid({
    super.key,
    required this.dots,
    required this.semanticLabel,
    this.maxRows = 4,
    this.maxSize = 17,
  });

  /// Colors with how many dots each one gets, in reading order.
  final List<(Color, int)> dots;
  final String semanticLabel;
  final int maxRows;
  final double maxSize;

  static const _gapShare = .42;

  @override
  Widget build(BuildContext context) {
    final count = dots.fold(0, (sum, group) => sum + group.$2);
    return Semantics(
      label: semanticLabel,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          var perRow = max(1, _fit(width, maxSize));
          while (count > perRow * maxRows) {
            perRow++;
          }
          // Full rows end exactly at the right edge.
          final size = width / (perRow + (perRow - 1) * _gapShare);
          final rows = max(1, (count / perRow).ceil());
          return CustomPaint(
            size: Size(width, size * (rows + (rows - 1) * _gapShare)),
            painter: _DotPainter(dots: dots, perRow: perRow, size: size),
          );
        },
      ),
    );
  }

  static int _fit(double width, double size) =>
      ((width + size * _gapShare) / (size * (1 + _gapShare))).ceil();
}

class _DotPainter extends CustomPainter {
  const _DotPainter({
    required this.dots,
    required this.perRow,
    required this.size,
  });

  final List<(Color, int)> dots;
  final int perRow;
  final double size;

  @override
  void paint(Canvas canvas, Size _) {
    final step = size * (1 + DotGrid._gapShare);
    var index = 0;
    for (final (color, count) in dots) {
      final paint = Paint()..color = color;
      for (var i = 0; i < count; i++, index++) {
        canvas.drawCircle(
          Offset(
            index % perRow * step + size / 2,
            index ~/ perRow * step + size / 2,
          ),
          size / 2,
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_DotPainter old) =>
      old.perRow != perRow || old.size != size || !_sameDots(old.dots);

  bool _sameDots(List<(Color, int)> other) {
    if (other.length != dots.length) return false;
    for (var i = 0; i < dots.length; i++) {
      if (other[i] != dots[i]) return false;
    }
    return true;
  }
}
