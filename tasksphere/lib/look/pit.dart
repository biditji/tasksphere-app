import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../scope.dart';
import '../shell/hand.dart';
import '../theme.dart';
import 'ball.dart';
import 'feel.dart';
import 'spring.dart';

/// One ball in the pit: where it is, how fast it goes, how far it has rolled.
class PitBall {
  PitBall(this.id, this.x, this.y, this.r) : goal = r;
  final int id;
  double x, y, r, vx = 0, vy = 0, angle = 0, roll = 0;

  /// The size it grows or shrinks to.
  double goal;

  /// Falls through the floor and is gone.
  bool leaves = false;

  double _x0 = 0, _y0 = 0, _vx0 = 0, _vy0 = 0;
  double get _light => 1 / (r * r);
  double get speed => sqrt(vx * vx + vy * vy);
}

class _Hit {
  _Hit(this.a, this.b, this.nx, this.ny, this.deep, [this.wx = 0, this.wy = 0]);
  final PitBall a;

  /// Null: a wall, the floor or a finger, which moves at (wx, wy).
  final PitBall? b;
  final double nx, ny, deep, wx, wy;
}

/// Balls that fall, roll and pile up. Many tiny steps with one correction each
/// keep a pile calm; the friction between them is what makes them roll.
class PitWorld {
  final balls = <PitBall>[];
  double width = 0, height = 0;

  /// Which way they fall, in pixels per second squared.
  Offset down = const Offset(0, 2300);

  /// A finger that pushes them aside.
  Offset? finger;
  Offset _fingerSpeed = Offset.zero;
  static const _reach = 24.0;

  double _calm = 0;
  bool get asleep => _calm > .5 && finger == null;

  void wake() => _calm = 0;

  void point(Offset? at, [Offset speed = Offset.zero]) {
    finger = at;
    _fingerSpeed = speed;
    wake();
  }

  /// Throws everything that is near [from] away from it.
  void shake(Offset from, double strength, double reach) {
    for (final b in balls) {
      final dx = b.x - from.dx, dy = b.y - from.dy, d = max(1.0, sqrt(dx * dx + dy * dy)), k = part(d, reach, 0);
      b
        ..vx += dx / d * strength * k
        ..vy += (dy / d - .9) * strength * k;
    }
    wake();
  }

  void step(double dt) {
    final n = (dt * 480).ceil().clamp(1, 20), h = min(dt, .04) / n;
    for (var i = 0; i < n; i++) {
      _sub(h);
    }
    balls.removeWhere((b) => b.leaves && b.y > height + 2 * b.r);
    final fast = balls.any((b) => b.leaves || b.speed > 14 || b.y < -b.r);
    _calm = fast || finger != null ? 0 : _calm + dt;
    if (_calm > 0) {
      // Once it is quiet the numbers turn nearly upright, so they can be read.
      final k = min(1.0, dt * 5);
      for (final b in balls) {
        b.roll = 0;
        b.angle = _near(b.angle);
        b.angle += (b.angle.clamp(-.28, .28) - b.angle) * k;
      }
    }
  }

  /// The same angle between minus and plus half a turn.
  static double _near(double a) => a - 2 * pi * (a / (2 * pi)).round();

