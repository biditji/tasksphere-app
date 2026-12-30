import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../data/models.dart';
import '../look/ball.dart';
import '../look/feel.dart';
import '../look/icons.dart';
import '../look/spring.dart';
import '../scope.dart';
import '../theme.dart';
import 'hand.dart';

/// Where everything in the bar is, for a screen of this size.
@immutable
class DockSpots {
  DockSpots(this.size, double safe) : bottom = size.height - max(16, safe + 8);

  static const high = 62.0, side = 16.0, gap = 10.0, pad = 6.0;
  final Size size;
  final double bottom;

  late final tab = min(66.0, (size.width - 2 * side - high - gap - 2 * pad) / 4);
  late final left = (size.width - 4 * tab - 2 * pad - gap - high) / 2;
  double get top => bottom - high;

  /// The bar, the ball in the corner, the plus, and the cloth with the pockets.
  Rect get open => Rect.fromLTRB(left, top, left + 4 * tab + 2 * pad, bottom);
  Rect get ball => Rect.fromLTRB(size.width - side - high, top, size.width - side, bottom);
  Rect get plus => Rect.fromLTWH(open.right + gap, top, high, high);
  late final cloth = () {
    final w = min(size.width - 2 * side, 460.0);
    return Rect.fromLTWH((size.width - w) / 2, bottom - 92, w, 92);
  }();
  Rect pocket(int i) {
    final w = (cloth.width - 14) / Stage.values.length, r = min(21.0, w / 2 - 3.5);
    return Rect.fromCircle(center: Offset(cloth.left + 7 + (i + .5) * w, cloth.top + 38), radius: r);
  }
}

/// The bar at the bottom. While you scroll it rolls up into a ball in the corner; when a
/// ticket is held it turns into a table with seven pockets, one for every stage.
class Dock extends StatefulWidget {
  const Dock({super.key, required this.onNew, this.from});

  /// Something new, growing out of this place.
  final void Function(Rect from) onNew;

  /// Where the logo is when the app starts. It falls from there and opens into the bar.
  final Rect? from;

  @override
  State<Dock> createState() => DockState();
}

class DockState extends State<Dock> with TickerProviderStateMixin {
  late final Nav _nav = context.app.nav;

  /// The left and the right edge: 0 rolled up, 1 open. They run on different springs,
  /// so the bar stretches towards where it goes and then catches up.
  late final _left = SpringValue(this, 1), _right = SpringValue(this, 1);

  /// Which place the white disc is at.
  late final _at = SpringValue(this, _nav.place.value.index.toDouble());
  late final _cloth = SpringValue(this, 0);
  late final _push = SpringValue(this, 0, spring: Springs.snap), _plus = SpringValue(this, 0, spring: Springs.snap);
  late final _born = SpringValue(this, _starts ? 0 : 1);
  late final _fall = AnimationController(vsync: this, duration: const Duration(milliseconds: 960));
  late final _hover = [for (final _ in Stage.values) SpringValue(this, 0, spring: Springs.pop)];
  late final _all = Listenable.merge([_left, _right, _at, _cloth, _push, _plus, _born, _fall, ..._hover]);

  DockSpots _spots = DockSpots(const Size(400, 800), 0);
  bool _open = true, _sliding = false;
  int? _near;
  double _sum = 0;
  int _turns = 2;
  Timer? _later;

  bool get _starts => widget.from != null && !Springs.still;
  bool get isOpen => _open;

  /// The black shape on the screen right now.
  Rect get rect {
    final s = _spots;
    var r = Rect.fromLTRB(
      mix(s.ball.left, s.open.left, _left.value),
      s.top,
      mix(s.ball.right, s.open.right, _right.value),
      s.bottom,
    );
    if (r.width < DockSpots.high) r = Rect.fromLTWH(r.right - DockSpots.high, s.top, DockSpots.high, DockSpots.high);
    if (_born.value < 1) {
      final middle = Rect.fromCircle(center: Offset(s.size.width / 2, s.bottom - 31), radius: 31);
      r = Rect.lerp(middle, r, _born.value)!;
    }
    return _cloth.value == 0 ? r : Rect.lerp(r, s.cloth, _cloth.value)!;
  }

