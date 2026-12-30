import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import 'spring.dart';

/// Switches between day and night as a circle that grows from where you tapped:
/// a picture of the old look stays on top and the circle cuts a hole in it.
class LookReveal extends StatefulWidget {
  const LookReveal({super.key, required this.child});
  final Widget child;

  static LookRevealState of(BuildContext context) => context.findAncestorStateOfType<LookRevealState>()!;

  @override
  State<LookReveal> createState() => LookRevealState();
}

class LookRevealState extends State<LookReveal> with SingleTickerProviderStateMixin {
  final _page = GlobalKey();
  late final _grow = AnimationController(vsync: this, duration: const Duration(milliseconds: 620));
  ui.Image? _old;
  Offset _from = Offset.zero;

  /// [change] switches the look; [from] is the middle of the circle on the screen.
  void turn(Offset from, VoidCallback change) {
    final box = _page.currentContext?.findRenderObject();
    if (Springs.still || box is! RenderRepaintBoundary) return change();
    _clear();
    _old = box.toImageSync(pixelRatio: MediaQuery.devicePixelRatioOf(context));
    _from = from;
    change();
    setState(() {});
    _grow.forward(from: 0).whenComplete(() {
      if (mounted) setState(_clear);
    });
  }

  void _clear() {
    _old?.dispose();
    _old = null;
  }

  @override
  void dispose() {
    _clear();
    _grow.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      RepaintBoundary(key: _page, child: widget.child),
      if (_old case final old?) IgnorePointer(child: CustomPaint(painter: _HolePainter(old, _from, _grow))),
    ],
  );
}

class _HolePainter extends CustomPainter {
  _HolePainter(this.old, this.from, this.grow) : super(repaint: grow);
  final ui.Image old;
  final Offset from;
  final Animation<double> grow;

  @override
  void paint(Canvas canvas, Size size) {
    final far = [
      Offset.zero,
      size.topRight(Offset.zero),
      size.bottomLeft(Offset.zero),
      size.bottomRight(Offset.zero),
    ].map((p) => (p - from).distance).reduce(max);
    final page = Offset.zero & size;
    canvas.clipPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(page)
        ..addOval(Rect.fromCircle(center: from, radius: far * Curves.easeInOutCubic.transform(grow.value))),
    );
    canvas.drawImageRect(old, Offset.zero & Size(old.width.toDouble(), old.height.toDouble()), page, Paint());
  }

  @override
  bool shouldRepaint(_HolePainter old) => old.old != this.old;
}
