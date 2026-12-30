import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../data/models.dart';
import '../look/ball.dart';
import '../look/feel.dart';
import '../look/spring.dart';
import '../scope.dart';
import '../theme.dart';

/// A place that can take what the hand holds: a column of the board, a day of the calendar.
abstract interface class HandZone {
  /// The hand is over the screen at [at]. True when it would land here.
  bool hover(Offset at);

  /// The hand went somewhere else.
  void leave();

  /// Let go here. Returns where on the screen it comes to rest, or null when it does not fit.
  Rect? drop(Offset at, Offset speed);
}

/// A ticket under a finger. Whoever is held calls [grab]; from then on the hand follows
/// the finger by itself until it lets go.
class Hand extends ChangeNotifier {
  int? id;

  /// A ticket that does not exist yet: dragged out of the plus.
  bool fresh = false;

  /// Whether the bar offers its pockets.
  bool pockets = true;

  /// The finger on the screen.
  Offset at = Offset.zero;

  /// Where it was picked up, and what it looked like there; without a [card] it is a ball.
  Rect from = Rect.zero;
  Widget? card;
  HandZone? zone;

  /// Where it goes back to when it is dropped somewhere without a meaning.
  Rect? Function(Offset at, Offset speed)? back;

  /// The pocket under the finger.
  Stage? over;

  /// Set by the layer that draws what is held.
  void Function(int id, bool fresh, Stage? pocket, Rect? to)? release;

  /// Set by the bar: which pocket is at this place.
  Stage? Function(Offset at)? pocketAt;

  bool get holds => id != null;
  bool _following = false;
  int? _pointer;
  VelocityTracker? _speed;

  void grab(
    int id,
    Offset at, {
    required Rect from,
    required Rect? Function(Offset at, Offset speed) back,
    Widget? card,
    HandZone? zone,
    bool fresh = false,
    bool pockets = true,
  }) {
    if (_following) return;
    this
      ..id = id
      ..at = at
      ..from = from
      ..back = back
      ..card = card
      ..zone = zone
      ..fresh = fresh
      ..pockets = pockets
      ..over = null;
    _pointer = null;
    _speed = VelocityTracker.withKind(PointerDeviceKind.touch);
    _following = true;
    GestureBinding.instance.pointerRouter.addGlobalRoute(_event);
    Feel.grab();
    notifyListeners();
  }

  void _event(PointerEvent e) {
    if (e is PointerMoveEvent) {
      if (_pointer == null && (e.position - at).distance > 90) return;
      _pointer ??= e.pointer;
      if (e.pointer != _pointer) return;
      _speed!.addPosition(e.timeStamp, e.position);
      at = e.position;
      final pocket = pockets ? pocketAt?.call(at) : null;
      if (pocket != over) {
        over = pocket;
        pocket == null ? Feel.unready() : Feel.ready();
      }
      if (pocket == null) {
        zone?.hover(at);
      } else {
        zone?.leave();
      }
      notifyListeners();
    } else if ((e is PointerUpEvent || e is PointerCancelEvent) && (_pointer == null || e.pointer == _pointer)) {
      _stop();
      final speed = e is PointerUpEvent ? _speed!.getVelocity().pixelsPerSecond : Offset.zero;
      final id = this.id!, pocket = e is PointerUpEvent ? over : null;
      if (pocket != null) {
        zone?.leave();
        release?.call(id, fresh, pocket, null);
      } else {
        final landed = e is PointerUpEvent ? zone?.drop(at, speed) : null;
        zone?.leave();
        release?.call(id, fresh, null, landed ?? back?.call(at, speed));
      }
    }
  }

  void _stop() {
    _following = false;
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_event);
  }

  /// It has landed: whoever hid it can show it again.
  void done() {
    id = null;
    card = null;
    zone = null;
    over = null;
    notifyListeners();
  }

  @override
  void dispose() {
    if (_following) _stop();
    super.dispose();
  }
}

/// Draws what the hand holds, above everything else.
class HandLayer extends StatefulWidget {
  const HandLayer({super.key, required this.onFresh});

  /// A new ticket was dropped into a pocket.
  final void Function(Stage stage, Rect from) onFresh;

  @override
  State<HandLayer> createState() => _HandLayerState();
}

class _HandLayerState extends State<HandLayer> with TickerProviderStateMixin {
  late final _hand = context.app.nav.hand;
  late final _x = SpringValue(this, 0, spring: _follow, exact: .3),
      _y = SpringValue(this, 0, spring: _follow, exact: .3);

  /// How large the ball is, and how much of the card is still there.
  late final _size = SpringValue(this, 0, exact: .3), _asCard = SpringValue(this, 0);

  /// 1 while it falls into a pocket.
  late final _sink = SpringValue(this, 0, spring: Springs.snap);
  late final _tilt = SpringValue(this, 0);
  double _rolled = 0, _lastX = 0;
  bool _landing = false;
  VoidCallback? _then;
  Size _card = Size.zero;

  /// From the finger to the middle of the card: it is held where it was grabbed.
  Offset _grip = Offset.zero;

  static final _follow = SpringDescription.withDampingRatio(mass: 1, stiffness: 900, ratio: .85);

  /// The ball hangs this far above the finger, so that you can see it.
  static const _above = 46.0, _held = 62.0;

  @override
  void initState() {
    super.initState();
    _x.addListener(_lean);
    _hand
      ..addListener(_moved)
      ..release = _release;
  }

  @override
  void dispose() {
    _hand
      ..removeListener(_moved)
      ..release = null;
    for (final v in [_x, _y, _size, _asCard, _sink, _tilt]) {
      v.dispose();
    }
    super.dispose();
  }