  Rect? _where() => mounted ? rect : null;

  Rect get plusRect => _spots.plus;
  Rect pocketRect(Stage stage) => _spots.pocket(stage.index);

  @override
  void initState() {
    super.initState();
    _nav.place.addListener(_placed);
    _nav.bars.add(_where);
    _nav.hand
      ..addListener(_handed)
      ..pocketAt = _pocketAt;
    if (_starts) {
      _at.jump(-1);
      var knocks = 0;
      _fall
        ..addListener(() {
          if (knocks == 0 && _fall.value > _down || knocks == 1 && _fall.value > _again) {
            knocks++;
            Feel.tick();
          }
        })
        ..forward().whenComplete(() {
          if (!mounted) return;
          _born.to(1);
          _at.to(_nav.place.value.index.toDouble());
        });
    }
    _all.addListener(_tell);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final media = MediaQuery.of(context);
    _spots = DockSpots(media.size, media.viewPadding.bottom);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _tell();
    });
  }

  @override
  void dispose() {
    _later?.cancel();
    _nav.place.removeListener(_placed);
    _nav.bars.remove(_where);
    _nav.hand
      ..removeListener(_handed)
      ..pocketAt = null;
    // Not now: whoever listens cannot be rebuilt while the page is taken apart.
    WidgetsBinding.instance.addPostFrameCallback((_) => _nav.slots.remove(this));
    _fall.dispose();
    for (final v in [_left, _right, _at, _cloth, _push, _plus, _born, ..._hover]) {
      v.dispose();
    }
    super.dispose();
  }

  /// Tells messages and calls how much room there is next to the bar.
  void _tell() {
    if (!mounted) return;
    final s = _spots, k = _left.value.clamp(0.0, 1.0), h = s.size.height;
    final up = mix(h - s.bottom + 4, h - s.top + 10, k);
    _nav.slots.put(this, (
      up: mix(up, h - s.cloth.top + 10, _cloth.value.clamp(0, 1)),
      right: (DockSpots.high + 10) * (1 - k) * (1 - _cloth.value.clamp(0, 1)),
      calls: true,
    ));
  }

  void _placed() {
    open();
    _at.to(_nav.place.value.index.toDouble());
  }

  // ---------- rolling up ----------

  void tuck() {
    if (!_open || _nav.hand.holds || _sliding || _born.value < .5) return;
    _open = false;
    if (!_left.moving) {
      final from = _spots.open.left + DockSpots.pad + (_at.target + .5) * _spots.tab;
      _turns = max(1, ((_spots.ball.center.dx - from) / (2 * pi * 31)).round());
    }
    _left.to(0, spring: _heavy);
    _right.to(0, spring: _light);
    setState(() {});
  }

  void open() {
    _sum = 0;
    if (_open) return;
    _open = true;
    _left.to(1, spring: _quick);
    _right.to(1, spring: _heavy);
    setState(() {});
  }

  static final _heavy = SpringDescription.withDampingRatio(mass: 1, stiffness: 210, ratio: .82);
  static final _quick = SpringDescription.withDampingRatio(mass: 1, stiffness: 330, ratio: .74);
  static final _light = SpringDescription.withDampingRatio(mass: 1, stiffness: 520, ratio: .7);

  /// A page was scrolled. Down rolls the bar up, up brings it back.
  void scrolled(double by, ScrollMetrics page) {
    if (page.axis != Axis.vertical || by == 0) return;
    if (page.pixels <= 24) return open();
    if (page.outOfRange) return;
    _sum = by.sign == _sum.sign ? _sum + by : by;
    if (_sum > 26 && page.pixels > 40) {
      tuck();
    } else if (_sum < -26) {
      open();
    }
  }

  // ---------- fingers ----------

  int _tabAt(double x) => ((x - _spots.open.left - DockSpots.pad) ~/ _spots.tab).clamp(0, 3);

  void _tapped(Offset at) {
    _push.to(0, spring: Springs.pop);
    if (!_open) {
      Feel.tick();
      return open();
    }
    final i = _tabAt(at.dx);
    if (i != _nav.place.value.index) Feel.tick();
    _nav.go(Place.values[i]);
  }

  /// A finger slides along the bar and takes the disc with it.
  void _slide(double x) {
    if (!_sliding) {
      _sliding = true;
      _near = _nav.place.value.index;
      if (!_open) {
        Feel.grab();
        open();
      }
    }
    final i = ((x - _spots.open.left - DockSpots.pad) / _spots.tab - .5).clamp(0.0, 3.0);
    _at.to(i, spring: Springs.snap);
    if (i.round() != _near) {
      _near = i.round();
      Feel.tick();
    }
  }

  void _slid() {
    if (!_sliding) return;
    _sliding = false;
    _push.to(0, spring: Springs.pop);
    final to = Place.values[_near!];
    if (to == _nav.place.value) {
      _at.to(_near!.toDouble());
    } else {
      _nav.go(to);
    }
  }

  // ---------- pockets ----------

  Stage? _pocketAt(Offset at) {
    if (!_spots.cloth.inflate(14).contains(at)) return null;
    final w = (_spots.cloth.width - 14) / Stage.values.length;
    return Stage.values[((at.dx - _spots.cloth.left - 7) ~/ w).clamp(0, Stage.values.length - 1)];
  }

  void _handed() {
    final hand = _nav.hand;
    for (final s in Stage.values) {
      _hover[s.index].to(hand.holds && s == hand.over ? 1 : 0);
    }
    if (hand.holds && hand.pockets) {
      _later?.cancel();
      _cloth.to(1);
    } else if (_later?.isActive != true) {
      _cloth.to(0);
    }
  }

  /// A ball fell in: the pocket jumps, and stays a moment before the bar comes back.
  void swallowed(Stage stage) {
    _hover[stage.index].to(0, speed: 9);
    _later = Timer(Duration(milliseconds: Springs.still ? 0 : 300), () {
      if (mounted) _cloth.to(0);
    });
  }

  void _pullNew(DragStartDetails d) {
    final place = _nav.place.value, meeting = place == Place.calendar;
    _plus.to(0, spring: Springs.pop);
    _nav.hand.grab(
      context.app.store.nextId,
      d.globalPosition,
      from: _spots.plus,
      back: (_, _) => _spots.plus,
      fresh: true,
      pockets: !meeting,
      zone: _nav.zone,
      card: meeting ? const _NewMeeting() : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c, news = context.store.unreadTotal;
    return AnimatedBuilder(
      animation: Listenable.merge([_all, _nav.place]),
      builder: (context, _) {
        final s = _spots, r = rect, busy = _cloth.value > .3 || _born.value < .7;
        final plus = part(_right.value, .35, 1) * part(_born.value, .4, 1) * (1 - _cloth.value.clamp(0, 1));
        return Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(child: CustomPaint(painter: _DockPainter(this, c, news, _nav.hand))),
            ),
            if (plus > .5 && !busy)
              Positioned.fromRect(
                rect: s.plus,
                child: Semantics(
                  button: true,
                  label: _nav.place.value == Place.calendar ? 'New meeting' : 'New ticket',
                  onTap: () => widget.onNew(s.plus),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    excludeFromSemantics: true,
                    onTapDown: (_) => _plus.to(1),
                    onTapCancel: () => _plus.to(0, spring: Springs.pop),
                    onTapUp: (_) {
                      _plus.to(0, spring: Springs.pop);
                      Feel.tick();
                      widget.onNew(s.plus);
                    },
                    onPanStart: _pullNew,
                  ),
                ),
              ),
            if (!busy)
              Positioned.fromRect(
                rect: r,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  excludeFromSemantics: true,
                  onTapDown: (d) {
                    _near = _open ? _tabAt(d.globalPosition.dx) : null;
                    _push.to(1);
                  },
                  onTapCancel: () => _push.to(0, spring: Springs.pop),
                  onTapUp: (d) => _tapped(d.globalPosition),
                  onHorizontalDragStart: (d) => _slide(d.globalPosition.dx),
                  onHorizontalDragUpdate: (d) => _slide(d.globalPosition.dx),
                  onHorizontalDragEnd: (_) => _slid(),
                  onHorizontalDragCancel: _slid,
                  onLongPressStart: (d) => _slide(d.globalPosition.dx),
                  onLongPressMoveUpdate: (d) => _slide(d.globalPosition.dx),
                  onLongPressEnd: (_) => _slid(),
                  child: _open
                      ? Padding(
                          padding: const EdgeInsets.symmetric(horizontal: DockSpots.pad),
                          child: Row(
                            children: [
                              for (final p in Place.values)
                                Expanded(
                                  child: Semantics(
                                    container: true,
                                    button: true,
                                    selected: p == _nav.place.value,
                                    label: p == Place.chat && news > 0 ? '${p.label}, $news unread' : p.label,
                                    onTap: () => _nav.go(p),
                                    child: const SizedBox.expand(),
                                  ),
                                ),
                            ],
                          ),
                        )
                      : Semantics(
                          container: true,
                          button: true,
                          label: 'Show the menu',
                          onTap: open,
                          child: const SizedBox.expand(),
                        ),
                ),
              ),
          ],
        );
      },
    );
  }

  /// When the ball touches the floor for the first and the second time.
  static const _down = .46, _again = .78;

  /// How high the falling ball still is: 1 at the start, 0 on the floor.
  static double _height(double t) {
    double hop(double from, double to, double high) {
      final u = (t - from) / (to - from);
      return high * 4 * u * (1 - u);
    }

    return t < _down
        ? 1 - pow(t / _down, 2).toDouble()
        : t < _again
        ? hop(_down, _again, .12)
        : t < .95
        ? hop(_again, .95, .03)
        : 0;
  }
}

