import 'package:flutter/material.dart';

import '../app/palette.dart';

/// The app's signature: a solid pastel block whose color is the verdict, with radar
/// rings that start at one point of it. While [isActive], a ring keeps travelling out.
class RadarPanel extends StatefulWidget {
  const RadarPanel({
    super.key,
    required this.tone,
    required this.focus,
    required this.child,
    this.fromTop = false,
    this.isActive = false,
  });

  final Tone tone;

  /// Where the rings start, measured from the right edge and the bottom. With
  /// [fromTop] it is the top, for panels whose text grows below that point.
  final Offset focus;
  final bool fromTop;
  final bool isActive;
  final Widget child;

  static const radius = BorderRadius.vertical(bottom: Radius.circular(40));

  @override
  State<RadarPanel> createState() => _RadarPanelState();
}

class _RadarPanelState extends State<RadarPanel>
    with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(RadarPanel old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    final moves = widget.isActive && !MediaQuery.disableAnimationsOf(context);
    if (moves && !_pulse.isAnimating) {
      _pulse.repeat();
    } else if (!moves) {
      _pulse
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<Tone>(
    tween: _ToneTween(end: widget.tone),
    duration: const Duration(milliseconds: 600),
    curve: Curves.easeInOut,
    builder: (context, tone, child) => ClipRRect(
      borderRadius: RadarPanel.radius,
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _RadarPainter(
            tone: tone,
            focus: widget.focus,
            fromTop: widget.fromTop,
            pulse: _pulse,
          ),
          child: child,
        ),
      ),
    ),
    child: widget.child,
  );
}

class _ToneTween extends Tween<Tone> {
  _ToneTween({super.end});

  @override
  Tone lerp(double t) => Tone.lerp(begin!, end!, t);
}

class _RadarPainter extends CustomPainter {
  _RadarPainter({
    required this.tone,
    required this.focus,
    required this.fromTop,
    required this.pulse,
  }) : super(repaint: pulse);

  /// Ring edges, as a share of the panel's width.
  static const _rings = [.30, .50, .74, 1.02];

  final Tone tone;
  final Offset focus;
  final bool fromTop;
  final Animation<double> pulse;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(
      size.width - focus.dx,
      fromTop ? focus.dy : size.height - focus.dy,
    );
    canvas.drawRect(Offset.zero & size, Paint()..color = tone.fill);

    // Each disc lies on the larger one, so the color deepens toward the middle.
    for (final (index, ring) in _rings.reversed.indexed) {
      canvas.drawCircle(
        center,
        size.width * ring,
        Paint()..color = tone.mid.withValues(alpha: .22 + index * .08),
      );
    }

    if (pulse.value == 0) return;
    for (final lag in const [0.0, .5]) {
      final t = (pulse.value + lag) % 1;
      canvas.drawCircle(
        center,
        size.width * (.12 + t * .95),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = tone.ink.withValues(alpha: .32 * (1 - t)),
      );
    }
  }

  @override
  bool shouldRepaint(_RadarPainter old) =>
      old.tone != tone || old.focus != focus || old.fromTop != fromTop;
}
