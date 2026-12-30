import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../data/sample.dart';
import '../theme.dart';
import 'ball.dart';
import 'icons.dart';
import 'spring.dart';

enum _Hair { parted, curls, long, crop, bob }

/// How one of the team is drawn.
class _Look {
  const _Look(this.back, this.skin, this.hair, this.shirt, this.style, {this.glasses = false, this.beard = 0});
  final Color back, skin, hair, shirt;
  final _Hair style;
  final bool glasses;

  /// 0 none, 1 stubble, 2 a full beard.
  final int beard;
}

const _looks = {
  'VP': _Look(
    Color(0xFFFFC22B),
    Color(0xFFC98B5F),
    Color(0xFF1B1310),
    Color(0xFF131313),
    _Hair.parted,
    glasses: true,
    beard: 1,
  ),
  'AM': _Look(Color(0xFF86B6FF), Color(0xFFDCA67C), Color(0xFF2A1A13), Color(0xFFF7F4EE), _Hair.curls),
  'RJ': _Look(Color(0xFFFF8B76), Color(0xFFE2AE86), Color(0xFF24130F), Color(0xFF0B5C41), _Hair.long),
  'KV': _Look(Color(0xFF83D5AB), Color(0xFFB57A4F), Color(0xFF17100E), Color(0xFF2B3FA8), _Hair.crop, beard: 2),
  'NS': _Look(Color(0xFFCDB0FF), Color(0xFFD59C70), Color(0xFF3A1F17), Color(0xFFE2541F), _Hair.bob, glasses: true),
};

/// Someone from the team. [eyes] is where they look, [lids] how far the eyes are
/// open and [mouth] how far the mouth is.
class FacePainter extends CustomPainter {
  const FacePainter(this.who, {this.eyes = Offset.zero, this.lids = 1, this.mouth = 0, this.grey = 0});
  final String who;
  final Offset eyes;
  final double lids, mouth;

  /// 1 for someone who is not picked.
  final double grey;

  static Path _p(String d) => _paths.putIfAbsent(d, () => svgPath(d));
  static final _paths = <String, Path>{};

