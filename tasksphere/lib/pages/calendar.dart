import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/semantics.dart';

import '../data/dates.dart';
import '../data/models.dart';
import '../data/sample.dart';
import '../look/ball.dart';
import '../look/face.dart';
import '../look/feel.dart';
import '../look/grow.dart';
import '../look/icons.dart';
import '../look/month.dart';
import '../look/press.dart';
import '../look/spring.dart';
import '../look/words.dart';
import '../scope.dart';
import '../shell/hand.dart';
import '../theme.dart';
import 'booking.dart';
import 'meeting.dart';
import 'open.dart';

/// One hour on the screen, and the room for the times on the left.
const _tall = 72.0, _gutter = 58.0;
double _y(double hour) => (hour - opens) * _tall;
double _hourAt(double y) => y / _tall + opens;
double _quarter(double h) => (h * 4).round() / 4;

/// Where something would land, or what a finger is drawing.
typedef _Spot = ({DateTime day, double start, double length});

/// One working day at a time. Swipe for the next day, tap or draw a time to book it, hold a
/// meeting to carry it somewhere else, pull its lower edge to change how long it takes.
class CalendarPage extends StatefulWidget {
  const CalendarPage({super.key, required this.active});
  final bool active;

  @override
  State<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends State<CalendarPage> with TickerProviderStateMixin implements HandZone {
  late final Nav _nav = context.app.nav;
  late final Clock _clock = context.app.clock;

  /// Monday of the first week you can go to. A week has six pages, Monday to Saturday.
  late final _first = mondayOf(isWorkday(_clock.today) ? _clock.today : nextWorkday(_clock.today));
  late final _pages = PageController(initialPage: _pageOf(_nav.day.value));

  /// The ball in the strip, counted in days, and the strip itself, counted in weeks.
  late final _ball = SpringValue(this, _pageOf(_nav.day.value).toDouble(), spring: Springs.glide);
  late final _week = SpringValue(this, (_pageOf(_nav.day.value) ~/ 6).toDouble(), spring: Springs.glide);
  late final Ticker _ticker = createTicker(_tick);
  ScrollController? _scroll;
  final _area = GlobalKey();

  final _spot = ValueNotifier<_Spot?>(null);

  /// A meeting whose lower edge is being pulled, and how long it is by now.
  final _pulled = ValueNotifier<(String, double)?>(null);

  Meeting? _held;
  double _grip = 0;
  Offset? _finger;
  bool _quiet = false, _scrubs = false;
  int _turns = 0;

  int _pageOf(DateTime day) {
    final n = max(0, daysBetween(_first, day));
    return n ~/ 7 * 6 + min(5, n % 7);
  }

  DateTime _dayAt(int page) => addDays(_first, page ~/ 6 * 7 + page % 6);

  @override
  void initState() {
    super.initState();
    _nav.zones[Place.calendar] = this;
    _nav.day.addListener(_follow);
    _nav.again.addListener(_toToday);
    _nav.hand.addListener(_handed);
    _pages.addListener(_turned);
  }

  @override
  void dispose() {
    if (_nav.zones[Place.calendar] == this) _nav.zones.remove(Place.calendar);
    _nav.day.removeListener(_follow);
    _nav.again.removeListener(_toToday);
    _nav.hand.removeListener(_handed);
    _ticker.dispose();
    _ball.dispose();
    _week.dispose();
    _spot.dispose();
    _pulled.dispose();
    _pages.dispose();
    _scroll?.dispose();
    super.dispose();
  }

  // ---------- turning the days ----------

  void _toToday() {
    if (!widget.active) return;
    final now = _clock.now;
    _nav.day.value = focusDay(now);
    if (_scroll case final s? when s.hasClients) {
      s.animateTo(
        _atNow(s.position.maxScrollExtent),
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
      );
    }
  }

  double _atNow(double most) =>
      sameDay(_nav.day.value, _clock.today) ? (_y(_clock.hour) - 130).clamp(0, max(0, most)).toDouble() : 0;

  /// The pages move under a finger: the ball rolls with them.
  void _turned() {
    if (_quiet || !_pages.hasClients) return;
    final p = _pages.page!;
    _ball.jump(p);
    _week.to((p.round() ~/ 6).toDouble());
  }

  void _follow() {
    setState(() {});
    if (_pages.hasClients) _turnTo(_pageOf(_nav.day.value));
  }

  /// The day was picked somewhere else: one page slides in, however far it is.
  Future<void> _turnTo(int to) async {
    final now = _pages.page!.round();
    _ball.to(to.toDouble());
    _week.to((to ~/ 6).toDouble());
    if (to == now && !_quiet) return;
    final turn = ++_turns;
    _quiet = true;
    if (Springs.still) {
      _pages.jumpToPage(to);
    } else {
      if ((to - now).abs() > 1) _pages.jumpToPage(to > now ? to - 1 : to + 1);
      await _pages.animateToPage(to, duration: const Duration(milliseconds: 420), curve: const Cubic(.2, .9, .25, 1));
    }
    if (turn == _turns) _quiet = false;
  }

  void _toWeek(int week) {
    final page = _pageOf(_nav.day.value), today = _clock.today;
    week = max(0, week);
    if (week == page ~/ 6) return _week.to(week.toDouble());
    Feel.tick();
    final has = !today.isBefore(_first) && isWorkday(today) && _pageOf(today) ~/ 6 == week;
    _nav.day.value = has ? today : _dayAt(week * 6 + page % 6);
  }

  Future<void> _pickDay() async {
    final d = await askDate(context, label: 'Go to', value: _nav.day.value, from: _first, workdays: true);
    if (d != null && mounted) _nav.day.value = d;
  }

  // ---------- times ----------

  /// The first quarter of an hour that is still ahead on this day.
  double _soonest(DateTime day) {
    final now = _clock.now;
    if (sameDay(day, now)) return max(opens, (hourOf(now) * 4).ceil() / 4);
    return day.isBefore(now) ? 24 : opens;
  }

  /// Until when this day is over.
  double _gone(DateTime day) {
    final now = _clock.now;
    if (sameDay(day, now)) return hourOf(now);
    return day.isBefore(now) ? 24 : 0;
  }

  Rect? _rectOf(_Spot s) {
    final r = screenRect(_area.currentContext);
    return r == null
        ? null
        : Rect.fromLTWH(r.left, r.top + _y(s.start) + 1, r.width - 14, max(s.length, .42) * _tall - 3);
  }

  // ---------- a meeting in the hand ----------

  void _grab(Meeting m, DateTime day, Offset at, BuildContext block) {
    final from = screenRect(block);
    if (from == null) return;
    if (m.daily) {
      Feel.no();
      context.app.store.say('${m.title} is every day, so it stays where it is');
      return;
    }
    if (m.end <= _gone(day)) return Feel.no();
    _held = m;
    _grip = from.top - at.dy;
    _spot.value = (day: day, start: m.start, length: m.length);
    _nav.hand.grab(
      -1,
      at,
      from: from,
      pockets: false,
      zone: this,
      card: ValueListenableBuilder(
        valueListenable: _spot,
        builder: (_, s, _) => _Block(s == null ? m : m.copyWith(start: s.start), _When.held),
      ),
      back: (_, _) => _rectOf((day: day, start: m.start, length: m.length)),
    );
  }

  void _handed() {
    final hand = _nav.hand;
    if (hand.holds && hand.zone == this) {
      if (!_ticker.isActive) {
        _before = Duration.zero;
        _edge = 0;
        _ticker.start();
      }
      return;
    }
    if (_ticker.isActive) _ticker.stop();
    _finger = null;
    if (_held != null || _spot.value != null) {
      _held = null;
      _spot.value = null;
    }
  }

  @override
  bool hover(Offset at) {
    _finger = at;
    final area = screenRect(_area.currentContext), size = MediaQuery.sizeOf(context);
    if (area == null) return false;
    final long = _held?.length ?? .5, day = _nav.day.value;
    final low = _soonest(day), high = shuts - long;
    // Above the times or down at the bar it would not land.
    final top = screenRect(_frame.currentContext)?.top ?? 0;
    final bar = _nav.dock.currentState?.rect;
    final off = at.dy < top - 8 || at.dy > size.height - 20 || (bar?.inflate(4).contains(at) ?? false);
    if (off || low > high) {
      _spot.value = null;
      return false;
    }
    final start = _quarter(_hourAt(at.dy + (_held == null ? -30 : _grip) - area.top)).clamp(low, high).toDouble();
    final now = _spot.value;
    if (now == null || now.start != start || !sameDay(now.day, day)) {
      Feel.tick();
      _spot.value = (day: day, start: start, length: long);
    }
    return true;
  }

  final _frame = GlobalKey();

  @override
  void leave() {}

  @override
  Rect? drop(Offset at, Offset speed) {
    final s = _spot.value, m = _held;
    if (s == null) return null;
    final to = _rectOf(s);
    if (m == null) {
      newMeeting(context, day: s.day, start: s.start, length: s.length, from: to, color: context.c.ink);
      return Rect.zero;
    }
    Feel.tick();
    context.app.store.moveMeeting(m, s.start, day: s.day);
    return to;
  }

  Duration _before = Duration.zero, _since = Duration.zero;
  int _edge = 0;

  /// Turns the day at the edges of the screen, and scrolls near the top and the bottom.
  void _tick(Duration now) {
    final dt = (now - _before).inMicroseconds / 1e6, at = _finger, scroll = _scroll;
    _before = now;
    if (at == null || scroll == null || !scroll.hasClients) return;
    final size = MediaQuery.sizeOf(context);
    final edge = at.dx < 30
        ? -1
        : at.dx > size.width - 26
        ? 1
        : 0;
    if (edge != _edge) {
      _edge = edge;
      _since = now;
    } else if (edge != 0 && now - _since > const Duration(milliseconds: 340)) {
      final page = _pageOf(_nav.day.value);
      _since = now + const Duration(milliseconds: 420);
      if (page + edge >= 0) {
        _nav.day.value = _dayAt(page + edge);
        hover(at);
      }
    }
    final top = screenRect(_frame.currentContext)?.top ?? 0;
    final by = (part(at.dy, size.height - 210, size.height - 130) - part(at.dy, top + 90, top + 20)) * 520 * dt;
    if (by != 0) {
      scroll.jumpTo((scroll.offset + by).clamp(0, scroll.position.maxScrollExtent));
      hover(at);
    }
  }

  // ---------- drawing a new one ----------

  double _from = 0;

  void _draw(DateTime day, double y, {bool begins = false}) {
    final low = _soonest(day), h = (_hourAt(y) * 4).floor() / 4;
    if (begins) {
      if (h + .25 <= low || low >= shuts) return Feel.no();
      _from = h.clamp(low, shuts - .25).toDouble();
      Feel.grab();
      _spot.value = (day: day, start: _from, length: .25);
      return;
    }
    if (_spot.value == null) return;
    final to = h.clamp(low, shuts - .25).toDouble(), start = min(_from, to), long = (_from - to).abs() + .25;
    if (_spot.value!.start == start && _spot.value!.length == long) return;
    Feel.tick();
    _spot.value = (day: day, start: start, length: long);
  }

  void _drawn() {
    final s = _spot.value;
    if (s == null || _held != null) return;
    newMeeting(context, day: s.day, start: s.start, length: max(.25, s.length), from: _rectOf(s), color: context.c.ink);
    _spot.value = null;
  }

  void _tapped(DateTime day, double y) {
    // The upper half of an hour books the full hour, the lower half the half hour.
    final slot = (_hourAt(y) * 2).floor() / 2, low = _soonest(day);
    if (slot + .5 <= low || low >= shuts) return;
    final start = max(slot, low).clamp(opens, shuts - .25).toDouble();
    Feel.tick();
    newMeeting(
      context,
      day: day,
      start: start,
      from: _rectOf((day: day, start: start, length: min(.5, shuts - start))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c, safe = MediaQuery.paddingOf(context).top;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: Column(
          children: [
            SizedBox(height: safe + 4),
            _head(context),
            _strip(context),
            Expanded(
              child: LayoutBuilder(
                key: _frame,
                builder: (context, room) {
                  final bottom = MediaQuery.viewPaddingOf(context).bottom + 120, high = _y(shuts) + 20 + bottom;
                  final scroll = _scroll ??= ScrollController(initialScrollOffset: _atNow(high - room.maxHeight));
                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      SingleChildScrollView(
                        controller: scroll,
                        padding: EdgeInsets.only(top: 18, bottom: bottom),
                        child: SizedBox(
                          height: _y(shuts) + 2,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              SizedBox(width: _gutter, child: _Hours(this)),
                              Expanded(
                                // The times stay; the days pass next to them.
                                child: ClipRect(
                                  clipper: const _NextToTimes(),
                                  child: PageView.builder(
                                    key: _area,
                                    controller: _pages,
                                    clipBehavior: Clip.none,
                                    onPageChanged: (i) {
                                      if (_quiet) return;
                                      Feel.tick();
                                      _nav.day.value = _dayAt(i);
                                    },
                                    itemBuilder: (_, i) => _Day(_dayAt(i), this),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Positioned(
                        left: 0,
                        right: 0,
                        top: 0,
                        height: 1,
                        child: AnimatedBuilder(
                          animation: scroll,
                          builder: (_, _) => ColoredBox(
                            color: c.line.withValues(alpha: scroll.hasClients ? part(scroll.offset, 0, 14) : 0),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _head(BuildContext context) {
    final c = context.c, day = _nav.day.value, today = _clock.today, far = daysBetween(today, day);
    final name = far == 0
        ? 'Today'
        : far == 1
        ? 'Tomorrow'
        : weekdays[day.weekday - 1];
    return Padding(
      padding: const EdgeInsets.only(left: 20, right: 6),
      child: SizedBox(
        height: 52 * context.big.clamp(1, 1.2),
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                label: longDate(day),
                excludeSemantics: true,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 4,
                    children: [
                      SwapText(name, style: c.title(29)),
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: RollText('${context.store.meetingsOn(day).length}', style: c.text(14, 700)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (far != 0)
              Arrive(
                from: const Offset(18, 0),
                child: Press(
                  onTap: () {
                    Feel.tick();
                    _nav.day.value = focusDay(_clock.now);
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                    child: Text(isWorkday(today) ? 'Today' : 'Monday', style: c.text(16, 660, color: c.red)),
                  ),
                ),
              ),
            Press(
              label: '${months[day.month - 1]} ${day.year}. Pick a day',
              onTap: _pickDay,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                child: Row(
                  spacing: 5,
                  children: [
                    SwapText(
                      months[day.month - 1].substring(0, 3),
                      style: c.text(16, 620),
                      align: Alignment.centerRight,
                    ),
                    AppIcon(Glyph.down, size: 15, color: c.ink),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Six days, and the ball that shows which one you see. Tap a day, roll the ball, or push the
  /// strip aside for another week.
  Widget _strip(BuildContext context) {
    final c = context.c, store = context.store, counts = <int, int>{}, today = _clock.today;
    return SizedBox(
      height: 84,
      child: LayoutBuilder(
        builder: (context, room) {
          const side = 10.0;
          final each = (room.maxWidth - 2 * side) / 6;
          double at(double x) => (x - side) / each + _week.value * 6;
          void rolled() {
            if (!_scrubs) return;
            _scrubs = false;
            _quiet = false;
            final day = _dayAt(_ball.value.round());
            sameDay(day, _nav.day.value) ? _turnTo(_pageOf(day)) : _nav.day.value = day;
          }

          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTapUp: (d) {
              final page = max(0, at(d.localPosition.dx).floor());
              if (page == _pageOf(_nav.day.value)) return;
              Feel.tick();
              _nav.day.value = _dayAt(page);
            },
            onHorizontalDragStart: (d) {
              _scrubs = (at(d.localPosition.dx) - .5 - _ball.value).abs() < .55;
              if (_scrubs) Feel.grab();
            },
            onHorizontalDragUpdate: (d) {
              if (_scrubs) {
                // The ball follows the finger and the day follows the ball.
                final base = _week.target * 6, to = (at(d.localPosition.dx) - .5).clamp(base, base + 5.0);
                if (to.round() != _ball.value.round()) Feel.tick();
                _quiet = true;
                _ball.jump(to);
                _pages.jumpTo(to * _pages.position.viewportDimension);
              } else {
                final by = d.delta.dx / (each * 6);
                _week.jump(_week.value - (_week.value - by < 0 ? by * .3 : by));
              }
            },
            onHorizontalDragEnd: (d) {
              if (_scrubs) return rolled();
              final v = d.primaryVelocity ?? 0, was = _pageOf(_nav.day.value) ~/ 6, moved = _week.value - was;
              _toWeek(
                v.abs() > 160
                    ? was - v.sign.toInt()
                    : moved.abs() > .3
                    ? was + moved.sign.toInt()
                    : was,
              );
            },
            onHorizontalDragCancel: () => _scrubs ? rolled() : _week.to((_pageOf(_nav.day.value) ~/ 6).toDouble()),
            child: Stack(
              children: [
                Positioned.fill(
                  child: ClipRect(
                    child: CustomPaint(
                      painter: _StripPainter(
                        ball: _ball,
                        week: _week,
                        side: side,
                        dayAt: _dayAt,
                        today: today,
                        meetings: (page) => counts[page] ??= store.meetingsOn(_dayAt(page)).length,
                        c: c,
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: side),
                  child: Row(
                    children: [
                      for (var i = 0; i < 6; i++)
                        Expanded(
                          child: Builder(
                            builder: (_) {
                              final page = _pageOf(_nav.day.value) ~/ 6 * 6 + i, day = _dayAt(page);
                              return Semantics(
                                container: true,
                                button: true,
                                selected: page == _pageOf(_nav.day.value),
                                label: '${sameDay(day, today) ? 'Today, ' : ''}${longDate(day)}',
                                onTap: () => _nav.day.value = day,
                                child: const SizedBox.expand(),
                              );
                            },
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _StripPainter extends CustomPainter {
  _StripPainter({
    required this.ball,
    required this.week,
    required this.side,
    required this.dayAt,
    required this.today,
    required this.meetings,
    required this.c,
  }) : super(repaint: Listenable.merge([ball, week]));

  final SpringValue ball, week;
  final double side;
  final DateTime Function(int page) dayAt;
  final DateTime today;
  final int Function(int page) meetings;
  final Palette c;

  @override
  void paint(Canvas canvas, Size size) {
    final each = (size.width - 2 * side) / 6, left = side - week.value * 6 * each, r = min(22.0, each / 2 - 4);
    const line = 48.0;
    void words(String text, TextStyle style, Offset middle) {
      final p = laid(text, style);
      p.paint(canvas, middle - Offset(p.width / 2, p.height / 2));
    }

    final from = max(0, (-left / each).floor() - 1), at = ball.value;
    for (var page = from; page <= from + 8; page++) {
      final x = left + (page + .5) * each, day = dayAt(page), now = sameDay(day, today);
      final near = (1 - (page - at).abs()).clamp(0.0, 1.0);
      words(
        weekdays[day.weekday - 1].substring(0, 3),
        c.text(12.5, 620, color: now ? c.red : Color.lerp(c.ink3, c.ink, near), height: 1),
        Offset(x, 13),
      );
      if (near < .55) {
        words(
          '${day.day}',
          c.text(19, 640, color: (now ? c.red : c.ink).withValues(alpha: 1 - near / .55), height: 1),
          Offset(x, line),
        );
      }
      // A dot for each meeting.
      final n = min(4, meetings(page));
      for (var i = 0; i < n; i++) {
        canvas.drawCircle(Offset(x + (i - (n - 1) / 2) * 6, 78), 1.7, Paint()..color = near > .5 ? c.ink : c.ink3);
      }
    }
    // Seen from above it rolls half a turn from one day to the next, and shows that day.
    final i = at.floor(), part = at - i;
    paintBall(
      canvas,
      Offset(left + (at + .5) * each, line),
      r,
      BallSkin('${dayAt(max(0, part < .5 ? i : i + 1)).day}', const Color(0xFF131313)),
      Turn.front.spin(pi * part),
      night: c.night,
      disc: .64,
    );
  }

  @override
  bool shouldRepaint(_StripPainter old) => true;
}

/// The times on the left, the time it is, and the one a finger is at.
class _Hours extends StatelessWidget {
  const _Hours(this.s);
  final _CalendarPageState s;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return ExcludeSemantics(
      child: ListenableBuilder(
        listenable: Listenable.merge([s._clock, s._spot, s._pulled, s._nav.day]),
        builder: (context, _) {
          final day = s._nav.day.value, now = s._clock.now, spot = s._spot.value, pulled = s._pulled.value;
          final long = pulled == null ? null : context.app.store.meetings.where((m) => m.id == pulled.$1).firstOrNull;
          final start = spot?.start,
              end = spot != null ? spot.start + spot.length : (long == null ? null : long.start + pulled!.$2);
          final live = sameDay(day, now) && hourOf(now) >= opens && hourOf(now) <= shuts ? hourOf(now) : null;
          bool free(double h) => [?start, ?end, ?live].every((t) => (t - h).abs() > .24);
          Widget label(double at, Widget child) => Positioned(
            right: 9,
            top: _y(at) - 13,
            height: 26,
            child: Center(child: child),
          );
          return MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.1,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                for (var h = opens; h < shuts; h++)
                  label(
                    h,
                    AnimatedOpacity(
                      opacity: free(h) ? 1 : 0,
                      duration: const Duration(milliseconds: 120),
                      child: Text(hourText(h), style: c.text(13, 540, color: c.ink3, height: 1)),
                    ),
                  ),
                if (live != null && (start == null || (start - live).abs() > .3))
                  label(live, Text(hourText(live), style: c.text(13, 720, color: c.red, height: 1))),
                if (end != null)
                  Sprung(
                    value: end,
                    spring: Springs.snap,
                    builder: (_, v, child) => label(v, child!),
                    child: _TimeTag(end, strong: start == null),
                  ),
                if (start != null)
                  Sprung(
                    value: start,
                    spring: Springs.snap,
                    builder: (_, v, child) => label(v, child!),
                    child: _TimeTag(start, strong: true),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _TimeTag extends StatelessWidget {
  const _TimeTag(this.hour, {required this.strong});
  final double hour;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final words = RollText(hourText(hour), style: c.text(13, 700, color: strong ? c.page : c.ink, height: 1));
    if (!strong) return words;
    return Transform.translate(
      offset: const Offset(5, 0),
      child: DecoratedBox(
        decoration: ShapeDecoration(color: c.ink, shape: smooth(9)),
        child: Padding(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6), child: words),
      ),
    );
  }
}

/// Cuts off on the left, with room for the red ball, and nowhere else.
class _NextToTimes extends CustomClipper<Rect> {
  const _NextToTimes();
  @override
  Rect getClip(Size size) => Rect.fromLTRB(-8, -30, size.width + 30, size.height + 200);
  @override
  bool shouldReclip(_NextToTimes oldClipper) => false;
}

/// Meetings that overlap lie side by side: which lane, out of how many.
List<(Meeting, int, int)> _lanes(List<Meeting> meetings) {
  final out = <(Meeting, int, int)>[];
  var group = <(Meeting, int)>[], free = <double>[];
  var end = -1.0;
  void close() {
    out.addAll([for (final (m, lane) in group) (m, lane, free.length)]);
    group = [];
    free = [];
  }

  for (final m in meetings) {
    if (m.start >= end - .001) close();
    var lane = free.indexWhere((x) => x <= m.start + .001);
    if (lane < 0) {
      lane = free.length;
      free.add(0);
    }
    free[lane] = m.end;
    group.add((m, lane));
    end = max(end, m.end);
  }
  close();
  return out;
}

class _Day extends StatelessWidget {
  const _Day(this.day, this.s);
  final DateTime day;
  final _CalendarPageState s;

  @override
  Widget build(BuildContext context) {
    final c = context.c, store = context.store;
    return Padding(
      padding: const EdgeInsets.only(right: 14),
      child: LayoutBuilder(
        builder: (context, room) => ListenableBuilder(
          listenable: Listenable.merge([s._clock, s._spot, s._pulled]),
          builder: (context, _) {
            final gone = s._gone(day), spot = s._spot.value, pulled = s._pulled.value;
            final here = spot != null && sameDay(spot.day, day), today = sameDay(day, s._clock.now);
            final meetings = [
              for (final m in store.meetingsOn(day)) m.id == pulled?.$1 ? m.copyWith(length: pulled!.$2) : m,
            ];
            Rect rect(double start, double length, [int lane = 0, int of = 1]) => Rect.fromLTWH(
              room.maxWidth / of * lane + (lane > 0 ? 2 : 0),
              _y(start) + 1,
              room.maxWidth / of - (of > 1 ? 2 : 0),
              max(length, .42) * _tall - 3,
            );
            return Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: Semantics(
                    label: 'Book a meeting on ${longDate(day)}',
                    button: gone < shuts,
                    onTap: gone < shuts ? () => newMeeting(context, day: day) : null,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      excludeFromSemantics: true,
                      onTapUp: (d) => s._tapped(day, d.localPosition.dy),
                      onLongPressStart: (d) => s._draw(day, d.localPosition.dy, begins: true),
                      onLongPressMoveUpdate: (d) => s._draw(day, d.localPosition.dy),
                      onLongPressEnd: (_) => s._drawn(),
                      child: CustomPaint(painter: _Lines(c.line)),
                    ),
                  ),
                ),
                for (final (i, (m, lane, of)) in _lanes(meetings).indexed)
                  SprungBox(
                    key: ValueKey(m.id),
                    rect: rect(m.start, m.length, lane, of),
                    spring: Springs.snap,
                    child: Arrive(
                      order: i,
                      from: const Offset(0, 18),
                      child: Visibility.maintain(
                        visible: m.id != s._held?.id || spot == null,
                        child: _press(context, m, gone),
                      ),
                    ),
                  ),
                // The lower edge of those that can still change.
                for (final (m, lane, of) in _lanes(meetings))
                  if (!m.daily && m.end > gone && m.id != s._held?.id)
                    SprungBox(
                      key: ValueKey('${m.id} edge'),
                      spring: Springs.snap,
                      rect: Rect.fromCenter(
                        center: rect(m.start, m.length, lane, of).bottomCenter - const Offset(0, 3),
                        width: 72,
                        height: 28,
                      ),
                      child: _Edge(m, s),
                    ),
                if (here)
                  SprungBox(
                    key: const ValueKey('spot'),
                    spring: Springs.snap,
                    rect: rect(spot.start, spot.length),
                    child: IgnorePointer(child: _SpotBox(spot, held: s._held != null || s._nav.hand.holds)),
                  ),
                if (today && gone >= opens && gone <= shuts)
                  Positioned(
                    left: -7,
                    right: 0,
                    top: _y(gone) - 7,
                    height: 14,
                    child: IgnorePointer(child: CustomPaint(painter: _NowLine(c))),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _press(BuildContext context, Meeting m, double gone) {
    final c = context.c;
    final when = m.end <= gone + .001
        ? _When.over
        : m.start <= gone
        ? _When.now
        : _When.later;
    final store = context.app.store, free = !m.daily && when != _When.over;
    return Builder(
      builder: (context) => Semantics(
        customSemanticsActions: free
            ? {
                const CustomSemanticsAction(label: 'Move 15 minutes later'): () =>
                    store.moveMeeting(m, min(shuts - m.length, m.start + .25)),
                const CustomSemanticsAction(label: 'Move 15 minutes earlier'): () =>
                    store.moveMeeting(m, max(s._soonest(day), m.start - .25)),
                const CustomSemanticsAction(label: 'Make it 15 minutes longer'): () =>
                    store.moveMeeting(m, m.start, length: min(shuts - m.start, m.length + .25)),
                const CustomSemanticsAction(label: 'Make it 15 minutes shorter'): () =>
                    store.moveMeeting(m, m.start, length: max(.25, m.length - .25)),
              }
            : null,
        child: Press(
          label: '${m.title}, ${span(m.start, m.end)}',
          give: .02,
          onTap: () => openMeeting(context, m, day, from: whereIs(context), color: _Block.fill(c, when)),
          onHold: (at) => s._grab(m, day, at, context),
          child: _Block(m, when),
        ),
      ),
    );
  }
}

enum _When { over, now, later, held }

/// A meeting on the day.
class _Block extends StatelessWidget {
  const _Block(this.m, this.when);
  final Meeting m;
  final _When when;

  static Color fill(Palette c, _When when) => switch (when) {
    _When.over => c.wash,
    _When.later => c.wash2,
    _ => c.ink,
  };

  @override
  Widget build(BuildContext context) {
    final c = context.c, dark = when == _When.now || when == _When.held;
    final ink = dark
        ? c.page
        : when == _When.over
        ? c.ink3
        : c.ink;
    final quiet = dark ? c.page.withValues(alpha: .72) : (when == _When.over ? c.ink3 : c.ink2);
    final others = [
      for (final w in m.who)
        if (w != me) w,
    ];
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.12,
      child: LayoutBuilder(
        builder: (context, room) {
          final low = room.maxHeight < 50, wide = room.maxWidth > 210;
          final time = Text(
            wide || !low ? span(m.start, m.end) : hourText(m.start),
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.fade,
            style: c.text(13.5, 480, color: quiet, height: 1.3),
          );
          final title = Text(
            m.title,
            maxLines: low || room.maxHeight < 78 ? 1 : 2,
            overflow: TextOverflow.ellipsis,
            style: c.text(15.5, 640, color: ink, height: 1.22),
          );
          return DecoratedBox(
            decoration: ShapeDecoration(
              color: fill(c, when),
              shape: smooth(low ? 11 : 16),
              shadows: when == _When.held
                  ? [BoxShadow(color: c.shade, offset: const Offset(0, 12), blurRadius: 26)]
                  : null,
            ),
            child: Padding(
              padding: low ? const EdgeInsets.symmetric(horizontal: 12) : const EdgeInsets.fromLTRB(14, 11, 12, 8),
              child: low
                  ? Row(
                      spacing: 8,
                      children: [
                        Flexible(child: title),
                        time,
                      ],
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [title, time]),
                        ),
                        if (wide && others.isNotEmpty)
                          Opacity(
                            opacity: when == _When.over ? .55 : 1,
                            child: Faces(others.take(4).toList(), size: 28, ring: fill(c, when)),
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

/// The lower edge of a meeting: pull it to make it longer or shorter.
class _Edge extends StatefulWidget {
  const _Edge(this.m, this.s);
  final Meeting m;
  final _CalendarPageState s;

  @override
  State<_Edge> createState() => _EdgeState();
}

class _EdgeState extends State<_Edge> {
  double _raw = 0;

  void _end() {
    final p = widget.s._pulled.value;
    if (p == null) return;
    final store = context.app.store, m = store.meetings.where((x) => x.id == p.$1).firstOrNull;
    if (m != null) store.moveMeeting(m, m.start, length: p.$2);
    widget.s._pulled.value = null;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c, s = widget.s, m = widget.m, on = s._pulled.value?.$1 == m.id;
    final gone = s._gone(m.day!), dark = m.start <= gone;
    return ExcludeSemantics(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onVerticalDragStart: (_) {
          Feel.grab();
          _raw = m.length;
          s._pulled.value = (m.id, m.length);
        },
        onVerticalDragUpdate: (d) {
          _raw += d.delta.dy / _tall;
          final low = max(.25, (gone * 4).ceil() / 4 - m.start);
          final l = _quarter(_raw).clamp(low, max(low, shuts - m.start)).toDouble();
          if (l == s._pulled.value?.$2) return;
          Feel.tick();
          s._pulled.value = (m.id, l);
        },
        onVerticalDragEnd: (_) => _end(),
        onVerticalDragCancel: _end,
        child: Center(
          child: Sprung(
            value: on ? 1 : 0,
            spring: Springs.pop,
            builder: (_, v, _) => Transform.translate(
              offset: const Offset(0, -5),
              child: Container(
                width: 26 + 14 * v,
                height: 4 + v,
                decoration: ShapeDecoration(
                  color: dark
                      ? c.page.withValues(alpha: .6)
                      : Color.lerp(c.ink3.withValues(alpha: .7), c.ink, v.clamp(0, 1)),
                  shape: const StadiumBorder(),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The place where a meeting would land, or the new one a finger is drawing.
class _SpotBox extends StatelessWidget {
  const _SpotBox(this.spot, {required this.held});
  final _Spot spot;
  final bool held;

  @override
  Widget build(BuildContext context) {
    final c = context.c, low = spot.length < .7;
    if (held) {
      return DecoratedBox(
        decoration: ShapeDecoration(shape: smooth(low ? 11 : 16, BorderSide(color: c.ink, width: 2))),
      );
    }
    return Arrive(
      from: Offset.zero,
      child: DecoratedBox(
        decoration: ShapeDecoration(color: c.ink, shape: smooth(low ? 11 : 16)),
        child: Padding(
          padding: EdgeInsets.fromLTRB(14, low ? 0 : 11, 12, 0),
          child: Align(
            alignment: low ? Alignment.centerLeft : Alignment.topLeft,
            child: Text(lengthText(spot.length), style: c.text(15.5, 640, color: c.page, height: 1.2)),
          ),
        ),
      ),
    );
  }
}

class _Lines extends CustomPainter {
  const _Lines(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()..color = color;
    for (var h = opens; h < shuts; h++) {
      canvas.drawRect(Rect.fromLTWH(0, _y(h) - .5, size.width, 1), line);
    }
  }

  @override
  bool shouldRepaint(_Lines old) => old.color != color;
}

/// The time it is: a red ball that slowly rolls down the day.
class _NowLine extends CustomPainter {
  const _NowLine(this.c);
  final Palette c;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    canvas.drawRRect(RRect.fromLTRBR(7, y - 1, size.width, y + 1, const Radius.circular(1)), Paint()..color = c.red);
    paintBall(canvas, Offset(7, y), 6.5, const BallSkin('', Color(0xFFE22B20)), Turn.front, disc: 0, night: c.night);
  }

  @override
  bool shouldRepaint(_NowLine old) => old.c != c;
}