/// What a finger holds when it pulls a new meeting out of the plus.
class _NewMeeting extends StatelessWidget {
  const _NewMeeting();

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.none,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: ShapeDecoration(
        color: context.c.bar,
        shape: const RoundedSuperellipseBorder(borderRadius: BorderRadius.all(Radius.circular(16))),
      ),
      child: Text('New meeting', style: context.c.text(15, 650, color: context.c.barInk)),
    ),
  );
}

final _labels = <(String, double, int), TextPainter>{};
TextPainter _label(String text, double size, int weight, double wide) => _labels.putIfAbsent(
  (text, size, weight),
  () => TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        fontFamily: 'Mona',
        fontSize: size,
        height: 1.1,
        color: const Color(0xFFFFFFFF),
        fontVariations: [FontVariation('wght', weight.toDouble()), FontVariation('wdth', wide)],
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout(),
);

class _DockPainter extends CustomPainter {
  _DockPainter(this.d, this.c, this.news, this.hand) : super(repaint: d._all);
  final DockState d;
  final Palette c;
  final int news;
  final Hand hand;

  static void _icon(
    Canvas canvas,
    Glyph glyph,
    Offset at,
    double size,
    Color color, {
    double on = 0,
    double squeeze = 1,
  }) {
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..scale(size / 24 * squeeze, size / 24)
      ..translate(-12, -12)
      ..saveLayer(const Rect.fromLTRB(-2, -2, 26, 26), Paint());
    paintGlyph(canvas, glyph, color, on: on);
    canvas
      ..restore()
      ..restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final s = d._spots, from = d.widget.from;
    if (d._starts && !d._fall.isCompleted) {
      final up = DockState._height(d._fall.value), t = (1 - up).clamp(0.0, 1.0);
      final r = mix(from!.width / 2, 31, part(t, 0, 1)), floor = s.bottom - 31;
      paintBall(
        canvas,
        Offset(s.size.width / 2, mix(floor, from.center.dy, up)),
        r,
        BallSkin.logo,
        Turn.front,
        night: c.night,
      );
      return;
    }
    final k = min(d._left.value, d._born.value), cloth = d._cloth.value.clamp(0.0, 1.0), r = d.rect;
    final color = Color.lerp(c.bar, c.cloth, cloth)!;
    final shape = RRect.fromRectAndRadius(r, Radius.circular(mix(r.height / 2, 30, cloth)));
    void shadow(RRect of, double much) => canvas.drawRRect(
      of.shift(const Offset(0, 7)),
      Paint()
        ..color = c.shade.withValues(alpha: c.shade.a * much)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
    );

    // The plus lies behind the bar, so the bar can roll over it.
    final plus = part(d._right.value, .1, 1) * part(d._born.value, .35, 1) * (1 - cloth);
    if (plus > .02) {
      final at = Offset(mix(s.ball.center.dx, s.plus.center.dx, d._right.value), s.plus.center.dy);
      final pr = 31 * plus * (1 - .1 * d._plus.value);
      final round = RRect.fromRectAndRadius(Rect.fromCircle(center: at, radius: pr), Radius.circular(pr));
      shadow(round, plus);
      canvas.drawRRect(round, Paint()..color = c.bar);
      if (c.night) canvas.drawRRect(round.deflate(.5), _line(c.barLine));
      canvas
        ..save()
        ..translate(at.dx, at.dy)
        ..rotate(-pi / 2 * (1 - plus) + pi / 4 * d._plus.value);
      _icon(canvas, Glyph.plus, Offset.zero, 26 * plus, c.barInk);
      canvas.restore();
    }

    shadow(shape, 1);
    canvas.drawRRect(shape, Paint()..color = color);
    if (c.night) canvas.drawRRect(shape.deflate(.5), _line(c.barLine));

    if (cloth < .5) _tabs(canvas, r, k, 1 - cloth * 2);
    if (cloth > .05) _pockets(canvas, s, cloth);
  }

