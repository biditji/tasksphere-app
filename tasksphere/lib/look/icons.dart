import 'dart:math';

import 'package:flutter/material.dart';
import 'package:path_parsing/path_parsing.dart';

class _PathSink extends PathProxy {
  final path = Path();
  @override
  void moveTo(double x, double y) => path.moveTo(x, y);
  @override
  void lineTo(double x, double y) => path.lineTo(x, y);
  @override
  void cubicTo(double x1, double y1, double x2, double y2, double x3, double y3) =>
      path.cubicTo(x1, y1, x2, y2, x3, y3);
  @override
  void close() => path.close();
}

Path svgPath(String d) {
  final sink = _PathSink();
  writeSvgPathDataToPath(d, sink);
  return sink.path;
}

/// Icons on a 24px grid. The four places are solid and move when they are
/// picked; everything else is a line with cut ends, to go with the typeface.
enum Glyph {
  home(''),
  board(''),
  chat(''),
  calendar(''),
  search('M17.300 10.800a6.500 6.500 0 1 1-13 0a6.500 6.500 0 1 1 13 0zM15.500 15.500L20.800 20.800'),
  bell('M5.500 17.500V10.800a6.500 6.500 0 0 1 13 0V17.500M3.500 17.500H20.500M9.300 20.900a3.200 2.600 0 0 0 5.400 0'),
  plus('M12 4.500V19.500M4.500 12H19.500'),
  close('M5.800 5.800L18.200 18.200M18.200 5.800L5.800 18.200'),
  down('M5.500 9L12 15.500L18.500 9'),
  left('M15 5.500L8.500 12L15 18.500'),
  right('M9 5.500L15.500 12L9 18.500'),
  check('M4.800 12.600L9.800 17.600L19.400 7'),
  up('M12 20V5M5.300 11.400L12 4.700L18.700 11.400'),
  reply('M9.500 5L4 10.500L9.500 16M4.300 10.500H13.500a6 6 0 0 1 6 6V19'),
  video('M3.500 6.500H14.500V17.500H3.500zM14.500 11L20.500 7.300V16.700L14.500 13'),
  head(
    'M4.500 15V12a7.500 7.500 0 0 1 15 0V15M4.500 13.500H8V20H6.500a2 2 0 0 1-2-2zM19.500 13.500H16V20H17.500a2 2 0 0 0 2-2z',
  ),
  clip(
    'M19.800 11.300L12 19.100a4.800 4.800 0 0 1-6.800-6.800L13.300 4.200a3.300 3.300 0 0 1 4.700 4.700L9.900 17a1.700 1.700 0 0 1-2.500-2.400L14.800 7.200',
  ),
  mic('M9 6.300a3 3 0 0 1 6 0V11.300a3 3 0 0 1-6 0zM5.300 11.300a6.700 6.700 0 0 0 13.400 0M12 18V21.300'),
  micOff(
    'M9 9V11.300a3 3 0 0 0 4.800 2.400M15 10.500V6.300a3 3 0 0 0-5.700-1.300M5.300 11.300A6.700 6.700 0 0 0 16.500 16.200M18.700 11.300c0 .8-.1 1.500-.4 2.200M12 18V21.300M3.800 3.800L20.200 20.200',
  ),
  leave(
    'M2.200 12.900C4.600 9.700 8.100 7.900 12 7.900C15.900 7.900 19.400 9.700 21.800 12.900C22.200 13.450 22.150 14.100 21.700 14.600L19.800 16.600C19.300 17.100 18.600 17.200 18 16.850L15.500 15.350C15 15.050 14.700 14.550 14.700 13.950V12.300C12.950 11.800 11.050 11.800 9.300 12.300V13.950C9.300 14.550 9 15.050 8.500 15.350L6 16.850C5.400 17.200 4.700 17.100 4.200 16.600L2.300 14.600C1.850 14.100 1.800 13.450 2.200 12.900z',
    solid: true,
  ),
  lock('M5 10.500H19V20.500H5zM8 10.500V7.700a4 4 0 0 1 8 0V10.500'),
  out('M14 4H19.500V20H14M10.300 16.700L15 12L10.300 7.300M15 12H3.500'),
  plug('M9 3V8M15 3V8M6 8H18V11a6 6 0 0 1-12 0zM12 17V21'),
  trash('M4 7H20M9 7V4H15V7M6.300 7L7.300 20.500H16.700L17.700 7'),
  user('M16 8.300a4 4 0 1 1-8 0a4 4 0 1 1 8 0zM4.500 20.500a7.500 7.500 0 0 1 15 0'),
  users(
    'M12.600 8.500a3.600 3.600 0 1 1-7.200 0a3.600 3.600 0 1 1 7.200 0zM2.500 20a6.500 6.500 0 0 1 13 0M15.500 5.200a3.600 3.600 0 0 1 0 6.600M18 14.400A6.500 6.500 0 0 1 21.500 20',
  ),
  sun(
    'M16 12a4 4 0 1 1-8 0a4 4 0 1 1 8 0zM12 2.500V5M12 19V21.500M2.500 12H5M19 12H21.500M5.300 5.300L7 7M17 17L18.700 18.700M18.700 5.300L17 7M7 17L5.300 18.700',
  ),
  moon('M20 14.300A8.300 8.300 0 0 1 9.700 4a8.300 8.300 0 1 0 10.300 10.300z'),
  auto('M20.500 12a8.500 8.500 0 1 1-17 0a8.500 8.500 0 1 1 17 0zM12 4V20'),
  copy('M8.500 8.500H20.500V20.500H8.500zM15.500 8.500V3.500H3.500V15.500H8.500'),
  restart('M4.700 12a7.300 7.300 0 1 0 2.300-5.300M4.500 3.500V8.300H9.300'),
  day('M4 6H20V20.500H4zM4 10.800H20M8.300 3V7.500M15.700 3V7.500'),
  cards('M4 4.500H11V11H4zM4 14H11V20.500H4zM14 4.500H21V20.500H14z'),
  tubes(
    'M4 3.500V17.500a2.500 2.500 0 0 0 5 0V3.500M9.500 3.500V17.500a2.500 2.500 0 0 0 5 0V3.500M15 3.500V17.500a2.500 2.500 0 0 0 5 0V3.500',
  ),
  rows('M4 6H20M4 12H20M4 18H20'),
  text('M4 6H20M4 12H20M4 18H13'),
  ticket('M12 3.500a8.500 8.500 0 1 0 0 17a8.500 8.500 0 1 0 0-17zM12 8.500V15.500M8.500 12H15.500'),
  steps('M4 6.500L6 8.500L9.500 4.500M4 17L6 19L9.500 15M13 7H20.500M13 17.500H20.500'),
  heart(
    'M12 20.300C5.300 15.700 3 12.300 3 8.900A4.800 4.800 0 0 1 12 6.500A4.800 4.800 0 0 1 21 8.900C21 12.300 18.700 15.700 12 20.300z',
    solid: true,
  ),
  clock('M20.500 12a8.500 8.500 0 1 1-17 0a8.500 8.500 0 1 1 17 0zM12 7V12.300L15.500 14.500');

