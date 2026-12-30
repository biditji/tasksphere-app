import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../data/dates.dart';
import '../scope.dart';
import '../theme.dart';
import 'ball.dart';
import 'feel.dart';
import 'grow.dart';
import 'icons.dart';
import 'press.dart';
import 'spring.dart';
import 'words.dart';

/// Asks for a date. The ball rolls to the day you tap, and that is the answer.
Future<DateTime?> askDate(
  BuildContext context, {
  required String label,
  DateTime? value,
  DateTime? from,
  DateTime? until,
  bool workdays = false,
}) {
  FocusManager.instance.primaryFocus?.unfocus();
  final today = context.app.clock.today;
  return grow<DateTime>(
    context,
    (_) => _MonthTray(
      label: label,
      value: value,
      today: today,
      first: from ?? DateTime(today.year - 2),
      last: until ?? DateTime(today.year + 3, 12, 31),
      workdays: workdays,
    ),
    tray: true,
    label: label,
  );
}

class _MonthTray extends StatefulWidget {
  const _MonthTray({
    required this.label,
    required this.value,
    required this.today,
    required this.first,
    required this.last,
    required this.workdays,
  });

  final String label;
  final DateTime? value;
  final DateTime today, first, last;
  final bool workdays;

  @override
  State<_MonthTray> createState() => _MonthTrayState();
}

class _MonthTrayState extends State<_MonthTray> {
  /// Months are counted from the first one you can go to.
  int _number(DateTime d) => (d.year - widget.first.year) * 12 + d.month - widget.first.month;
  DateTime _month(int n) => DateTime(widget.first.year, widget.first.month + n);

  late final int _count = _number(widget.last) + 1;
  late final int _todays = _number(widget.today);
  late int _at = _number(widget.value ?? widget.today).clamp(0, _count - 1);
  late final _pages = PageController(initialPage: _at);
  late DateTime? _value = widget.value;
  Timer? _done;

  @override
  void dispose() {
    _done?.cancel();
    _pages.dispose();
    super.dispose();
  }

  void _turn(int to) {
    Feel.tick();
    if (Springs.still) return _pages.jumpToPage(to);
    _pages.animateToPage(to, duration: const Duration(milliseconds: 380), curve: Curves.easeOutCubic);
  }

  void _pick(DateTime d) {
    if (_done != null) return;
    Feel.tick();
    setState(() => _value = d);
    // The ball gets there before the tray goes.
    _done = Timer(Duration(milliseconds: Springs.still ? 0 : 340), () {
      if (mounted) Navigator.of(context).pop(d);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c, shown = _month(_at), high = 47.0 * context.big.clamp(1, 1.2);
    final weeks = ((shown.weekday - 1 + DateTime(shown.year, shown.month + 1, 0).day) / 7).ceil();
    return Tray(
      title: widget.label,
      after: _todays == _at || _todays < 0 || _todays >= _count
          ? null
          : WordBtn('This month', color: c.red, onTap: () => _turn(_todays)),
      pad: 12,
      children: [
        Row(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(left: 12),
                child: SwapText('${months[shown.month - 1]} ${shown.year}', style: c.text(18, 660)),
              ),
            ),
            IconBtn(
              Glyph.left,
              label: 'Month before',
              color: _at > 0 ? c.ink : c.wash2,
              onTap: _at > 0 ? () => _turn(_at - 1) : null,
            ),
            IconBtn(
              Glyph.right,
              label: 'Next month',
              color: _at < _count - 1 ? c.ink : c.wash2,
              onTap: _at < _count - 1 ? () => _turn(_at + 1) : null,
            ),
          ],
        ),
        const SizedBox(height: 4),
        ExcludeSemantics(
          child: Row(
            children: [
              for (final d in weekdays)
                Expanded(
                  child: Text(
                    d.substring(0, 2),
                    textAlign: TextAlign.center,
                    style: c.text(13.5, 560, color: c.ink3, height: 1.6),
                  ),
                ),
            ],
          ),
        ),
        SizedBox(
          height: weeks * high,
          child: PageView.builder(
            controller: _pages,
            itemCount: _count,
            onPageChanged: (n) => setState(() => _at = n),
            itemBuilder: (context, n) => _Month(
              _month(n),
              high: high,
              value: _value,
              today: widget.today,
              allowed: (d) =>
                  !d.isBefore(widget.first) && !d.isAfter(widget.last) && !(widget.workdays && !isWorkday(d)),
              onPick: _pick,
            ),
          ),
        ),
      ],
    );
  }
}

class _Month extends StatefulWidget {
  const _Month(
    this.month, {
    required this.high,
    required this.value,
    required this.today,
    required this.allowed,
    required this.onPick,
  });