  static Paint _line(Color color) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1;

  void _tabs(Canvas canvas, Rect r, double k, double see) {
    final s = d._spots, at = d._at.value, y = r.center.dy, open = k.clamp(0.0, 1.05);
    double x(double i) => r.left + mix(31, DockSpots.pad + (max(0, i) + .5) * s.tab, open);
    canvas.saveLayer(r.inflate(6), Paint()..color = Color.fromRGBO(0, 0, 0, see));

    // The other places. They make room when the disc comes by and fade as the bar rolls up.
    for (final p in Place.values) {
      final far = (p.index - at).abs(), seen = part(far, .3, .85) * part(k, .45, .95);
      if (seen <= 0) continue;
      final push = d._near == p.index && !d._sliding ? d._push.value : 0;
      final place = Offset(x(p.index.toDouble()), y), icon = 24.0 * mix(.6, 1, part(k, .3, 1)) * (1 - .16 * push);
      _icon(canvas, p.glyph, place, icon, c.barInk.withValues(alpha: .78 * seen));
      if (p == Place.chat && news > 0) _badge(canvas, place + const Offset(11, -10), 8.5 * seen, c.bar);
    }

    // The white disc: a ball that shows the next place with every half turn.
    final settled = DockSpots.high / 2;
    final push = d._near == at.round() || !d._open ? d._push.value : 0;
    final disc = mix(20, s.tab < 58 ? 22 : 25, open) * (1 - .07 * push);
    final center = Offset(x(at), y);
    final gloss = part(k, .3, 0);
    if (gloss > 0) paintGloss(canvas, Offset(r.left + settled, y), settled, gloss);
    canvas
      ..save()
      ..translate(center.dx, center.dy)
      ..rotate(2 * pi * d._turns * (1 - open) * (d._born.value < 1 ? 0 : 1))
      ..drawCircle(Offset.zero, disc, Paint()..color = const Color(0xFFFAFAF7))
      ..clipRRect(RRect.fromRectAndRadius(Rect.fromCircle(center: Offset.zero, radius: disc), Radius.circular(disc)));
    final i = at.floor(), turn = (at - i) * pi, side = cos(turn), out = sin(turn) * disc * .84;
    final n = side >= 0 ? i : i + 1;
    if (side.abs() > .06) {
      final spot = Offset(side >= 0 ? out : -out, 0), icon = mix(19, 25, open);
      if (n < 0) {
        _icon(canvas, Glyph.check, spot, 24, const Color(0xFF131313), squeeze: side.abs());
      } else {
        _icon(
          canvas,
          Place.values[min(n, 3)].glyph,
          spot,
          icon,
          const Color(0xFF131313),
          on: part(side.abs(), .5, 1) * (d._sliding ? .4 : 1),
          squeeze: side.abs(),
        );
      }
    }
    canvas.restore();
    if (news > 0 && k < .5 && d._nav.place.value != Place.chat) {
      _badge(canvas, Offset(r.right - 9, r.top + 9), 9.5 * part(k, .4, 0), c.page);
    }
    canvas.restore();
  }

