import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../data/models.dart';
import '../look/ball.dart';
import '../look/feel.dart';
import '../look/grow.dart';
import '../look/press.dart';
import '../look/spring.dart';
import '../scope.dart';
import '../shell/hand.dart';
import '../theme.dart';
import 'new_ticket.dart';
import 'open.dart';
import 'ticket.dart';

/// The whole board at once: seven tubes with the tickets of each stage stacked in them.
/// Hold a ball and drop it into another tube to move it.
class Tubes extends StatefulWidget {
  const Tubes({super.key, required this.tickets, required this.active, this.from = const {}});
  final List<Ticket> tickets;
  final bool active;

  /// Where the balls come from, on the screen.
  final Map<int, Rect> from;

  @override
  State<Tubes> createState() => _TubesState();
}

/// One ball: it waits, hops to the mouth of its tube, and falls onto the others.
class _Drop {
  _Drop(this.id, this.x, this.y, {this.wait = 0, this.falls = true, this.size = 1});
  final int id;
  double x, y, vx = 0, vy = 0, wait, size;
  bool falls, leaves = false;
}

class _TubesState extends State<Tubes> with TickerProviderStateMixin implements HandZone {
  late final Nav _nav = context.app.nav;
  late final Ticker _ticker = createTicker(_tick);
  final _box = GlobalKey();
  final _balls = <int, _Drop>{};

  /// The balls of every tube, the lowest one first.
  final _stacks = {for (final s in Stage.values) s: <_Drop>[]};
  final _draw = _Repaint();
  late final _lit = [for (final _ in Stage.values) SpringValue(this, 0, spring: Springs.snap)];
  Size _size = Size.zero;
  double _r = 0, _wanted = 18;
  Duration _last = Duration.zero;
  Stage? _over;
  bool _first = true;

  static const _down = 5200.0, _head = 34.0, _foot = 30.0;
  double get _wide => _size.width / 7;
  double get _floor => _size.height - _foot - 8;
  double _x(Stage s) => (s.index + .5) * _wide;

  @override
  void initState() {
    super.initState();
    _nav.zones[Place.board] = this;
    _nav.hand.addListener(_handed);
    for (final l in _lit) {
      l.addListener(_draw.now);
    }
  }

  @override
  void dispose() {
    if (_nav.zones[Place.board] == this) _nav.zones.remove(Place.board);
    _nav.hand.removeListener(_handed);
    _ticker.dispose();
    for (final l in _lit) {
      l.dispose();
    }
    _draw.dispose();
    super.dispose();
  }

  /// A ball that is taken out makes those above it fall; one that comes back pushes them up.
  void _handed() => _run();

  @override
  void didUpdateWidget(Tubes oldWidget) {
    super.didUpdateWidget(oldWidget);
    _fill();
  }

  List<Ticket> _in(Stage s) => [
    for (final t in widget.tickets)
      if (t.stage == s) t,
  ];

  double _rest(int i) => _floor - _wanted - i * 2 * _wanted;

  /// Puts every ball into the right tube.
  void _fill() {
    if (_size.isEmpty) return;
    var most = 1;
    for (final s in Stage.values) {
      most = max(most, _in(s).length);
    }
    _wanted = min(_wide / 2 - 6, (_floor - _head - 8) / most / 2).clamp(8.0, 24.0);
    if (_r == 0) _r = _wanted;
    final here = <int>{}, box = _box.currentContext?.findRenderObject();
    final screen = Offset.zero & MediaQuery.sizeOf(context);
    var n = 0;
    for (final s in Stage.values) {
      _stacks[s]!.clear();
      for (final (i, t) in _in(s).reversed.indexed) {
        here.add(t.id);
        var ball = _balls[t.id];
        if (ball == null) {
          final from = widget.from[t.id];
          if (Springs.still) {
            ball = _Drop(t.id, _x(s), _rest(i));
          } else if (_first && from != null && screen.contains(from.center) && box is RenderBox && box.attached) {
            // It was on the screen a moment ago: it hops over from there.
            final at = box.globalToLocal(from.center);
            ball = _Drop(t.id, at.dx, at.dy, wait: .04 + .03 * n++, falls: false);
          } else if (_first) {
            ball = _Drop(t.id, _x(s), _rest(i) - 60 - 3.0 * i);
          } else {
            ball = _Drop(t.id, _x(s), _head - _wanted, wait: .02 * n++, size: 0);
          }
          _balls[t.id] = ball;
        }
        ball.leaves = false;
        _stacks[s]!.add(ball);
      }
    }
    _first = false;
    for (final b in _balls.values) {
      if (!here.contains(b.id)) b.leaves = true;
    }
    if (Springs.still) {
      _balls.removeWhere((_, b) => b.leaves);
      for (final s in Stage.values) {
        for (final (i, b) in _stacks[s]!.indexed) {
          b
            ..x = _x(s)
            ..y = _rest(i);
        }
      }
      _r = _wanted;
      _draw.now();
    } else {
      _run();
    }
  }