  final DateTime month, today;
  final DateTime? value;
  final double high;
  final bool Function(DateTime d) allowed;
  final ValueChanged<DateTime> onPick;

  @override
  State<_Month> createState() => _MonthState();
}

class _MonthState extends State<_Month> with SingleTickerProviderStateMixin {
  late final _go = SpringValue(this, 1, spring: Springs.glide);

  /// The day the ball comes from; 0 when it was not in this month.
  int _from = 0;

  int get _day {
    final v = widget.value;
    return v != null && v.year == widget.month.year && v.month == widget.month.month ? v.day : 0;
  }

  @override
  void didUpdateWidget(_Month oldWidget) {
    super.didUpdateWidget(oldWidget);
    final old = oldWidget.value,
        before = old != null && sameDay(DateTime(old.year, old.month), widget.month) ? old.day : 0;
    if (before == _day) return;
    _from = before;
    _go
      ..jump(0)
      ..to(1);
  }

  @override
  void dispose() {
    _go.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, room) {
      final painter = _MonthPainter(this, _go, Size(room.maxWidth / 7, widget.high), context.c);
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTapUp: (d) {
          final day = painter.dayAt(d.localPosition);
          if (day == null) return;
          widget.allowed(day) ? widget.onPick(day) : Feel.no();
        },
        child: CustomPaint(size: Size.infinite, painter: painter),
      );
    },
  );
}

class _MonthPainter extends CustomPainter {
  _MonthPainter(this.s, this.go, this.cell, this.c) : value = s.widget.value, super(repaint: go);
  final _MonthState s;
  final SpringValue go;
  final Size cell;
  final Palette c;
  final DateTime? value;

  DateTime get _first => s.widget.month;
  int get _days => DateTime(_first.year, _first.month + 1, 0).day;

  Offset _middle(int day) {
    final i = _first.weekday - 2 + day;
    return Offset((i % 7 + .5) * cell.width, (i ~/ 7 + .5) * cell.height);
  }

  DateTime? dayAt(Offset p) {
    final n = p.dy ~/ cell.height * 7 + (p.dx ~/ cell.width).clamp(0, 6) - _first.weekday + 2;
    return n < 1 || n > _days ? null : DateTime(_first.year, _first.month, n);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final day = s._day, from = s._from, v = go.value;
    for (var i = 1; i <= _days; i++) {
      final d = DateTime(_first.year, _first.month, i), at = _middle(i), today = sameDay(d, s.widget.today);
      if (i == day && v > .5) continue;
      final word = laid(
        '$i',
        !s.widget.allowed(d)
            ? c.text(16.5, 440, color: c.ink3.withValues(alpha: .45), height: 1)
            : c.text(16.5, today ? 760 : 540, color: today ? c.red : c.ink, height: 1),
      );
      word.paint(canvas, at - Offset(word.width / 2, word.height / 2));
    }
    if (day == 0 && (from == 0 || v >= 1)) return;
    final r = min(cell.width, cell.height) * .46;
    if (from == 0 || day == 0) {
      // It drops into the month, or leaves for another one.
      final k = day == 0 ? 1 - v : v;
      paintBall(
        canvas,
        _middle(day == 0 ? from : day),
        max(0, r * k),
        _skin(day == 0 ? from : day),
        Turn.front,
        night: c.night,
      );
      return;
    }
    final a = _middle(from), b = _middle(day), way = b.dx == a.dx ? (b.dy > a.dy ? 1 : -1) : (b.dx > a.dx ? 1 : -1);
    paintBall(
      canvas,
      Offset.lerp(a, b, v)!,
      r,
      _skin(v > .5 ? day : from),
      Turn.front.roll((v - 1) * 2 * pi * way),
      night: c.night,
    );
  }

  static BallSkin _skin(int day) => BallSkin('$day', ballColors[7]);

  @override
  SemanticsBuilderCallback get semanticsBuilder =>
      (size) => [
        for (var i = 1; i <= _days; i++)
          if (DateTime(_first.year, _first.month, i) case final d)
            CustomPainterSemantics(
              rect: Rect.fromCenter(center: _middle(i), width: cell.width, height: cell.height),
              properties: SemanticsProperties(
                button: true,
                enabled: s.widget.allowed(d),
                selected: i == s._day,
                label: longDate(d),
                textDirection: TextDirection.ltr,
                onTap: s.widget.allowed(d) ? () => s.widget.onPick(d) : null,
              ),
            ),
      ];

  @override
  bool shouldRepaint(_MonthPainter old) => old.value != value || old.cell != cell || old.c != c;
}
