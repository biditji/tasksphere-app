import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../data/models.dart';
import '../data/sample.dart';
import '../look/ball.dart';
import '../look/face.dart';
import '../look/feel.dart';
import '../look/grow.dart';
import '../look/icons.dart';
import '../look/spring.dart';
import '../scope.dart';
import '../theme.dart';
import 'due.dart';
import 'open.dart';
import 'ticket.dart';

/// What to know about a ticket at a glance, as a sentence: "Urgent, 1 day late".
List<(String, bool)> aboutTicket(Ticket t, DateTime today, {bool stage = true}) {
  final late = t.lateOn(today);
  return [
    if (t.hot) (t.priority.label, t.priority == Priority.urgent),
    if (t.due != null && !t.delivered) (late ? lateBy(t.due!, today) : 'due ${nearDay(t.due!, today)}', late),
    if (stage && t.stage != Stage.todo) (t.stage.label, false),
  ];
}

/// One ticket in a list. Roll its ball into the pocket on the right to deliver it, pull the
/// row to the left to give it a date, hold it to pick it up, tap it to open it.
class TicketRow extends StatefulWidget {
  const TicketRow(this.ticket, {super.key, this.leaves = false, this.stage = true});
  final Ticket ticket;

  /// Whether to say in which stage it is.
  final bool stage;

  /// The list does not show delivered tickets, so a delivered one has to go.
  final bool leaves;

  @override
  State<TicketRow> createState() => TicketRowState();
}

class TicketRowState extends State<TicketRow> with TickerProviderStateMixin {
  late final _x = SpringValue(this, 0, exact: .3);

  /// The pocket at the end: 0 closed, 1 open.
  late final _hole = SpringValue(this, 0, spring: Springs.pop);
  late final _sink = SpringValue(this, 0, spring: Springs.snap), _shut = SpringValue(this, 0, spring: Springs.fade);
  late final _press = SpringValue(this, 0, spring: Springs.snap);
  late final _all = Listenable.merge([_x, _hole, _sink, _shut, _press]);
  double _finger = 0, _wide = 400;
  bool _ready = false, _busy = false;

  static const _ballAt = 39.0, _r = 20.0, _due = 84.0;
  double get _enough => _wide * .36;

  Ticket get _t => widget.ticket;
  Stage get _to => !_t.delivered
      ? Stage.delivered
      : (_t.previous == null || _t.previous == Stage.delivered ? Stage.todo : _t.previous!);

  @override
  void dispose() {
    for (final v in [_x, _hole, _sink, _shut, _press]) {
      v.dispose();
    }
    super.dispose();
  }

  void _drag(double dx) {
    if (_busy) return;
    _finger += dx;
    // To the left it only gives way so far.
    final x = _finger >= 0 ? min(_finger, _wide - 2 * _ballAt) : -_due * 1.35 * (1 - exp(_finger / 120));
    _x.jump(x);
    final ready = _finger >= 0 ? _finger > _enough : x < -_due * .72;
    if (ready != _ready) {
      _ready = ready;
      ready ? Feel.ready() : Feel.unready();
    }
    _hole.to(
      _finger <= 0
          ? 0
          : ready
          ? 1
          : .42 * part(_finger, 30, _enough),
    );
  }

  Future<void> _dragged(double speed) async {
    if (_busy) return;
    final go = _ready, right = _finger > 0;
    _finger = 0;
    _ready = false;
    if (go && right && speed > -300) return _deliver(speed);
    _hole.to(0, spring: Springs.snap);
    _x.to(0, speed: speed);
    if (go && !right) {
      Feel.tick();
      await askDue(context, _t, from: whereIs(context));
    }
  }

  /// The ball rolls into the pocket, the row closes, and the list closes up behind it.
  Future<void> _deliver([double speed = 900]) async {
    if (_busy) return;
    _busy = true;
    final store = context.app.store, id = _t.id, to = _to;
    _hole.to(1);
    _x.to(_wide - 2 * _ballAt, speed: max(speed, 500), spring: SpringDescriptionX.roll);
    while (mounted && _x.moving && _x.value < _wide - 2 * _ballAt - 5) {
      await Future<void>.delayed(const Duration(milliseconds: 8));
    }
    if (!mounted) return store.moveTo(id, to);
    Feel.done();
    _sink.to(1);
    await _pause(170);
    if (mounted && widget.leaves) {
      _shut.to(1);
      await _pause(110);
    }
    store.moveTo(id, to);
    if (!mounted) return;
    await _pause(widget.leaves ? 0 : 160);
    if (!mounted) return;
    _busy = false;
    _hole.to(0);
    _sink.jump(0);
    _shut.jump(0);
    _x.jump(0);
  }