  void _run() {
    if (Springs.still) return _draw.now();
    if (_ticker.isActive || !mounted) return;
    _last = Duration.zero;
    _ticker.start();
  }

  void _tick(Duration now) {
    final dt = min((now - _last).inMicroseconds / 1e6, .04);
    _last = now;
    if (dt <= 0) return;
    var busy = false;
    for (var i = 0; i < 4; i++) {
      busy = _step(dt / 4) || busy;
    }
    _draw.now();
    if (!busy) _ticker.stop();
  }

  bool _step(double dt) {
    var busy = false;
    _r += (_wanted - _r) * min(1, 14 * dt);
    if ((_wanted - _r).abs() > .05) busy = true;
    final held = _nav.hand.fresh ? null : _nav.hand.id;
    for (final s in Stage.values) {
      final tx = _x(s);
      var rest = _floor - _r, restSpeed = 0.0;
      for (final b in _stacks[s]!) {
        if (b.id == held) continue;
        b.wait -= dt;
        if (b.wait > 0) {
          busy = true;
          continue;
        }
        if (b.size < 1) {
          b.size = min(1, b.size + 8 * dt);
          busy = true;
        }
        if (!b.falls) {
          final ty = _head + _r;
          b
            ..vx += ((tx - b.x) * 620 - b.vx * 38) * dt
            ..vy += ((ty - b.y) * 620 - b.vy * 38) * dt
            ..x += b.vx * dt
            ..y += b.vy * dt;
          if ((tx - b.x).abs() < 7 && b.y < ty + 46) b.falls = true;
          busy = true;
          continue;
        }
        b
          ..x += (tx - b.x) * min(1, 20 * dt)
          ..vy += _down * dt
          ..y += b.vy * dt;
        if (b.y >= rest) {
          // One that lies deep inside another is pushed out, but not at once.
          b.y = max(rest, b.y - 2600 * dt);
          // It bounces with a third of its own speed. More would add up through the whole stack.
          b.vy = b.vy - restSpeed > 150 ? min(restSpeed, -b.vy * .34) : restSpeed;
        }
        if (b.vy.abs() > 24 || (tx - b.x).abs() > .4 || (b.y - rest).abs() > .5) busy = true;
        rest = b.y - 2 * _r;
        restSpeed = b.vy;
      }
    }
    _balls.removeWhere((_, b) {
      if (!b.leaves) return false;
      busy = true;
      return (b.size -= 9 * dt) <= 0;
    });
    return busy;
  }

  Rect? _where(int id) {
    final b = _balls[id], box = mounted ? _box.currentContext?.findRenderObject() : null;
    if (b == null || box is! RenderBox || !box.attached) return null;
    return Rect.fromCircle(center: box.localToGlobal(Offset(b.x, b.y)), radius: _r);
  }

  int? _at(Offset p) {
    int? best;
    var near = _r + 8;
    for (final b in _balls.values) {
      final d = (Offset(b.x, b.y) - p).distance;
      if (b.leaves || d >= near) continue;
      near = d;
      best = b.id;
    }
    return best;
  }

  // ---------- a ball in the hand ----------