  @override
  void paint(Canvas canvas, Size size) {
    final look = _looks[who]!, small = size.shortestSide < 30;
    canvas
      ..save()
      ..scale(size.shortestSide / 100)
      ..clipPath(Path()..addOval(const Rect.fromLTRB(0, 0, 100, 100)), doAntiAlias: true);
    if (grey > 0) {
      final k = grey, lum = [.2126 * k, .7152 * k, .0722 * k];
      canvas.saveLayer(
        const Rect.fromLTRB(0, 0, 100, 100),
        Paint()
          ..colorFilter = ColorFilter.matrix([
            lum[0] + 1 - k, lum[1], lum[2], 0, 0, //
            lum[0], lum[1] + 1 - k, lum[2], 0, 0,
            lum[0], lum[1], lum[2] + 1 - k, 0, 0,
            0, 0, 0, 1 - .35 * k, 0,
          ]),
      );
    }
    void fill(Path p, Color color) => canvas.drawPath(p, Paint()..color = color);
    void line(Path p, Color color, double width) => canvas.drawPath(
      p,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    final dark = Color.lerp(look.skin, const Color(0xFF5A2A18), .3)!;
    canvas.drawRect(const Rect.fromLTRB(0, 0, 100, 100), Paint()..color = look.back);

    // The whole portrait is a little larger than life, so it still reads at 24 pixels.
    canvas
      ..translate(50, 56)
      ..scale(1.2)
      ..translate(-50, -52);

    // Behind the head.
    if (look.style == _Hair.long) {
      fill(_p('M24 92C17 58 22 17 50 17S83 58 76 92C70 96 30 96 24 92z'), look.hair);
    } else if (look.style == _Hair.bob) {
      fill(_p('M25 67C19 40 26 17 50 17S81 40 75 67C74 73 66 73 65 66L35 66C34 73 26 73 25 67z'), look.hair);
    }
    fill(_p('M8 104C9 86 28 81 42 77L58 77C72 81 91 86 92 104z'), look.shirt);
    fill(_p('M41.500 60L58.500 60L58.500 78C58.500 84 41.500 84 41.500 78z'), look.skin);
    fill(_p('M41.500 68C46 75 54 75 58.500 68L58.500 72C54 79 46 79 41.500 72z'), dark);

    // The head turns a little towards what it looks at.
    final turn = Offset(eyes.dx * 1.6, eyes.dy * 1.2);
    canvas
      ..save()
      ..translate(turn.dx * .5, turn.dy * .5);
    for (final x in [31.5, 68.5]) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset(x - turn.dx * .6, 51), width: 8, height: 11),
        Paint()..color = dark,
      );
    }
    final head = _p('M31.500 46C31.500 32 39 26 50 26S68.500 32 68.500 46C68.500 61 61 73 50 73S31.500 61 31.500 46z');
    fill(head, look.skin);
    canvas
      ..save()
      ..translate(turn.dx, turn.dy);

    if (look.beard == 2) {
      fill(
        _p(
          'M31 47C31 68 39 77.500 50 77.500S69 68 69 47C67 55 63 58.500 57 57.500C53 56.500 47 56.500 43 57.500C37 58.500 33 55 31 47z',
        ),
        look.hair,
      );
    } else if (look.beard == 1) {
      canvas
        ..save()
        ..clipPath(head);
      fill(_p('M30 52C36 60 40 58 50 57.500S64 60 70 52L70 80L30 80z'), look.hair.withValues(alpha: .26));
      canvas.restore();
    }

    // Eyes.
    final iris = Offset(eyes.dx * 1.5, eyes.dy * 1.2);
    for (final x in [42.3, 57.7]) {
      final open = lids.clamp(0.08, 1.0);
      canvas.drawOval(
        Rect.fromCenter(center: Offset(x, 49.5) + iris, width: small ? 6.2 : 5, height: (small ? 7.2 : 6.4) * open),
        Paint()..color = const Color(0xFF17100D),
      );
    }
    if (!small) {
      line(_p('M38.200 42.800Q42 40.600 46 42.300M54 42.300Q58 40.600 61.800 42.800'), look.hair, 2.1);
      line(_p('M50.300 50.500L49 56.800L51.800 57.200'), dark, 1.7);
    }
    if (look.glasses) {
      final frame = Paint()
        ..color = const Color(0xFF17100D)
        ..style = PaintingStyle.stroke
        ..strokeWidth = small ? 2.8 : 2;
      for (final x in [42.0, 58.0]) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(x, 49.8), width: 13.6, height: 12.4),
            const Radius.circular(5.4),
          ),
          frame,
        );
      }
      canvas.drawLine(const Offset(48.8, 48.8), const Offset(51.2, 48.8), frame);
    }
    if (mouth > .02) {
      final at = Rect.fromCenter(center: const Offset(50, 64.2), width: 10.5 - 2 * mouth, height: 2 + 7 * mouth);
      canvas.drawOval(at, Paint()..color = const Color(0xFF4A1512));
    } else {
      final bright = look.beard == 2;
      fill(
        _p('M42.800 61.200Q50 63.600 57.200 61.200Q55.600 68.600 50 68.600T42.800 61.200z'),
        bright ? const Color(0xFFFDF8F2) : const Color(0xFFFFFBF5),
      );
      if (!small) {
        line(
          _p('M42.800 61.200Q50 63.600 57.200 61.200Q55.600 68.600 50 68.600T42.800 61.200z'),
          const Color(0xFF6A261C),
          1,
        );
      }
    }
    canvas.restore();

    // In front of the head.
    canvas.translate(turn.dx * .6, turn.dy * .6);
    switch (look.style) {
      case _Hair.parted:
        fill(
          _p(
            'M29.500 49C25 28 35 15.500 52 16.500C67 15 76 29 70.500 49C69 41.500 66.500 37 62.500 34.500C54 36 46 33.500 42 30.500C40 34.500 33.500 38 29.500 49z',
          ),
          look.hair,
        );
      case _Hair.curls:
        for (final (x, y, r) in const [
          (31.5, 39.0, 6.4), (34.0, 30.0, 8.4), (41.5, 23.0, 9.2), (51.0, 19.8, 9.8), (60.5, 23.0, 9.2), //
          (67.0, 30.5, 8.0), (69.0, 39.5, 5.8), (45.0, 30.0, 7.0), (56.0, 29.5, 7.2),
        ]) {
          canvas.drawCircle(Offset(x, y), r, Paint()..color = look.hair);
        }
      case _Hair.long:
        fill(_p('M50 25C40 27 32.500 38 31 60C24 40 28 18 50 18S76 40 69 60C67.500 38 60 27 50 25z'), look.hair);
        for (final x in [30.8, 69.2]) {
          canvas.drawCircle(Offset(x, 59.5), 2.1, Paint()..color = const Color(0xFFFFD25E));
        }
      case _Hair.crop:
        fill(_p('M30.500 47C28 28 37 19 50 19S72 28 69.500 47C68 38 64 32.500 50 32.500S32 38 30.500 47z'), look.hair);
      case _Hair.bob:
        fill(
          _p('M30.500 47C29 28 38 21 50 21S71 28 69.500 47C67 42 63 40.500 58 40.800C48 41.500 38 40 30.500 47z'),
          look.hair,
        );
    }
    canvas.restore();
    if (grey > 0) canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(FacePainter old) =>
      old.who != who || old.eyes != eyes || old.lids != lids || old.mouth != mouth || old.grey != grey;
}

/// A round portrait of someone from the team.
class Face extends StatelessWidget {
  const Face(this.who, {super.key, this.size = 34, this.grey = 0});
  final String who;
  final double size, grey;

  @override
  Widget build(BuildContext context) => Semantics(
    label: people[who]!.name,
    child: CustomPaint(
      size: Size.square(size),
      painter: FacePainter(who, grey: grey),
    ),
  );
}

