import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../theme.dart';
import 'spring.dart';

/// The eight colours of a pool table.
const ballColors = [
  Color(0xFFFFBF0F), // 1 yellow
  Color(0xFF1B57E0), // 2 blue
  Color(0xFFE22B20), // 3 red
  Color(0xFF6A32B8), // 4 purple
  Color(0xFFFF7A1A), // 5 orange
  Color(0xFF0C8450), // 6 green
  Color(0xFF8E1F33), // 7 maroon
  Color(0xFF1A1A1A), // 8 black
];

/// How a ball looks. A ticket keeps the same ball for life: its number decides
/// the colour, and every other set of eight has a stripe.
@immutable
class BallSkin {
  const BallSkin(this.label, this.color, {this.striped = false, this.mark});

  factory BallSkin.of(int id) =>
      _made.putIfAbsent(id, () => BallSkin('$id', ballColors[(id - 1) % 8], striped: (id - 1) ~/ 8 % 2 == 1));

  /// The logo, and the bar at the bottom when it is rolled up: a black ball with a tick.
  static const logo = BallSkin('', Color(0xFF131313), mark: true);

  static final _made = <int, BallSkin>{};

  final String label;
  final Color color;
  final bool striped;

  /// A tick instead of a number.
  final bool? mark;
}

/// How far something is turned in space: three directions, seen from the screen.
@immutable
class Turn {
  const Turn(this.x, this.y, this.z);

  /// Where the ball's own right, down and front point now, each as (x, y, z);
  /// x goes right, y down, z towards you.
  final (double, double, double) x, y, z;

  static const front = Turn((1, 0, 0), (0, 1, 0), (0, 0, 1));

  Turn _each((double, double, double) Function((double, double, double) v) f) => Turn(f(x), f(y), f(z));

  /// Rolls over the floor, like a wheel.
  Turn roll(double a) {
    final c = cos(a), s = sin(a);
    return _each((v) => (v.$1 * c - v.$2 * s, v.$1 * s + v.$2 * c, v.$3));
  }

  /// Spins like a globe; to the right for a positive angle.
  Turn spin(double a) {
    final c = cos(a), s = sin(a);
    return _each((v) => (v.$1 * c + v.$3 * s, v.$2, v.$3 * c - v.$1 * s));
  }

  /// Nods; downwards for a positive angle.
  Turn nod(double a) {
    final c = cos(a), s = sin(a);
    return _each((v) => (v.$1, v.$2 * c + v.$3 * s, v.$3 * c - v.$2 * s));
  }
}

const _white = Color(0xFFFAFAF7);

ui.Shader _glow(Offset at, double r, List<Color> colors, [List<double>? stops]) =>
    ui.Gradient.radial(at, r, colors, stops ?? [for (var i = 0; i < colors.length; i++) i / (colors.length - 1)]);

final _shade = Paint()
  ..shader = _glow(
    const Offset(-.3, -.42),
    1.62,
    const [Color(0x2EFFFFFF), Color(0x00FFFFFF), Color(0x00000000), Color(0x3D000000), Color(0x80000000)],
    const [0, .34, .46, .78, 1],
  );
final _bounce = Paint()..shader = _glow(const Offset(.26, .86), .62, const [Color(0x2EFFFFFF), Color(0x00FFFFFF)]);
final _shine = Paint()
  ..shader = _glow(Offset.zero, 1, const [Color(0xD9FFFFFF), Color(0x66FFFFFF), Color(0x00FFFFFF)], const [0, .42, 1]);
final _rim = Paint()
  ..color = const Color(0x3DFFFFFF)
  ..style = PaintingStyle.stroke
  ..strokeWidth = .035;

/// The edge of a white ball on a white page.
final _edge = Paint()
  ..color = const Color(0x24000000)
  ..style = PaintingStyle.stroke
  ..strokeWidth = .03;

void _outline(Canvas canvas, BallSkin skin, bool night) {
  final light = skin.color.computeLuminance();
  if (night) {
    if (light < .03) canvas.drawCircle(Offset.zero, .98, _rim);
  } else if (skin.striped || light > .8) {
    canvas.drawCircle(Offset.zero, .985, _edge);
  }
}