  @override
  bool hover(Offset at) {
    final box = _box.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached) return false;
    final p = box.globalToLocal(at), inside = p.dy > -40 && p.dy < _size.height + 40;
    final s = inside ? Stage.values[(p.dx ~/ _wide).clamp(0, 6)] : null;
    if (s != _over) {
      if (s != null) Feel.tick();
      _over = s;
      for (final x in Stage.values) {
        _lit[x.index].to(x == s ? 1 : 0);
      }
    }
    return s != null;
  }

  @override
  void leave() {
    _over = null;
    for (final l in _lit) {
      l.to(0);
    }
  }

  @override
  Rect? drop(Offset at, Offset speed) {
    final hand = _nav.hand, to = _over, id = hand.id!;
    if (to == null) return null;
    final box = _box.currentContext!.findRenderObject()! as RenderBox;
    if (hand.fresh) {
      newTicket(
        context,
        from: Rect.fromCenter(center: at, width: 60, height: 60),
        stage: to,
      );
      return Rect.zero;
    }
    final t = context.app.store.ticket(id);
    if (t == null || t.stage == to) return null;
    // It falls from where the hand opened, onto the ones that are there.
    final p = box.globalToLocal(at - const Offset(0, 46));
    _balls[id]
      ?..x = p.dx
      ..y = p.dy
      ..vy = speed.dy.clamp(-900, 1800)
      ..falls = true;
    context.app.store.moveTo(id, to);
    return Rect.zero;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Padding(
      padding: EdgeInsets.fromLTRB(12, 10, 12, MediaQuery.viewPaddingOf(context).bottom + 100),
      child: LayoutBuilder(
        builder: (context, room) {
          if (room.biggest != _size) {
            _size = room.biggest;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _fill();
            });
          }
          return Semantics(
            container: true,
            label: [for (final s in Stage.values) '${s.label}, ${_in(s).length}'].join('. '),
            child: GestureDetector(
              key: _box,
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTapUp: (d) {
                final id = _at(d.localPosition);
                if (id == null) return;
                Feel.tick();
                openTicket(
                  context,
                  id,
                  from: Origin(
                    () => _where(id),
                    radius: 40,
                    color: BallSkin.of(id).color,
                    flier: ballFlier(id, () => _where(id)),
                  ),
                );
              },
              onLongPressStart: (d) {
                final id = _at(d.localPosition), from = id == null ? null : _where(id);
                if (id == null || from == null) return;
                _nav.hand.grab(id, d.globalPosition, from: from, zone: this, back: (_, _) => _where(id));
              },
              child: Stack(
                children: [
                  Positioned.fill(
                    child: CustomPaint(painter: _TubesPainter(this, c, MediaQuery.textScalerOf(context))),
                  ),
                  for (final s in Stage.values)
                    Positioned(
                      left: s.index * _wide,
                      width: _wide,
                      top: 0,
                      height: _head,
                      child: ExcludeSemantics(
                        child: Center(
                          child: RollText(
                            '${_in(s).length}',
                            style: c.text(17, 700, color: _in(s).isEmpty ? c.ink3 : c.ink),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Repaint extends ChangeNotifier {
  void now() => notifyListeners();
}

class _TubesPainter extends CustomPainter {
  _TubesPainter(this.s, this.c, this.scaler) : super(repaint: s._draw);
  final _TubesState s;
  final Palette c;
  final TextScaler scaler;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final w = s._wide, half = min(w / 2 - 3, max(s._r + 5, 20.0)), held = s._nav.hand.fresh ? null : s._nav.hand.id;
    for (final stage in Stage.values) {
      final x = s._x(stage), lit = s._lit[stage.index].value.clamp(0.0, 1.0), last = stage == Stage.delivered;
      final tube = RRect.fromRectAndCorners(
        Rect.fromLTRB(x - half, _TubesState._head, x + half, s._floor + 6),
        bottomLeft: Radius.circular(half),
        bottomRight: Radius.circular(half),
        topLeft: const Radius.circular(8),
        topRight: const Radius.circular(8),
      );
      canvas.drawRRect(
        tube.inflate(3 * lit),
        Paint()..color = last ? Color.lerp(c.cloth, const Color(0xFF10935D), lit)! : Color.lerp(c.wash, c.wash2, lit)!,
      );
      final words = TextPainter(
        text: TextSpan(
          text: stage.label,
          style: c.text(12.5, 640, color: Color.lerp(c.ink2, c.ink, lit), wide: 78, height: 1.05),
        ),
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.center,
        maxLines: 2,
      )..layout(maxWidth: w - 2);
      words.paint(canvas, Offset(x - words.width / 2, s._floor + 14));
      words.dispose();
    }
    for (final b in s._balls.values) {
      if (b.id == held || b.size <= 0) continue;
      paintRollingBall(canvas, Offset(b.x, b.y), (s._r - .5) * b.size, b.id, b.vx / 260, night: c.night);
    }
  }

  @override
  bool shouldRepaint(_TubesPainter old) => true;
}