  Future<void> _pause(int ms) => Future<void>.delayed(Duration(milliseconds: Springs.still ? 0 : ms));

  /// Where the ball is on the screen.
  Rect? _ball() {
    final r = screenRect(mounted ? context : null);
    return r == null ? null : Rect.fromCircle(center: Offset(r.left + _ballAt, r.center.dy), radius: _r);
  }

  void open() => openTicket(
    context,
    _t.id,
    from: Origin(() => screenRect(mounted ? context : null), flier: ballFlier(_t.id, _ball)),
  );

  void _grab(LongPressStartDetails d) {
    final from = _ball();
    if (from == null) return;
    _press.to(0);
    final nav = context.app.nav;
    nav.hand.grab(_t.id, d.globalPosition, from: from, back: (_, _) => _ball(), zone: nav.zone);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c, t = _t, app = context.app, today = app.clock.today;
    final about = aboutTicket(t, today, stage: widget.stage),
        others = [
          for (final w in t.who)
            if (w != me) w,
        ];
    final text = Padding(
      padding: EdgeInsets.fromLTRB(2 * _ballAt - 4, 12, 20, 13),
      child: Row(
        spacing: 12,
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 3,
              children: [
                Text(
                  t.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: c.text(17, 580, color: t.delivered ? c.ink3 : c.ink, height: 1.25),
                ),
                if (about.isNotEmpty)
                  Text.rich(
                    TextSpan(
                      children: [
                        for (final (i, (words, red)) in about.indexed)
                          TextSpan(
                            text: '${i == 0 ? capital(words) : words}${i == about.length - 1 ? '' : ', '}',
                            style: red ? c.text(14, 640, color: c.red, height: 1.35) : null,
                          ),
                      ],
                    ),
                    style: c.text(14, 450, color: c.ink2, height: 1.35),
                  ),
              ],
            ),
          ),
          if (others.isNotEmpty) Faces(others, size: 28, ring: c.page),
        ],
      ),
    );
    return Semantics(
      container: true,
      button: true,
      label: '${t.code}, ${t.title}. ${capital(about.map((a) => a.$1).join(', '))}',
      onTap: open,
      customSemanticsActions: {
        CustomSemanticsAction(label: t.delivered ? 'Bring back' : 'Deliver'): _deliver,
        const CustomSemanticsAction(label: 'Change the due date'): () => askDue(context, t, from: whereIs(context)),
        if (t.stage.next case final next?)
          CustomSemanticsAction(label: 'Move to ${next.label}'): () => app.store.moveTo(t.id, next),
      },
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTapDown: (_) => _press.to(1),
        onTapUp: (_) => _press.to(0, spring: Springs.pop),
        onTapCancel: () => _press.to(0, spring: Springs.pop),
        onTap: open,
        onLongPressStart: _grab,
        onHorizontalDragStart: (_) => _press.to(0),
        onHorizontalDragUpdate: (d) => _drag(d.delta.dx),
        onHorizontalDragEnd: (d) => _dragged(d.primaryVelocity ?? 0),
        onHorizontalDragCancel: () => _dragged(0),
        child: LayoutBuilder(
          builder: (context, room) {
            _wide = room.maxWidth;
            return ListenableBuilder(
              listenable: app.nav.hand,
              builder: (context, child) {
                final held = app.nav.hand.id == t.id && !app.nav.hand.fresh;
                return AnimatedBuilder(
                  animation: _all,
                  child: child,
                  builder: (context, child) {
                    final x = _x.value, left = min(0.0, x), swiping = x != 0 || _sink.value > 0;
                    return ClipRect(
                      clipBehavior: swiping ? Clip.hardEdge : Clip.none,
                      child: CustomPaint(
                        painter: _press.value > .01 && !swiping ? _Washed(c.wash, _press.value) : null,
                        foregroundPainter: _RowPainter(
                          id: t.id,
                          x: x,
                          hole: _hole.value,
                          sink: _sink.value,
                          shut: _shut.value,
                          give: _press.value,
                          back: t.delivered,
                          held: held,
                          c: c,
                        ),
                        child: Stack(
                          children: [
                            if (left < 0)
                              Positioned.fill(
                                child: Align(
                                  alignment: Alignment.centerRight,
                                  child: SizedBox(
                                    width: -left,
                                    height: double.infinity,
                                    child: ColoredBox(
                                      color: Color.lerp(c.wash, c.ink, _ready ? 1 : 0)!,
                                      child: OverflowBox(
                                        maxWidth: 120,
                                        child: Center(
                                          child: Opacity(
                                            opacity: part(-left, 26, 60),
                                            child: AppIcon(
                                              Glyph.day,
                                              size: 25 + 3 * part(-left, 50, 80),
                                              color: _ready ? c.page : c.ink2,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            Transform.translate(
                              offset: Offset(left, 0),
                              child: Opacity(opacity: held ? .35 : 1, child: child),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 66),
                child: Align(alignment: Alignment.centerLeft, heightFactor: 1, child: text),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// A heavy ball that rolls away and does not swing back.
abstract final class SpringDescriptionX {
  static final roll = SpringDescription.withDampingRatio(mass: 1, stiffness: 260, ratio: 1);
}

class _Washed extends CustomPainter {
  _Washed(this.color, this.v);
  final Color color;
  final double v;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawRSuperellipse(
    RSuperellipse.fromRectAndRadius(Rect.fromLTRB(8, 2, size.width - 8, size.height - 2), const Radius.circular(20)),
    Paint()..color = color.withValues(alpha: v.clamp(0, 1)),
  );

  @override
  bool shouldRepaint(_Washed old) => old.v != v;
}

/// The ball of a row, the cloth it unrolls behind itself, and the pocket it falls into.
class _RowPainter extends CustomPainter {
  _RowPainter({
    required this.id,
    required this.x,
    required this.hole,
    required this.sink,
    required this.shut,
    required this.give,
    required this.back,
    required this.held,
    required this.c,
  });

  final int id;
  final double x, hole, sink, shut, give;
  final bool back, held;
  final Palette c;

  static const _at = TicketRowState._ballAt, _r = TicketRowState._r;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2, ball = _at + x, end = size.width - _at;
    if (x > 0) {
      final close = shut.clamp(0.0, 1.0);
      if (close > 0) {
        // The strip closes like a mouth, and the list with it.
        canvas
          ..drawRect(Offset.zero & size, Paint()..color = c.page)
          ..clipRect(Rect.fromLTRB(0, y * close, size.width, size.height - y * close));
      }
      final edge = mix(ball, size.width, part(sink, 0, .5));
      canvas.drawRect(Rect.fromLTRB(0, 0, edge, size.height), Paint()..color = back ? c.ink : c.cloth);
      if (x > 60) {
        final words = TextPainter(
          text: TextSpan(
            text: back ? 'Bring back' : 'Deliver',
            style: c.title(20, color: back ? c.page : const Color(0xFFFFFFFF)),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        canvas
          ..save()
          ..clipRect(Rect.fromLTRB(0, 0, max(0, ball - _r - 6), size.height));
        words.paint(canvas, Offset(20, y - words.height / 2));
        canvas.restore();
        words.dispose();
      }
      if (hole > .02) {
        final r = 25 * hole;
        canvas
          ..drawCircle(Offset(end, y), r + 3, Paint()..color = const Color(0x33000000))
          ..drawCircle(Offset(end, y), r, Paint()..color = back ? const Color(0xFF3A3A3A) : const Color(0xFF03150D));
      }
    }
    if (held) {
      canvas.drawCircle(
        Offset(_at, y),
        _r - 1,
        Paint()
          ..color = c.wash2
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
      return;
    }
    final deep = sink.clamp(0.0, 1.0), r = _r * mix(1, .6, deep) * (1 - .08 * give);
    if (deep >= .98) return;
    paintBall(
      canvas,
      Offset(ball, y),
      r,
      BallSkin.of(id),
      x >= 0 ? Turn.front.roll(x / _r).nod(deep * 1.1) : Turn.front,
      night: c.night,
    );
    if (deep > 0) canvas.drawCircle(Offset(ball, y), r + .5, Paint()..color = Color.fromRGBO(3, 21, 13, deep));
  }

  @override
  bool shouldRepaint(_RowPainter old) =>
      old.x != x ||
      old.hole != hole ||
      old.sink != sink ||
      old.shut != shut ||
      old.give != give ||
      old.held != held ||
      old.back != back ||
      old.id != id ||
      old.c != c;
}