/// The part of a sphere's surface around [n], as far as you can see it: everything
/// further than [h] along that direction. A stripe is what two of these leave over.
Path? _cap((double, double, double) n, double h) {
  final (nx, ny, c) = n;
  final s = sqrt(nx * nx + ny * ny), a = sqrt(1 - h * h);
  final path = Path();
  if (s < h) {
    // Seen from the front it is a whole ellipse, from behind it is hidden.
    if (c <= 0) return null;
    path.addOval(Rect.fromCenter(center: Offset(h * s, 0), width: 2 * a * c, height: 2 * a));
  } else {
    // Its edge runs behind the ball at two points; between them the ball's own edge closes it.
    final x0 = h / s, y0 = sqrt(max(0, 1 - x0 * x0)), out = atan2(y0, x0);
    path
      ..moveTo(x0, -y0)
      ..arcTo(const Rect.fromLTRB(-1, -1, 1, 1), -out, 2 * out, false);
    if (c.abs() < .02) {
      path.lineTo(x0, -y0);
    } else {
      final t = atan2(y0 / a, (h * c.abs() / (s * a)).clamp(-1.0, 1.0));
      path.arcTo(
        Rect.fromCenter(center: Offset(h * s, 0), width: 2 * a * c.abs(), height: 2 * a),
        t,
        c > 0 ? 2 * pi - 2 * t : -2 * t,
        false,
      );
    }
    path.close();
  }
  final m = Matrix4.rotationZ(atan2(ny, nx));
  return path.transform(m.storage);
}

