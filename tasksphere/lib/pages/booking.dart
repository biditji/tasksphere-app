import 'dart:math';

import 'package:flutter/material.dart';

import '../data/dates.dart';
import '../data/models.dart';
import '../data/sample.dart';
import '../look/feel.dart';
import '../look/fields.dart';
import '../look/grow.dart';
import '../look/icons.dart';
import '../look/month.dart';
import '../look/press.dart';
import '../look/spring.dart';
import '../scope.dart';
import '../theme.dart';

/// Books a meeting. Without a time it takes the next free half hour.
void newMeeting(
  BuildContext context, {
  Rect? from,
  DateTime? day,
  double? start,
  double length = .5,
  String title = '',
  List<String> who = const ['AM'],
  Color? color,
}) {
  final app = context.app, now = app.clock.now, c = context.c;
  final on = day ?? (app.nav.place.value == Place.calendar ? app.nav.day.value : focusDay(now));
  var at = start ?? (sameDay(on, now) ? max(opens, (hourOf(now) * 4).ceil() / 4) : opens + 1);
  if (start == null) {
    while (at + length < shuts && app.store.clashes(on, at, at + length).isNotEmpty) {
      at += .25;
    }
  }
  grow<void>(
    context,
    (_) => _Booking(day: on, start: at, length: length, title: title, who: who),
    tray: true,
    label: 'New meeting',
    from: from == null
        ? null
        : Origin(
            () => from,
            radius: min(from.width, from.height) / 2,
            color: color ?? (from.width < 70 ? c.bar : c.wash),
          ),
  );
}

String lengthText(double l) => l < 1
    ? '${(l * 60).round()} min'
    : l == l.roundToDouble()
    ? '${l.round()} h'
    : '${l.floor()} h ${((l - l.floor()) * 60).round()} min';

class _Booking extends StatefulWidget {
  const _Booking({
    required this.day,
    required this.start,
    required this.length,
    required this.title,
    required this.who,
  });
  final DateTime day;
  final double start, length;
  final String title;
  final List<String> who;

  @override
  State<_Booking> createState() => _BookingState();
}

class _BookingState extends State<_Booking> {
  late final _title = TextEditingController(text: widget.title);
  late DateTime _day = _workday(dayOf(widget.day));
  late double _start = widget.start, _length = widget.length;
  late List<String> _who = [
    for (final w in widget.who)
      if (w != me) w,
  ];

  static DateTime _workday(DateTime d) => isWorkday(d) ? d : nextWorkday(d);

