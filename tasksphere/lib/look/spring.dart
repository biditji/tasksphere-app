import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

SpringDescription _spring(double stiffness, double ratio) =>
    SpringDescription.withDampingRatio(mass: 1, stiffness: stiffness, ratio: ratio);

/// Everything in the app moves on one of these springs. A spring can be caught
/// and turned round at any moment and keeps its speed, so nothing ever jumps.
///
/// The numbers are those of Android's own expressive motion system.
abstract final class Springs {
  /// Small things that answer a finger: a button, a tick.
  static final pop = _spring(800, .6);

  /// Things that have to arrive exactly: a marker, a row.
  static final snap = _spring(700, .9);

  /// The usual one: the bar, a card, a page.
  static final glide = _spring(380, .8);

  /// Large or heavy things.
  static final slow = _spring(200, .8);

  /// Fades, which must not swing.
  static final fade = _spring(1100, 1);

  /// True when the person asked the phone for less movement; then everything is just there.
  static bool still = false;
}

/// A number on a spring.
class SpringValue extends ChangeNotifier implements ValueListenable<double> {
  SpringValue(TickerProvider vsync, this._value, {SpringDescription? spring, this.exact = .001})
    : _spring = spring ?? Springs.glide,
      _target = _value {
    _ticker = vsync.createTicker(_tick);
  }

  late final Ticker _ticker;
  final SpringDescription _spring;

  /// How close counts as arrived: a thousandth for a share, more for pixels.
  final double exact;

  SpringSimulation? _run;
  double _value, _target, _speed = 0;

  @override
  double get value => _value;
  double get target => _target;
  double get speed => _speed;
  bool get moving => _run != null;

  void _tick(Duration t) {
    final run = _run;
    if (run == null) return;
    final s = t.inMicroseconds / 1e6;
    if (run.isDone(s)) return jump(_target);
    _value = run.x(s);
    _speed = run.dx(s);
    notifyListeners();
  }

  /// Goes to [target], from wherever it is and however fast it moves now.
  void to(double target, {SpringDescription? spring, double? speed}) {
    if (Springs.still) return jump(target);
    if (target == _target && speed == null && (_run != null || target == _value)) return;
    _target = target;
    _run = SpringSimulation(
      spring ?? _spring,
      _value,
      target,
      speed ?? _speed,
      tolerance: Tolerance(distance: exact, velocity: exact * 10),
    );
    _ticker
      ..stop()
      ..start();
  }

  /// Is there at once, for example because a finger holds it.
  void jump(double value, {double speed = 0}) {
    _run = null;
    if (_ticker.isActive) _ticker.stop();
    _target = value;
    _speed = speed;
    if (_value == value) return;
    _value = value;
    notifyListeners();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}

typedef SprungBuilder = Widget Function(BuildContext context, double value, Widget? child);

/// Moves to [value] on a spring whenever it changes.
class Sprung extends StatefulWidget {
  const Sprung({super.key, required this.value, required this.builder, this.from, this.spring, this.child});
  final double value;

  /// Where it starts when it first appears; without it, it is there at once.
  final double? from;
  final SpringDescription? spring;
  final SprungBuilder builder;
  final Widget? child;

  @override
  State<Sprung> createState() => _SprungState();
}

class _SprungState extends State<Sprung> with SingleTickerProviderStateMixin {
  late final _v = SpringValue(this, widget.from ?? widget.value, spring: widget.spring)..to(widget.value);

  @override
  void didUpdateWidget(Sprung old) {
    super.didUpdateWidget(old);
    _v.to(widget.value, spring: widget.spring);
  }

  @override
  void dispose() {
    _v.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: _v,
    builder: (context, v, child) => widget.builder(context, v, child),
    child: widget.child,
  );
}

/// Comes up into its place when it first appears, one after the other by [order].
class Arrive extends StatefulWidget {
  const Arrive({super.key, this.order = 0, this.from = const Offset(0, 28), required this.child});
  final int order;
  final Offset from;
  final Widget child;

  @override
  State<Arrive> createState() => _ArriveState();
}

class _ArriveState extends State<Arrive> with SingleTickerProviderStateMixin {
  late final _v = SpringValue(this, Springs.still ? 1 : 0);
  Timer? _wait;

  @override
  void initState() {
    super.initState();
    if (Springs.still) return;
    _wait = Timer(Duration(milliseconds: 45 * widget.order), () => _v.to(1));
  }

  @override
  void dispose() {
    _wait?.cancel();
    _v.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: _v,
    // Always the same widgets around it, or the child would start anew when it has arrived.
    builder: (_, v, child) => Opacity(
      opacity: (v * 1.6).clamp(0, 1),
      child: Transform.translate(offset: widget.from * (1 - v), child: child),
    ),
    child: widget.child,
  );
}

double mix(double a, double b, double t) => a + (b - a) * t;

/// Where [v] is between [from] and [to], from 0 to 1.
double part(double v, double from, double to) => ((v - from) / (to - from)).clamp(0.0, 1.0);

/// A child of a Stack that springs to [rect] whenever that changes.
class SprungBox extends StatefulWidget {
  const SprungBox({super.key, required this.rect, required this.child, this.spring});
  final Rect rect;
  final SpringDescription? spring;
  final Widget child;

  @override
  State<SprungBox> createState() => _SprungBoxState();
}

class _SprungBoxState extends State<SprungBox> with TickerProviderStateMixin {
  late final _all = [for (final v in _sides(widget.rect)) SpringValue(this, v, spring: widget.spring, exact: .3)];
  late final _any = Listenable.merge(_all);

  static List<double> _sides(Rect r) => [r.left, r.top, r.width, r.height];

  @override
  void didUpdateWidget(SprungBox oldWidget) {
    super.didUpdateWidget(oldWidget);
    for (final (i, v) in _sides(widget.rect).indexed) {
      _all[i].to(v, spring: widget.spring);
    }
  }

  @override
  void dispose() {
    for (final v in _all) {
      v.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _any,
    child: widget.child,
    builder: (_, child) => Positioned(
      left: _all[0].value,
      top: _all[1].value,
      width: max(0, _all[2].value),
      height: max(0, _all[3].value),
      child: child!,
    ),
  );
}