/// Numbers are laid out once, at a size of 100, and then only scaled.
final _numbers = <String, TextPainter>{};
TextPainter _number(String text) => _numbers.putIfAbsent(
  text,
  () => TextPainter(
    text: TextSpan(
      text: text,
      style: const TextStyle(
        fontFamily: 'Mona',
        fontSize: 100,
        height: 1,
        letterSpacing: -3.5,
        color: Color(0xFF141414),
        fontVariations: [FontVariation('wght', 820), FontVariation('wdth', 112)],
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout(),
);

final _tick = Path()
  ..moveTo(-.23, .015)
  ..lineTo(-.06, .185)
  ..lineTo(.25, -.17);

/// Draws the disc with the number on it. Seen from the side it gets narrower, exactly as on a real ball.
void _face(Canvas canvas, BallSkin skin, Turn turn, bool back, double disc, void Function(Canvas)? print) {
  final way = back ? -1.0 : 1.0;
  final n = (turn.z.$1 * way, turn.z.$2 * way, turn.z.$3 * way);
  final h = sqrt(1 - disc * disc), path = _cap(n, h);
  if (path == null) return;
  canvas.drawPath(path, Paint()..color = _white);
  if (n.$3 < .12) return;
  canvas
    ..save()
    ..transform(
      (Matrix4.identity()
            ..setEntry(0, 0, turn.x.$1 * way)
            ..setEntry(1, 0, turn.x.$2 * way)
            ..setEntry(0, 1, turn.y.$1)
            ..setEntry(1, 1, turn.y.$2)
            ..setEntry(0, 3, n.$1 * h)
            ..setEntry(1, 3, n.$2 * h))
          .storage,
    );
  if (print != null) {
    print(canvas);
  } else if (skin.mark ?? false) {
    canvas.drawPath(
      _tick,
      Paint()
        ..color = const Color(0xFF141414)
        ..style = PaintingStyle.stroke
        ..strokeWidth = .125
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  } else {
    final words = _number(skin.label),
        k = switch (skin.label.length) {
          1 => .0066,
          2 => .0058,
          _ => .0042,
        };
    canvas.scale(k);
    words.paint(canvas, Offset(-words.width / 2 + 1.5, -words.height / 2 - 1));
  }
  canvas.restore();
}

/// Draws a ball. [print] replaces the number, on a disc whose radius is about half the ball.
void paintBall(
  Canvas canvas,
  Offset center,
  double r,
  BallSkin skin,
  Turn turn, {
  bool night = false,
  double disc = .52,
  double gloss = 1,
  void Function(Canvas canvas)? print,
}) {
  if (r <= 0) return;
  canvas
    ..save()
    ..translate(center.dx, center.dy)
    ..scale(r);
  final body = Paint()..color = skin.striped ? _white : skin.color;
  canvas.drawCircle(Offset.zero, 1, body);
  if (skin.striped) {
    // The stripe: the whole ball in colour, then the two white caps above and below it.
    canvas.drawCircle(Offset.zero, 1, Paint()..color = skin.color);
    final (x, y, z) = turn.y;
    for (final n in [(x, y, z), (-x, -y, -z)]) {
      final cap = _cap(n, .6);
      if (cap != null) canvas.drawPath(cap, Paint()..color = _white);
    }
  }
  if (disc > 0) {
    _face(canvas, skin, turn, false, disc, print);
    _face(canvas, skin, turn, true, disc, print);
  }
  if (gloss > 0) {
    _gloss(canvas, gloss);
    _outline(canvas, skin, night);
  }
  canvas.restore();
}

/// The light on a ball, on a circle of radius 1. The light stays where it is while the ball turns.
void _gloss(Canvas canvas, double much) {
  final k = Color.fromRGBO(0, 0, 0, much.clamp(0, 1));
  canvas
    ..drawCircle(Offset.zero, 1, _shade..color = k)
    ..drawCircle(Offset.zero, 1, _bounce..color = k)
    ..save()
    ..translate(-.36, -.52)
    ..rotate(-.62)
    ..scale(.34, .17)
    ..drawCircle(Offset.zero, 1, _shine..color = k)
    ..restore();
}

/// Only the light, for something else that is round.
void paintGloss(Canvas canvas, Offset center, double r, [double much = 1]) {
  canvas
    ..save()
    ..translate(center.dx, center.dy)
    ..scale(r);
  _gloss(canvas, much);
  canvas.restore();
}

/// A ball that only rolls: the paint on it is recorded once and then turned, which
/// is cheap enough for a pile of them.
void paintRollingBall(Canvas canvas, Offset center, double r, int id, double angle, {bool night = false}) {
  final skin = BallSkin.of(id);
  final paint = _rolls.putIfAbsent(id, () {
    final recorder = ui.PictureRecorder();
    paintBall(Canvas(recorder), Offset.zero, 1, skin, Turn.front, gloss: 0);
    return recorder.endRecording();
  });
  canvas
    ..save()
    ..translate(center.dx, center.dy)
    ..scale(r)
    ..save()
    ..rotate(angle)
    ..drawPicture(paint)
    ..restore();
  _gloss(canvas, 1);
  _outline(canvas, skin, night);
  canvas.restore();
}

final _rolls = <int, ui.Picture>{};

final _under = Paint()
  ..shader = _glow(Offset.zero, 1, const [Color(0x59000000), Color(0x2B000000), Color(0x00000000)], const [0, .5, 1]);

/// The soft shadow where a ball touches the floor. [up] is how high it is above it.
void paintBallShadow(Canvas canvas, Offset floor, double r, {double up = 0, bool night = false}) {
  final far = part(up, 0, r * 3);
  if (far >= 1) return;
  canvas
    ..save()
    ..translate(floor.dx, floor.dy)
    ..scale(r * (.86 + .5 * far), r * .17)
    ..drawCircle(Offset.zero, 1, _under..color = Color.fromRGBO(0, 0, 0, (1 - far) * (night ? 1 : .8)))
    ..restore();
}

class BallPainter extends CustomPainter {
  const BallPainter(this.skin, {this.turn = Turn.front, this.night = false});
  final BallSkin skin;
  final Turn turn;
  final bool night;

  @override
  void paint(Canvas canvas, Size size) =>
      paintBall(canvas, size.center(Offset.zero), size.shortestSide / 2, skin, turn, night: night);

  @override
  bool shouldRepaint(BallPainter old) => old.skin != skin || old.turn != turn || old.night != night;
}

/// A ball at rest.
class Ball extends StatelessWidget {
  const Ball(this.skin, {super.key, this.size = 38, this.turn = Turn.front, this.night});
  Ball.of(int id, {super.key, this.size = 38, this.turn = Turn.front, this.night}) : skin = BallSkin.of(id);
  final BallSkin skin;
  final double size;
  final Turn turn;

  /// Whether it lies on something dark; the same as the page when not given.
  final bool? night;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: BallPainter(skin, turn: turn, night: night ?? context.c.night),
  );
}

/// A ball you can play with: brush it and it spins, let go and it rolls out until
/// its number faces you again. A tap gives it one whole turn.
class SpinBall extends StatefulWidget {
  const SpinBall(this.skin, {super.key, required this.size, this.onTap});
  final BallSkin skin;
  final double size;
  final VoidCallback? onTap;

  @override
  State<SpinBall> createState() => _SpinBallState();
}

class _SpinBallState extends State<SpinBall> with TickerProviderStateMixin {
  late final _x = AnimationController.unbounded(vsync: this), _y = AnimationController.unbounded(vsync: this);

  static final _back = SpringDescription.withDampingRatio(mass: 1, stiffness: 28, ratio: .62);

  /// Rolls on with the speed it has, to the nearest place where the number faces you.
  void _settle(AnimationController c, double speed) {
    if (Springs.still) {
      c.value = 0;
      return;
    }
    final rest = c.value + speed * .45, turns = (rest / (2 * pi)).round() * 2 * pi;
    c.animateWith(
      SpringSimulation(_back, c.value, turns, speed, tolerance: const Tolerance(distance: .002, velocity: .01)),
    );
  }

  @override
  void dispose() {
    _x.dispose();
    _y.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.size / 2;
    return ExcludeSemantics(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          _settle(_x, 9);
          widget.onTap?.call();
        },
        onHorizontalDragStart: (_) => _x.stop(),
        onHorizontalDragUpdate: (d) => _x.value += d.delta.dx / r,
        onHorizontalDragEnd: (d) => _settle(_x, (d.primaryVelocity ?? 0) / r),
        child: AnimatedBuilder(
          animation: Listenable.merge([_x, _y]),
          builder: (context, _) => CustomPaint(
            size: Size.square(widget.size),
            painter: BallPainter(widget.skin, turn: Turn.front.spin(_x.value).nod(_y.value), night: context.c.night),
          ),
        ),
      ),
    );
  }
}