  void _badge(Canvas canvas, Offset at, double r, Color ring) {
    if (r <= 0) return;
    canvas
      ..drawCircle(at, r + 2, Paint()..color = ring)
      ..drawCircle(at, r, Paint()..color = const Color(0xFFE22B20));
    final words = _label('$news', 11, 760, 100), k = r / 8.5;
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..scale(k);
    words.paint(canvas, Offset(-words.width / 2, -words.height / 2));
    canvas.restore();
  }

  void _pockets(Canvas canvas, DockSpots s, double cloth) {
    final held = hand.holds && !hand.fresh ? d.context.app.store.ticket(hand.id!)?.stage : null;
    canvas.saveLayer(s.cloth.inflate(80), Paint()..color = Color.fromRGBO(0, 0, 0, part(cloth, .35, .9)));
    for (final stage in Stage.values) {
      final i = stage.index, spot = s.pocket(i), hover = d._hover[i].value;
      final r = spot.width / 2 * part(cloth, .2 + .06 * i, .6 + .06 * i) * (1 + .2 * hover), at = spot.center;
      canvas
        ..drawCircle(at, r + 2.5, Paint()..color = const Color(0x40000000))
        ..drawCircle(at, r, Paint()..color = const Color(0xFF03150D))
        ..drawArc(
          Rect.fromCircle(center: at, radius: r + 1),
          .35,
          pi - .7,
          false,
          Paint()
            ..color = const Color(0x47FFFFFF)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4,
        );
      if (stage == held) canvas.drawCircle(at, 3.2, Paint()..color = const Color(0x99FFFFFF));
      final words = _label(stage.label, 10.5, 600, 78), room = spot.width + 6, fit = min(1.0, room / words.width);
      canvas
        ..save()
        ..translate(at.dx, s.cloth.top + 74)
        ..scale(fit);
      words.paint(canvas, Offset(-words.width / 2, -words.height / 2));
      canvas.restore();
      if (hover > .05) {
        // Its name, large, above the bar.
        final big = _label(stage.label, 19, 760, 116), w = big.width + 30;
        final x = at.dx.clamp(s.cloth.left + w / 2, s.cloth.right - w / 2), y = s.cloth.top - 54;
        final tag = Rect.fromCenter(center: Offset(x, y + 10 * (1 - hover)), width: w, height: 40);
        canvas
          ..saveLayer(tag.inflate(8), Paint()..color = Color.fromRGBO(0, 0, 0, hover.clamp(0, 1)))
          ..drawRRect(RRect.fromRectAndRadius(tag, const Radius.circular(14)), Paint()..color = c.bar);
        big.paint(canvas, tag.center - Offset(big.width / 2, big.height / 2));
        canvas.restore();
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_DockPainter old) => old.c != c || old.news != news || old.d != d;
}