  const Glyph(this.d, {this.solid = false});
  final String d;
  final bool solid;

  static final _paths = <Glyph, Path>{};
  Path get path => _paths.putIfAbsent(this, () => svgPath(d));
}

void paintGlyph(Canvas canvas, Glyph glyph, Color color, {double on = 0, double weight = 2.1}) {
  final fill = Paint()..color = color;
  RRect box(double l, double t, double r, double b, double round) =>
      RRect.fromLTRBR(l, t, r, b, Radius.circular(round));
  switch (glyph) {
    case Glyph.home:
      // The door opens.
      canvas.drawPath(svgHome..fillType = PathFillType.evenOdd, fill);
      final h = 4.6 + 2.4 * on, w = 1.9 + .5 * on;
      canvas.drawRRect(
        RRect.fromLTRBAndCorners(
          12 - w,
          21 - h,
          12 + w,
          21.2,
          topLeft: const Radius.circular(1.4),
          topRight: const Radius.circular(1.4),
        ),
        Paint()
          ..blendMode = BlendMode.dstOut
          ..color = const Color(0xFF000000),
      );
    case Glyph.board:
      // The columns change places.
      final rest = [16.0, 10.0, 6.0], up = [8.0, 16.0, 11.5];
      for (var i = 0; i < 3; i++) {
        final h = rest[i] + (up[i] - rest[i]) * on, x = 3.4 + i * 6.1;
        canvas.drawRRect(box(x, 4, x + 5, 4 + h, 1.7), fill);
      }
    case Glyph.chat:
      canvas.drawPath(_bubble, fill);
      // The dots hop one after the other.
      for (var i = 0; i < 3; i++) {
        final hop = sin(pi * (on * 1.6 - i * .3).clamp(0.0, 1.0));
        canvas.drawCircle(
          Offset(8.1 + i * 3.9, 11.6 - 2 * hop),
          1.35,
          Paint()
            ..blendMode = BlendMode.dstOut
            ..color = const Color(0xFF000000),
        );
      }
    case Glyph.calendar:
      // The page lifts and the day drops in.
      canvas.drawRRect(box(3.5, 4.8, 20.5, 20.8, 3.2), fill);
      for (final x in [8.2, 15.8]) {
        canvas.drawRRect(box(x - 1.1, 2.6 - .7 * on, x + 1.1, 7, 1.1), fill);
      }
      final cut = Paint()
        ..blendMode = BlendMode.dstOut
        ..color = const Color(0xFF000000);
      canvas
        ..drawRect(const Rect.fromLTRB(3.5, 9, 20.5, 10.6), cut)
        ..drawRRect(box(mix2(7, 13.2, on), 13.2, mix2(10.8, 17, on), 17, 1), cut);
    default:
      canvas.drawPath(
        glyph.path,
        glyph.solid
            ? fill
            : (Paint()
                ..color = color
                ..style = PaintingStyle.stroke
                ..strokeWidth = weight
                ..strokeJoin = StrokeJoin.miter
                ..strokeMiterLimit = 8),
      );
  }
}