/// How far a mouth is open while someone talks: syllables of different lengths, with a
/// breath in between.
double speech(double seconds) =>
    (sin(seconds * 17) * .5 + .5) * (.35 + .65 * (sin(seconds * 5.3) * .5 + .5)) * (sin(seconds * 1.8) > -.72 ? 1 : 0);

/// The colour behind someone.
Color faceColor(String who) => _looks[who]!.back;

/// A portrait that is awake: it blinks now and then, looks at something, and talks.
class LiveFace extends StatefulWidget {
  const LiveFace(this.who, {super.key, this.size = 54, this.eyes = Offset.zero, this.talks = false});
  final String who;
  final double size;

  /// Where it looks: from -1 to 1 in each direction.
  final Offset eyes;
  final bool talks;

  @override
  State<LiveFace> createState() => _LiveFaceState();
}

class _LiveFaceState extends State<LiveFace> with TickerProviderStateMixin {
  static final _chance = Random();
  late final _x = SpringValue(this, widget.eyes.dx), _y = SpringValue(this, widget.eyes.dy);
  late final _blink = AnimationController(vsync: this, duration: const Duration(milliseconds: 170));
  late final _mouth = AnimationController(vsync: this, duration: const Duration(seconds: 7));
  Timer? _next;

  @override
  void initState() {
    super.initState();
    _wait();
    _talk();
  }

  void _wait() {
    if (Springs.still) return;
    _next = Timer(Duration(milliseconds: 1600 + _chance.nextInt(4200)), () {
      if (!mounted) return;
      _blink.forward(from: 0);
      _wait();
    });
  }

  void _talk() {
    if (widget.talks && !Springs.still) {
      _mouth.repeat();
    } else {
      _mouth
        ..stop()
        ..value = 0;
    }
  }

  @override
  void didUpdateWidget(LiveFace oldWidget) {
    super.didUpdateWidget(oldWidget);
    _x.to(widget.eyes.dx);
    _y.to(widget.eyes.dy);
    if (oldWidget.talks != widget.talks) _talk();
  }

  @override
  void dispose() {
    _next?.cancel();
    _x.dispose();
    _y.dispose();
    _blink.dispose();
    _mouth.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: people[widget.who]!.name,
    child: AnimatedBuilder(
      animation: Listenable.merge([_x, _y, _blink, _mouth]),
      builder: (_, _) {
        final b = _blink.value, t = _mouth.value * 7;
        return CustomPaint(
          size: Size.square(widget.size),
          painter: FacePainter(
            widget.who,
            eyes: Offset(_x.value, _y.value),
            lids: 1 - sin(pi * b),
            mouth: widget.talks ? speech(t) : 0,
          ),
        );
      },
    ),
  );
}

/// Portraits that overlap a little. [ring] is the colour they sit on.
class Faces extends StatelessWidget {
  const Faces(this.who, {super.key, this.size = 26, required this.ring});
  final List<String> who;
  final double size;
  final Color ring;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final (i, w) in who.indexed)
        Align(
          widthFactor: i == who.length - 1 ? 1 : .74,
          alignment: Alignment.centerLeft,
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: ring,
              border: Border.all(color: ring, width: 2, strokeAlign: BorderSide.strokeAlignOutside),
            ),
            child: Face(w, size: size),
          ),
        ),
    ],
  );
}

/// Balls in a rack, as many as fit: the sign of a list, showing how full it is.
class Rack extends StatelessWidget {
  const Rack(this.count, {super.key, this.size = 46, this.first = 1});
  final int count;
  final double size;

  /// The colour it starts with.
  final int first;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _RackPainter(count, first, context.c));
}

class _RackPainter extends CustomPainter {
  _RackPainter(this.count, this.first, this.c);
  final int count, first;
  final Palette c;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 48);
    const r = 6.7;
    // The frame: a triangle with round corners.
    canvas.drawPath(
      Path()
        ..moveTo(24, 7.5)
        ..lineTo(43.2, 40.5)
        ..lineTo(4.8, 40.5)
        ..close(),
      Paint()
        ..color = c.wash2
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawPath(
      Path()
        ..moveTo(24, 7.5)
        ..lineTo(43.2, 40.5)
        ..lineTo(4.8, 40.5)
        ..close(),
      Paint()..color = c.page,
    );
    const step = 2 * r;
    var n = 0;
    for (var row = 2; row >= 0; row--) {
      for (var i = 0; i <= row; i++) {
        if (n >= count) return;
        final at = Offset(24 + (i - row / 2) * step, 37.6 - (2 - row) * step * sqrt(3) / 2);
        paintBall(
          canvas,
          at,
          r,
          BallSkin('', ballColors[(first - 1 + n * 3) % 8]),
          Turn.front,
          disc: 0,
          night: c.night,
        );
        n++;
      }
    }
  }

  @override
  bool shouldRepaint(_RackPainter old) => old.count != count || old.c != c;
}
