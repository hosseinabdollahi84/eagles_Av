import 'package:flutter/material.dart';

import '../analysis/risk_engine.dart';
import '../app/palette.dart';

/// Shows where a safety score lies between risky, unclear and fine.
class ScoreScale extends StatelessWidget {
  const ScoreScale({super.key, required this.safety, required this.tone});

  final int safety;

  /// The block this scale is drawn on.
  final Tone tone;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 26,
    width: double.infinity,
    child: CustomPaint(
      painter: _ScalePainter(
        safety: safety,
        tone: tone,
        palette: Palette.of(context),
      ),
    ),
  );
}

class _ScalePainter extends CustomPainter {
  const _ScalePainter({
    required this.safety,
    required this.tone,
    required this.palette,
  });

  final int safety;
  final Tone tone;
  final Palette palette;

  @override
  void paint(Canvas canvas, Size size) {
    const inset = 3.0;
    final track = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(size.height / 2),
    );
    canvas.drawRRect(track, Paint()..color = tone.ink);

    final inner = track.deflate(inset);
    canvas
      ..save()
      ..clipRRect(inner);
    const riskyTo = (100 - RiskEngine.dangerFrom) / 100;
    const unclearTo = (100 - RiskEngine.cautionFrom) / 100;
    for (final (from, to, color) in [
      (0.0, riskyTo, palette.rose.mid),
      (riskyTo, unclearTo, palette.butter.mid),
      (unclearTo, 1.0, palette.mint.mid),
    ]) {
      canvas.drawRect(
        Rect.fromLTRB(
          inner.left + inner.width * from + (from == 0 ? 0 : inset / 2),
          0,
          inner.left + inner.width * to - (to == 1 ? 0 : inset / 2),
          size.height,
        ),
        Paint()..color = color,
      );
    }
    canvas.restore();

    final reach = size.height / 2;
    final x = reach + (size.width - reach * 2) * safety.clamp(0, 100) / 100;
    final center = Offset(x, size.height / 2);
    canvas
      ..drawCircle(center, reach, Paint()..color = tone.ink)
      ..drawCircle(center, reach - 6, Paint()..color = tone.fill);
  }

  @override
  bool shouldRepaint(_ScalePainter old) =>
      old.safety != safety || old.tone != tone || old.palette != palette;
}