double mix2(double a, double b, double t) => a + (b - a) * t;

final svgHome = svgPath(
  'M3.200 11.700a1.900 1.900 0 0 1 .65-1.430L10.700 4.200a2 2 0 0 1 2.600 0L20.150 10.270a1.900 1.900 0 0 1 .65 1.430V18.800a2.200 2.200 0 0 1-2.200 2.200H5.400a2.200 2.200 0 0 1-2.200-2.200z',
);
final _bubble = svgPath(
  'M12 3.600c5.200 0 9.300 3.500 9.300 8s-4.100 8-9.300 8c-1 0-2-.13-2.900-.37L4.300 21.200c-.7.27-1.400-.4-1.150-1.100L4.500 16.200A7.400 7.400 0 0 1 2.700 11.600c0-4.500 4.100-8 9.300-8z',
);

class AppIcon extends StatelessWidget {
  const AppIcon(this.glyph, {super.key, this.size = 22, required this.color, this.on = 0, this.weight = 2.1});
  final Glyph glyph;
  final double size, weight;
  final Color color;

  /// 0 to 1: how far the icon of a place has turned to its picked shape.
  final double on;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _IconPainter(glyph, color, on, weight));
}

class _IconPainter extends CustomPainter {
  _IconPainter(this.glyph, this.color, this.on, this.weight);
  final Glyph glyph;
  final Color color;
  final double on, weight;

  @override
  void paint(Canvas canvas, Size size) {
    // The solid ones cut holes, which needs a layer of its own.
    final cuts = glyph.index < 4;
    if (cuts) canvas.saveLayer(Offset.zero & size, Paint());
    canvas
      ..save()
      ..scale(size.width / 24);
    paintGlyph(canvas, glyph, color, on: on, weight: weight);
    canvas.restore();
    if (cuts) canvas.restore();
  }

  @override
  bool shouldRepaint(_IconPainter old) =>
      old.glyph != glyph || old.color != color || old.on != on || old.weight != weight;
}

/// Four bars: how urgent something is.
class Bars extends StatelessWidget {
  const Bars(this.level, {super.key, this.size = 18, required this.on, required this.off});

  /// 1 to 4.
  final double level;
  final double size;
  final Color on, off;

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _BarsPainter(level, on, off));
}

class _BarsPainter extends CustomPainter {
  _BarsPainter(this.level, this.on, this.off);
  final double level;
  final Color on, off;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 18);
    for (var i = 0; i < 4; i++) {
      final h = 5.0 + i * 3.6, k = (level - i).clamp(0.0, 1.0);
      canvas.drawRRect(
        RRect.fromLTRBR(.8 + i * 4.3, 16.6 - h, 4.1 + i * 4.3, 16.6, const Radius.circular(1)),
        Paint()..color = Color.lerp(off, on, k)!,
      );
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) => old.level != level || old.on != on || old.off != off;
}
