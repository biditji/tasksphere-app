import 'dart:math';

import 'package:flutter/material.dart';

import 'feel.dart';
import 'spring.dart';

/// A row you can push to the right. Past a certain point it is ready, and letting go does it.
class Swipe extends StatefulWidget {
  const Swipe({super.key, required this.child, required this.behind, required this.onGo, this.far = 78});
  final Widget child;

  /// What shows in the gap: how far it is open, 0 to 1, and whether letting go does something.
  final Widget Function(BuildContext context, double open, bool ready) behind;
  final VoidCallback onGo;
  final double far;

  @override
  State<Swipe> createState() => _SwipeState();
}

class _SwipeState extends State<Swipe> with SingleTickerProviderStateMixin {
  late final _x = SpringValue(this, 0, exact: .3);
  double _finger = 0;
  bool _ready = false;

  @override
  void dispose() {
    _x.dispose();
    super.dispose();
  }

  void _drag(double dx) {
    _finger = max(0, _finger + dx);
    final most = widget.far * 1.7;
    _x.jump(most * (1 - exp(-_finger / most)));
    final ready = _x.value > widget.far * .82;
    if (ready == _ready) return;
    _ready = ready;
    ready ? Feel.ready() : Feel.unready();
  }

  void _end(double speed) {
    final go = _ready && speed > -300;
    _finger = 0;
    _ready = false;
    _x.to(0, speed: min(speed, 0));
    if (go) widget.onGo();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    excludeFromSemantics: true,
    onHorizontalDragUpdate: (d) => _drag(d.delta.dx),
    onHorizontalDragEnd: (d) => _end(d.primaryVelocity ?? 0),
    onHorizontalDragCancel: () => _end(0),
    child: AnimatedBuilder(
      animation: _x,
      child: widget.child,
      builder: (context, child) => Stack(
        children: [
          if (_x.value > 1)
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: _x.value,
              child: Center(child: widget.behind(context, (_x.value / widget.far).clamp(0, 1), _ready)),
            ),
          Transform.translate(offset: Offset(_x.value, 0), child: child),
        ],
      ),
    ),
  );
}