  @override
  void initState() {
    super.initState();
    _fit();
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  double get _first {
    final now = context.app.clock.now;
    return sameDay(_day, now) ? max(opens, (hourOf(now) * 4).ceil() / 4) : opens;
  }

  /// Keeps the time inside the working day after something changed.
  void _fit() {
    _length = min(_length, shuts - opens);
    _start = _start.clamp(min(_first, shuts - .25), shuts - .25);
    _length = min(_length, shuts - _start);
  }

  void _book() {
    Feel.done();
    final store = context.app.store, nav = context.app.nav, title = _title.text.trim();
    final meeting = Meeting(
      id: 'm${DateTime.now().microsecondsSinceEpoch}',
      title: title.isEmpty ? 'Meeting' : title,
      day: _day,
      start: _start,
      length: _length,
      who: [me, ..._who],
    );
    Navigator.of(context).pop();
    if (nav.place.value == Place.calendar) nav.day.value = _day;
    store.book(meeting);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c, end = _start + _length, today = context.app.clock.today, store = context.store;
    final clash = store.clashes(_day, _start, end);
    final days = <DateTime>[];
    for (var d = focusDay(context.app.clock.now); days.length < 12; d = nextWorkday(d)) {
      days.add(d);
    }
    final far = !days.any((d) => sameDay(d, _day));
    final names = _who.map((w) => people[w]!.first).toList();
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 8, 0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 9, bottom: 8),
                  child: Semantics(
                    label: 'Title of the meeting',
                    child: TextField(
                      controller: _title,
                      maxLines: 2,
                      minLines: 1,
                      keyboardType: TextInputType.text,
                      textInputAction: TextInputAction.done,
                      textCapitalization: TextCapitalization.sentences,
                      style: c.title(24, weight: 700, height: 1.22, wide: 108),
                      decoration: InputDecoration.collapsed(
                        hintText: 'What is it about?',
                        hintStyle: c.title(24, weight: 700, height: 1.22, color: c.ink3, wide: 108),
                      ),
                    ),
                  ),
                ),
              ),
              IconBtn(Glyph.close, label: 'Close', icon: 21, onTap: () => Navigator.of(context).pop()),
            ],
          ),
        ),
        // The days, side by side.
        SizedBox(
          height: 48 * context.big.clamp(1, 1.25),
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              for (final d in days)
                _DayWord(
                  daysBetween(today, d) == 0
                      ? 'Today'
                      : daysBetween(today, d) == 1
                      ? 'Tomorrow'
                      : '${weekdays[d.weekday - 1].substring(0, 3)} ${d.day}',
                  label: longDate(d),
                  on: sameDay(d, _day),
                  onTap: () => setState(() {
                    _day = d;
                    _fit();
                  }),
                ),
              _DayWord(
                far ? '${weekdays[_day.weekday - 1].substring(0, 3)} ${shortDate(_day)}' : 'Later',
                label: 'Another day',
                on: far,
                onTap: () async {
                  final d = await askDate(
                    context,
                    label: 'Day',
                    value: _day,
                    from: focusDay(context.app.clock.now),
                    workdays: true,
                  );
                  if (d != null) {
                    setState(() {
                      _day = d;
                      _fit();
                    });
                  }
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        // The time in large digits, and the ruler that sets it.
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.bottomLeft,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      RollText(hourText(_start), style: c.title(46, height: 1.05)),
                      Padding(
                        padding: const EdgeInsets.only(left: 10, right: 12, bottom: 5),
                        child: Row(
                          children: [
                            Text('to ', style: c.text(18, 500, color: c.ink2)),
                            RollText(hourText(end), style: c.text(18, 660)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Text(lengthText(_length), style: c.text(18, 500, color: c.ink2)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        TimeRuler(
          start: _start,
          length: _length,
          first: min(_first, shuts - .25),
          busy: [for (final m in store.meetingsOn(_day)) (m.start, m.end)],
          onChanged: (start, length) => setState(() {
            _start = start;
            _length = length;
          }),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
          child: FacePick(
            from: const ['AM', 'RJ', 'KV', 'NS'],
            picked: _who,
            onToggle: (w) => setState(() => _who = _who.contains(w) ? ([..._who]..remove(w)) : [..._who, w]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
          child: Semantics(
            liveRegion: true,
            child: Text(
              clash.isNotEmpty
                  ? 'Clashes with ${clash.map((m) => '${m.title}, ${span(m.start, m.end)}').join(' and ')}'
                  : names.isEmpty
                  ? 'You are free then.'
                  : names.length == 1
                  ? 'You and ${names.first} are free then.'
                  : 'All ${names.length + 1} of you are free then.',
              style: c.text(16, 560, color: clash.isEmpty ? c.good : c.red, height: 1.35),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Btn(clash.isEmpty ? 'Book it' : 'Book it anyway', onTap: _book),
        ),
      ],
    );
  }
}

class _DayWord extends StatelessWidget {
  const _DayWord(this.text, {required this.label, required this.on, required this.onTap});
  final String text, label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Press(
      label: label,
      picked: on,
      onTap: () {
        Feel.tick();
        onTap();
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9),
        child: Center(
          child: Sprung(
            value: on ? 1 : 0,
            spring: Springs.snap,
            builder: (_, v, _) => Text(
              text,
              style: c.text(17.5, 660, color: Color.lerp(c.ink3, c.ink, v.clamp(0, 1)), wide: 100 + 8 * v.clamp(0, 1)),
            ),
          ),
        ),
      ),
    );
  }
}

/// A ruler of the working day. Drag it and the time runs under the mark in the middle;
/// pull the right edge of the block to make the meeting longer.
class TimeRuler extends StatefulWidget {
  const TimeRuler({
    super.key,
    required this.start,
    required this.length,
    required this.first,
    required this.busy,
    required this.onChanged,
  });

  final double start, length, first;

  /// What is already there on this day: from, to.
  final List<(double, double)> busy;
  final void Function(double start, double length) onChanged;

  @override
  State<TimeRuler> createState() => _TimeRulerState();
}

class _TimeRulerState extends State<TimeRuler> with TickerProviderStateMixin {
  static const _hour = 92.0;

  /// The time at the left edge of the block, and the length, both on springs.
  late final _at = SpringValue(this, widget.start), _long = SpringValue(this, widget.length);
  double? _finger;
  bool _edge = false;

  @override
  void didUpdateWidget(TimeRuler oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_finger != null) return;
    _at.to(widget.start);
    _long.to(widget.length);
  }

  @override
  void dispose() {
    _at.dispose();
    _long.dispose();
    super.dispose();
  }

  static double _quarter(double h) => (h * 4).round() / 4;

  void _start(DragStartDetails d, double left) {
    // The right end of the block is its handle.
    final end = left + _long.value * _hour;
    _edge = (d.localPosition.dx - end).abs() < 26;
    _finger = _edge ? _long.value : _at.value;
    if (_edge) Feel.grab();
  }

  void _drag(double dx) {
    if (_finger == null) return;
    if (_edge) {
      _finger = _finger! + dx / _hour;
      final l = _quarter(_finger!).clamp(.25, max(.25, shuts - widget.start)).toDouble();
      _long.jump(_finger!.clamp(.2, shuts - widget.start + .06));
      if (l != widget.length) {
        Feel.tick();
        widget.onChanged(widget.start, l);
      }
    } else {
      _finger = _finger! - dx / _hour;
      final top = shuts - .25;
      final s = _quarter(_finger!).clamp(widget.first, max(widget.first, top)).toDouble();
      // Past the ends it only gives way a little.
      final over = _finger! < widget.first
          ? widget.first - (widget.first - _finger!) * .25
          : _finger! > top
          ? top + (_finger! - top) * .25
          : _finger!;
      _at.jump(over);
      if (s != widget.start) {
        Feel.tick();
        widget.onChanged(s, min(widget.length, shuts - s));
      }
    }
  }

  void _end(double speed) {
    if (_finger == null) return;
    if (!_edge && speed.abs() > 200) {
      // Thrown: it runs on and stops at a quarter.
      final s = _quarter(_at.value - speed / _hour * .22)
          .clamp(widget.first, max(widget.first, shuts - .25))
          .toDouble();
      _finger = null;
      _at.to(s, speed: -speed / _hour, spring: Springs.slow);
      widget.onChanged(s, min(widget.length, shuts - s));
      return;
    }
    _finger = null;
    _at.to(widget.start);
    _long.to(widget.length);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    void step(double by) {
      final s = (widget.start + by).clamp(widget.first, shuts - .25).toDouble();
      widget.onChanged(s, min(widget.length, shuts - s));
    }

    return Semantics(
      slider: true,
      label: 'Start time',
      value: '${hourText(widget.start)}, for ${lasts(widget.length)}',
      increasedValue: hourText(min(shuts, widget.start + .25)),
      decreasedValue: hourText(max(opens, widget.start - .25)),
      onIncrease: () => step(.25),
      onDecrease: () => step(-.25),
      child: LayoutBuilder(
        builder: (context, room) {
          final left = room.maxWidth * .22;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onHorizontalDragStart: (d) => _start(d, left),
            onHorizontalDragUpdate: (d) => _drag(d.delta.dx),
            onHorizontalDragEnd: (d) => _end(d.primaryVelocity ?? 0),
            onHorizontalDragCancel: () => _end(0),
            onTapUp: (d) {
              final s = _quarter(_at.value + (d.localPosition.dx - left) / _hour - .125)
                  .clamp(widget.first, max(widget.first, shuts - .25))
                  .toDouble();
              Feel.tick();
              widget.onChanged(s, min(widget.length, shuts - s));
            },
            child: ClipRect(
              child: AnimatedBuilder(
                animation: Listenable.merge([_at, _long]),
                builder: (_, _) => CustomPaint(
                  size: Size(room.maxWidth, 88),
                  painter: _RulerPainter(_at.value, _long.value, left, widget.first, widget.busy, c),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _RulerPainter extends CustomPainter {
  _RulerPainter(this.at, this.long, this.left, this.first, this.busy, this.c);
  final double at, long, left, first;
  final List<(double, double)> busy;
  final Palette c;

  static const _hour = _TimeRulerState._hour;

  @override
  void paint(Canvas canvas, Size size) {
    double x(double h) => left + (h - at) * _hour;
    const top = 6.0, bottom = 54.0;
    // What is taken already: hatched.
    for (final (from, to) in busy) {
      final r = Rect.fromLTRB(x(from), top, x(to), bottom).deflate(1);
      if (r.right < 0 || r.left > size.width) continue;
      final box = RRect.fromRectAndRadius(r, const Radius.circular(9));
      canvas
        ..drawRRect(box, Paint()..color = c.wash)
        ..save()
        ..clipRRect(box);
      for (var i = r.left - 60; i < r.right; i += 9) {
        canvas.drawLine(
          Offset(i, bottom),
          Offset(i + 48, top),
          Paint()
            ..color = c.ink3.withValues(alpha: .4)
            ..strokeWidth = 1.5,
        );
      }
      canvas.restore();
    }
    // The meeting.
    final hit = busy.any((b) => b.$1 < at + long - .01 && at < b.$2 - .01);
    final block = RRect.fromLTRBR(x(at), top, x(at + long), bottom, const Radius.circular(12));
    canvas
      ..drawRRect(block, Paint()..color = (hit ? c.red : c.ink).withValues(alpha: hit ? .92 : 1))
      ..drawRRect(
        RRect.fromLTRBR(block.right - 10, 22, block.right - 6.5, 38, const Radius.circular(2)),
        Paint()..color = c.page.withValues(alpha: .7),
      );
    // The ruler under it.
    for (var h = opens - 1; h <= shuts + 1; h += .25) {
      final px = x(h);
      if (px < -20 || px > size.width + 20) continue;
      final whole = h == h.roundToDouble(), half = h * 2 == (h * 2).roundToDouble();
      final out = h < first - .001 || h > shuts + .001;
      final color = out ? c.wash2 : (whole ? c.ink : c.ink3);
      canvas.drawLine(
        Offset(px, 60),
        Offset(px, whole ? 70 : (half ? 67 : 64.5)),
        Paint()
          ..color = color
          ..strokeWidth = whole ? 2 : 1.4,
      );
      if (whole && !out) {
        final words = TextPainter(
          text: TextSpan(
            text: hourText(h).substring(0, 2),
            style: c.text(12.5, 620, color: c.ink2, height: 1),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        words.paint(canvas, Offset(px - words.width / 2, 74));
        words.dispose();
      }
    }
  }

  @override
  bool shouldRepaint(_RulerPainter old) => true;
}