  void _sub(double h) {
    final hits = <_Hit>[];
    for (final b in balls) {
      b
        ..r += (b.goal - b.r) * min(1, 9 * h)
        ..vx = (b.vx + down.dx * h).clamp(-2600, 2600)
        ..vy = (b.vy + down.dy * h).clamp(-2600, 2600)
        .._vx0 = b.vx
        .._vy0 = b.vy
        .._x0 = b.x
        .._y0 = b.y
        ..x += b.vx * h
        ..y += b.vy * h;
    }
    for (var i = 0; i < balls.length; i++) {
      final a = balls[i];
      if (a.leaves) continue;
      for (var j = i + 1; j < balls.length; j++) {
        final b = balls[j];
        if (b.leaves) continue;
        final dx = b.x - a.x, dy = b.y - a.y, room = a.r + b.r, far = dx * dx + dy * dy;
        if (far >= room * room) continue;
        final d = max(.01, sqrt(far)), nx = far == 0 ? 0.0 : dx / d, ny = far == 0 ? 1.0 : dy / d;
        final deep = room - d, share = a._light / (a._light + b._light);
        a
          ..x -= nx * deep * share
          ..y -= ny * deep * share;
        b
          ..x += nx * deep * (1 - share)
          ..y += ny * deep * (1 - share);
        hits.add(_Hit(a, b, nx, ny, deep));
      }
      if (a.y > height - a.r) {
        hits.add(_Hit(a, null, 0, 1, a.y - height + a.r));
        a.y = height - a.r;
      }
      if (a.x < a.r) {
        hits.add(_Hit(a, null, -1, 0, a.r - a.x));
        a.x = a.r;
      } else if (a.x > width - a.r) {
        hits.add(_Hit(a, null, 1, 0, a.x - width + a.r));
        a.x = width - a.r;
      }
      if (finger case final f?) {
        final dx = f.dx - a.x, dy = f.dy - a.y, d = max(.01, sqrt(dx * dx + dy * dy)), deep = a.r + _reach - d;
        if (deep > 0) {
          a
            ..x -= dx / d * deep
            ..y = min(height - a.r, a.y - dy / d * deep);
          hits.add(_Hit(a, null, dx / d, dy / d, deep, _fingerSpeed.dx, _fingerSpeed.dy));
        }
      }
    }
    for (final b in balls) {
      b
        ..vx = (b.x - b._x0) / h
        ..vy = (b.y - b._y0) / h;
    }
    for (final hit in hits) {
      final a = hit.a, b = hit.b, nx = hit.nx, ny = hit.ny, la = a._light, lb = b?._light ?? 0;
      // Bounce, but only when they really hit each other.
      final before = ((b?._vx0 ?? hit.wx) - a._vx0) * nx + ((b?._vy0 ?? hit.wy) - a._vy0) * ny;
      final now = ((b?.vx ?? hit.wx) - a.vx) * nx + ((b?.vy ?? hit.wy) - a.vy) * ny;
      final wanted = before < -150 ? -before * .34 : 0.0;
      final p = (wanted - now) / (la + lb);
      a
        ..vx -= nx * p * la
        ..vy -= ny * p * la;
      b
        ?..vx += nx * p * lb
        ..vy += ny * p * lb;
      // Friction, which turns sliding into rolling.
      final tx = -ny, ty = nx;
      final slip =
          ((b?.vx ?? hit.wx) - a.vx) * tx +
          ((b?.vy ?? hit.wy) - a.vy) * ty -
          a.roll * a.r -
          (b == null ? 0 : b.roll * b.r);
      final most = .45 * hit.deep / h / (la + lb), f = (slip / (3 * (la + lb))).clamp(-most, most);
      a
        ..vx += tx * f * la
        ..vy += ty * f * la
        ..roll += 2 * f * la / a.r;
      b
        ?..vx -= tx * f * lb
        ..vy -= ty * f * lb
        ..roll += 2 * f * lb / b.r;
    }
    final drag = 1 - .5 * h;
    for (final b in balls) {
      b
        ..vx *= drag
        ..vy *= drag
        ..roll *= 1 - 1.4 * h
        ..angle += b.roll * h;
    }
  }
}

/// What lies in the pit: a ticket's number, and whether it is urgent.
typedef PitItem = ({int id, bool hot});

/// A pile of tickets. Tilt the phone, brush through it, tap one to open it or hold one to take it out.
class Pit extends StatefulWidget {
  const Pit({super.key, required this.items, required this.onTap, required this.onGrab, this.biggest = 34});

  /// How large a ball gets when there are only a few.
  final double biggest;
  final List<PitItem> items;
  final void Function(int id) onTap;

  /// Takes a ball out with a finger at this place on the screen.
  final void Function(int id, Offset at) onGrab;

  @override
  State<Pit> createState() => PitState();
}