  bool _here = false;

  void _moved() {
    if (_landing) return;
    if (!_hand.holds) {
      if (_here) setState(() => _here = false);
      return;
    }
    final card = _hand.card != null;
    if (!_here) {
      _here = true;
      final from = _hand.from;
      _card = from.size;
      _grip = card ? from.center - _hand.at : Offset.zero;
      _x.jump(from.center.dx);
      _y.jump(from.center.dy);
      _size.jump(card ? 30 : from.shortestSide);
      _asCard.jump(card ? 1 : 0);
      _sink.jump(0);
      _tilt.jump(0);
      _rolled = 0;
      _lastX = from.center.dx;
      setState(() {});
    }
    final dock = context.app.nav.dock.currentState, over = _hand.over;
    final mouth = over == null ? null : dock?.pocketRect(over);
    if (mouth != null) {
      // Over a pocket it is drawn to it.
      _x.to(mouth.center.dx);
      _y.to(mouth.top - 14);
      _size.to(46);
      _asCard.to(0);
    } else {
      _x.to(_hand.at.dx + _grip.dx);
      _y.to(_hand.at.dy + _grip.dy - (card ? 10 : _above));
      _size.to(card ? 52 : _held);
      _asCard.to(card ? 1 : 0);
    }
  }

  /// What is held hangs back a little while it moves, and is straight again when it rests.
  void _lean() {
    if (!_landing) _tilt.to(((_x.target - _x.value) / 90).clamp(-.14, .14));
  }

  void _release(int id, bool fresh, Stage? pocket, Rect? to) {
    _landing = true;
    final app = context.app, dock = app.nav.dock.currentState;
    _tilt.to(0);
    if (pocket != null) {
      final hole = dock?.pocketRect(pocket) ?? _hand.from;
      _x.to(hole.center.dx, spring: Springs.snap);
      _y.to(hole.center.dy, spring: Springs.snap);
      _asCard.to(0);
      _sink.to(1);
      _after(_sink, () {
        Feel.done();
        dock?.swallowed(pocket);
        _finish();
        fresh ? widget.onFresh(pocket, hole) : app.store.moveTo(id, pocket);
      });
    } else if (to != null && !to.isEmpty) {
      _x.to(to.center.dx, spring: Springs.glide);
      _y.to(to.center.dy, spring: Springs.glide);
      _size.to(min(to.width, to.height), spring: Springs.glide);
      _asCard.to(_hand.card != null && to.width > 90 ? 1 : 0);
      _after(_y, _finish, near: 1.5);
    } else {
      // Someone else has it already, or it just goes away.
      _finish();
    }
  }

  void _finish() {
    _landing = false;
    _here = false;
    _hand.done();
    if (mounted) setState(() {});
  }

  /// Runs [then] once [v] is nearly where it goes.
  void _after(SpringValue v, VoidCallback then, {double near = .03}) {
    _then = then;
    void look() {
      if ((v.value - v.target).abs() > near && v.moving) return;
      v.removeListener(look);
      final run = _then;
      _then = null;
      if (mounted) run?.call();
    }

    v.addListener(look);
    look();
  }

  @override
  Widget build(BuildContext context) {
    if (!_here) return const SizedBox.shrink();
    final id = _hand.id!, card = _hand.card, night = context.c.night;
    return IgnorePointer(
      child: ExcludeSemantics(
        child: AnimatedBuilder(
          animation: Listenable.merge([_x, _y, _size, _asCard, _sink, _tilt]),
          child: card == null ? null : SizedBox.fromSize(size: _card, child: card),
          builder: (context, child) {
            final r = _size.value / 2, ball = 1 - _asCard.value.clamp(0.0, 1.0);
            if (r > 4) _rolled += (_x.value - _lastX) / r;
            _lastX = _x.value;
            return Stack(
              children: [
                if (child != null && ball < .98)
                  Positioned(
                    left: _x.value - _card.width / 2,
                    top: _y.value - _card.height / 2,
                    child: Opacity(
                      opacity: part(ball, .85, .3),
                      child: Transform.rotate(
                        angle: _tilt.value,
                        child: Transform.scale(scale: mix(1.03, .2, ball), child: child),
                      ),
                    ),
                  ),
                if (child == null || ball > .2)
                  Positioned(
                    left: _x.value - 60,
                    top: _y.value - 60,
                    child: CustomPaint(
                      size: const Size.square(120),
                      painter: _HeldBall(id, r * part(child == null ? 1 : ball, .2, .8), _rolled, _sink.value, night),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _HeldBall extends CustomPainter {
  _HeldBall(this.id, this.r, this.angle, this.sink, this.night);
  final int id;
  final double r, angle, sink;
  final bool night;

  @override
  void paint(Canvas canvas, Size size) {
    final at = size.center(Offset.zero), deep = sink.clamp(0.0, 1.0);
    if (deep < .4) {
      canvas.drawCircle(
        at + Offset(0, 9 * (1 - deep)),
        r * .96,
        Paint()
          ..color = Color.fromRGBO(0, 0, 0, .28 * (1 - deep * 2.5))
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
      );
    }
    paintBall(canvas, at, r * mix(1, .52, deep), BallSkin.of(id), Turn.front.roll(angle).nod(deep * 1.2), night: night);
    if (deep > 0) {
      canvas.drawCircle(at, r * mix(1, .52, deep), Paint()..color = Color.fromRGBO(0, 0, 0, .75 * deep * deep));
    }
  }

  @override
  bool shouldRepaint(_HeldBall old) => true;
}