class PitState extends State<Pit> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final world = PitWorld();
  final _draw = _Repaint();
  final _chance = Random(7);
  late final Ticker _ticker = createTicker(_tick);
  StreamSubscription<Offset>? _tilt;
  Duration _last = Duration.zero;
  Offset _held = const Offset(0, 9.8);
  bool _rained = false;
  late final Hand _hand = context.app.nav.hand;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _hand.addListener(_handed);
    _listen(true);
  }

  /// Whatever the hand had and did not bring back falls in from above.
  void _handed() {
    if (!_hand.holds && world.balls.where((b) => !b.leaves).length < widget.items.length) _fill();
  }

  void _listen(bool on) {
    if (on == (_tilt != null)) return;
    _tilt?.cancel();
    _tilt = !on
        ? null
        : Phone.down.listen((d) {
            if ((d - _held).distance < .45) return;
            _held = d;
            // Flat on a table they still lie on the floor, and upside down they do not fall out.
            world
              ..down = Offset(d.dx.clamp(-6.5, 6.5) * 250, d.dy.clamp(5.0, 9.8) * 235)
              ..wake();
            _run();
          }, onError: (_) {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => _listen(state == AppLifecycleState.resumed);

  @override
  void didUpdateWidget(Pit oldWidget) {
    super.didUpdateWidget(oldWidget);
    _fill();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _hand.removeListener(_handed);
    _tilt?.cancel();
    _ticker.dispose();
    _draw.dispose();
    super.dispose();
  }

  /// Large when there are few, small when there are many; urgent ones are a third larger.
  double _size(PitItem item) {
    final sum = widget.items.fold(0.0, (s, i) => s + (i.hot ? 1.69 : 1));
    final r = sqrt(.47 * world.width * world.height / (pi * max(1, sum)));
    return r.clamp(13.0, widget.biggest) * (item.hot ? 1.3 : 1);
  }

  void _fill() {
    if (world.width == 0) return;
    final wanted = {
      for (final i in widget.items)
        if (_hand.fresh || i.id != _hand.id) i.id: i,
    };
    for (final b in world.balls) {
      final item = wanted[b.id];
      if (item == null) {
        if (!b.leaves) b.vy = -120 - 160 * _chance.nextDouble();
        b.leaves = true;
      } else if (!b.leaves) {
        b.goal = _size(item);
        wanted.remove(b.id);
      }
    }
    var up = 0.0;
    for (final item in wanted.values.toList()..shuffle(_chance)) {
      final r = _size(item);
      // One after the other, each a little higher, so that they rain.
      up += _rained ? 26 : 58;
      final x = r + _chance.nextDouble() * (world.width - 2 * r);
      world.balls.add(
        PitBall(item.id, x, -r - (_rained ? 40 : 190) - up, r)
          ..vx = (_chance.nextDouble() - .5) * 160
          ..angle = _chance.nextDouble() * 6 - 3,
      );
    }
    _rained = true;
    world.wake();
    if (Springs.still) {
      for (var i = 0; i < 400; i++) {
        world.step(1 / 60);
      }
      _draw.now();
    } else {
      _run();
    }
  }

  void _run() {
    if (_ticker.isActive || Springs.still || !mounted) return;
    _last = Duration.zero;
    _ticker.start();
  }

  void _tick(Duration t) {
    final dt = (t - _last).inMicroseconds / 1e6;
    _last = t;
    if (dt <= 0) return;
    world.step(dt);
    _draw.now();
    if (world.asleep) _ticker.stop();
  }

  /// Everything in the pit feels the page being scrolled: pulled down, it leaves them hanging in the air.
  void nudge(double dy) {
    if (Springs.still || dy == 0) return;
    for (final b in world.balls) {
      b.vy += dy * (2.2 + 1.8 * _chance.nextDouble());
      b.vx += dy * (_chance.nextDouble() - .5) * 2.4;
    }
    world.wake();
    _run();
  }

  RenderBox get _box => context.findRenderObject()! as RenderBox;

  PitBall? _ball(int id) => world.balls.where((b) => b.id == id && !b.leaves).firstOrNull;

  /// Where a ball is on the screen right now.
  Rect? where(int id) {
    final b = _ball(id);
    if (b == null || !mounted || !_box.attached) return null;
    return Rect.fromCircle(center: _box.localToGlobal(Offset(b.x, b.y)), radius: b.r);
  }

  /// A tap that opens nothing: the ball jumps, and its neighbours feel it.
  void hop(int id) {
    final b = _ball(id);
    if (b == null) return;
    Feel.tick();
    world.shake(Offset(b.x, b.y + b.r), 520, 120);
    b
      ..vy = -760
      ..vx += (_chance.nextDouble() - .5) * 420;
    _run();
  }

  /// Takes a ball out at once, because a hand has it now.
  void take(int id) {
    world
      ..balls.removeWhere((b) => b.id == id)
      ..wake();
    _draw.now();
    _run();
  }

  /// Lets a ball go above the pit; it falls in with the speed the hand had.
  bool put(int id, Offset at, Offset speed) {
    if (!mounted || _ball(id) != null) return false;
    final item = widget.items.where((i) => i.id == id).firstOrNull;
    if (item == null) return false;
    final p = _box.globalToLocal(at), r = _size(item);
    world
      ..balls.add(
        PitBall(id, p.dx.clamp(r, world.width - r), min(p.dy, world.height - r), r)
          ..vx = speed.dx.clamp(-1500, 1500)
          ..vy = speed.dy.clamp(-1500, 1500),
      )
      ..wake();
    if (Springs.still) world.step(1 / 60);
    _draw.now();
    _run();
    return true;
  }

  /// The ball under a finger, with a little room around small ones.
  PitBall? _at(Offset p) {
    PitBall? best;
    var near = double.infinity;
    for (final b in world.balls) {
      if (b.leaves) continue;
      final d = (Offset(b.x, b.y) - p).distance - b.r;
      if (d < 9 && d < near) {
        near = d;
        best = b;
      }
    }
    return best;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, room) {
      if (world.width != room.maxWidth || world.height != room.maxHeight) {
        world
          ..width = room.maxWidth
          ..height = room.maxHeight;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _fill();
        });
      }
      return ExcludeSemantics(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) {
            final b = _at(d.localPosition);
            if (b != null) return widget.onTap(b.id);
            // A tap on the table makes them jump.
            Feel.tick();
            world.shake(d.localPosition, 900, 190);
            _run();
          },
          onLongPressStart: (d) {
            final b = _at(d.localPosition);
            if (b != null) widget.onGrab(b.id, d.globalPosition);
          },
          onHorizontalDragStart: (d) => world.point(d.localPosition),
          onHorizontalDragUpdate: (d) {
            world.point(d.localPosition, d.delta * 60);
            _run();
          },
          onHorizontalDragEnd: (_) => world.point(null),
          onHorizontalDragCancel: () => world.point(null),
          child: CustomPaint(size: Size.infinite, painter: _PitPainter(world, _draw, context.c.night)),
        ),
      );
    },
  );
}

class _Repaint extends ChangeNotifier {
  void now() => notifyListeners();
}

class _PitPainter extends CustomPainter {
  _PitPainter(this.world, Listenable draw, this.night) : super(repaint: draw);
  final PitWorld world;
  final bool night;

  @override
  void paint(Canvas canvas, Size size) {
    // Open at the top: they come from above the screen. What leaves is cut off at the floor.
    canvas.clipRect(Rect.fromLTRB(-40, -2000, size.width + 40, size.height + 7));
    for (final b in world.balls) {
      if (!b.leaves) paintBallShadow(canvas, Offset(b.x, size.height), b.r, up: size.height - b.r - b.y, night: night);
    }
    canvas.clipRect(Rect.fromLTRB(-40, -2000, size.width + 40, size.height));
    for (final b in world.balls) {
      paintRollingBall(canvas, Offset(b.x, b.y), b.r, b.id, b.angle, night: night);
    }
  }

  @override
  bool shouldRepaint(_PitPainter old) => old.night != night || old.world != world;
}
