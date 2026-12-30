import 'dart:math';

import 'package:flutter/material.dart';

import '../data/dates.dart';
import '../data/models.dart';
import '../data/sample.dart';
import '../look/ball.dart';
import '../look/face.dart';
import '../look/feel.dart';
import '../look/glide.dart';
import '../look/grow.dart';
import '../look/icons.dart';
import '../look/pit.dart';
import '../look/press.dart';
import '../look/spring.dart';
import '../look/words.dart';
import '../scope.dart';
import '../theme.dart';
import 'account.dart';
import 'booking.dart';
import 'meeting.dart';
import 'notices.dart';
import 'open.dart';
import 'row.dart';
import 'search.dart';
import 'ticket.dart';

enum Show {
  open('Open'),
  hot('Urgent'),
  late('Overdue'),
  doing('In progress'),
  done('Done');

  const Show(this.label);
  final String label;

  bool keeps(Ticket t, DateTime today) => switch (this) {
    open => !t.delivered,
    hot => t.hot,
    late => t.lateOn(today),
    doing => t.stage == Stage.progress,
    done => t.delivered,
  };
}

/// Late ones first, then by priority, then the oldest.
int byUrgency(Ticket a, Ticket b, DateTime today) {
  int rank(Ticket t) => (t.lateOn(today) ? 0 : 1000000) + t.priority.index * 10000 + t.id;
  return rank(a) - rank(b);
}

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.active});
  final bool active;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  static const _most = 8;
  final _scroll = ScrollController();
  final _pit = GlobalKey<PitState>();
  late final _again = context.app.nav.again;
  Show _show = Show.open;
  bool _all = false;
  double _last = 0;

  @override
  void initState() {
    super.initState();
    _again.addListener(_toTop);
    _scroll.addListener(() {
      final now = _scroll.offset;
      _pit.currentState?.nudge(((now - _last) * 1.0).clamp(-30, 30));
      _last = now;
    });
  }

  void _toTop() {
    if (!widget.active || !_scroll.hasClients) return;
    _scroll.animateTo(0, duration: const Duration(milliseconds: 520), curve: Curves.easeOutCubic);
  }

  @override
  void dispose() {
    _again.removeListener(_toTop);
    _scroll.dispose();
    super.dispose();
  }

  void _grab(int id, Offset at) {
    final pit = _pit.currentState!, from = pit.where(id), nav = context.app.nav;
    if (from == null) return;
    pit.take(id);
    nav.hand.grab(
      id,
      at,
      from: from,
      // Let go anywhere, it falls back into the pit from there.
      back: (at, speed) => pit.put(id, at - const Offset(0, 46), speed) ? null : from,
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app, today = app.clock.today, mine = context.store.mine;
    final rows = [
      for (final t in mine)
        if (_show.keeps(t, today)) t,
    ]..sort((a, b) => byUrgency(a, b, today));
    final shown = _all ? rows : rows.take(_most).toList();
    final hidden = rows.length - shown.length;
    return CustomScrollView(
      controller: _scroll,
      slivers: [
        SliverPersistentHeader(
          pinned: true,
          delegate: _Top(
            safe: MediaQuery.paddingOf(context).top,
            big: context.big,
            pitKey: _pit,
            balls: [for (final t in rows) (id: t.id, hot: t.hot)],
            counts: {for (final s in Show.values) s: mine.where((t) => s.keeps(t, today)).length},
            show: _show,
            onShow: (s) => setState(() {
              _show = s;
              _all = false;
            }),
            onTap: (id) => openTicket(
              context,
              id,
              from: Origin(
                () => _pit.currentState?.where(id),
                radius: 40,
                color: BallSkin.of(id).color,
                flier: ballFlier(id, () => _pit.currentState?.where(id)),
              ),
            ),
            onGrab: _grab,
          ),
        ),
        SliverToBoxAdapter(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (rows.isEmpty)
                    Arrive(
                      key: ValueKey(_show),
                      child: Nothing(
                        title: switch (_show) {
                          Show.open => 'The table is clear',
                          Show.hot => 'Nothing is urgent',
                          Show.late => 'Nothing is late',
                          Show.doing => 'Nothing in progress',
                          Show.done => 'Nothing delivered yet',
                        },
                        text: _show == Show.done
                            ? 'Roll a ticket to the right and it lands here.'
                            : 'You have no tickets here.',
                        action: _show == Show.open ? null : 'Show open tickets',
                        onAction: () => setState(() => _show = Show.open),
                      ),
                    )
                  else
                    GlideColumn(
                      children: [
                        for (final (i, t) in shown.indexed)
                          Arrive(
                            key: ValueKey(t.id),
                            order: i + 4,
                            child: TicketRow(t, leaves: _show != Show.done),
                          ),
                      ],
                    ),
                  if (rows.length > _most)
                    Padding(
                      padding: const EdgeInsets.only(left: 74),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Press(
                          onTap: () => setState(() => _all = !_all),
                          child: SizedBox(
                            height: 52,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              spacing: 8,
                              children: [
                                Text(
                                  _all ? 'Show fewer' : 'Show $hidden more',
                                  style: context.c.text(16, 660, wide: 104),
                                ),
                                Sprung(
                                  value: _all ? .5 : 0,
                                  builder: (_, v, child) => Transform.rotate(angle: v * 2 * pi, child: child),
                                  child: AppIcon(Glyph.down, size: 18, color: context.c.ink),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  const _Lists(),
                  const _Latest(),
                  SizedBox(height: MediaQuery.viewPaddingOf(context).bottom + 120),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The head of the page: who and what is next, the pit, and the filters in large type.
/// Scrolling folds it down to the filters.
class _Top extends SliverPersistentHeaderDelegate {
  _Top({
    required this.safe,
    required this.big,
    required this.pitKey,
    required this.balls,
    required this.counts,
    required this.show,
    required this.onShow,
    required this.onTap,
    required this.onGrab,
  });

  final double safe, big;
  final GlobalKey<PitState> pitKey;
  final List<PitItem> balls;
  final Map<Show, int> counts;
  final Show show;
  final ValueChanged<Show> onShow;
  final void Function(int id) onTap;
  final void Function(int id, Offset at) onGrab;

  static const _bar = 54.0, _pit = 226.0;
  double get _next => 78 * (1 + (big - 1) * .8);
  double get _tabs => 74 * (1 + (big - 1) * .5);
  double get _small => 50 * (1 + (big - 1) * .5);

  @override
  double get maxExtent => safe + _bar + _next + _pit + _tabs;
  @override
  double get minExtent => safe + _small + 4;

  @override
  bool shouldRebuild(_Top oldDelegate) => true;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    final c = context.c, room = maxExtent - minExtent, gone = min(shrinkOffset, room);
    // The filters shrink during the last stretch, right before they stay at the top.
    final small = part(gone, room - 120, room), tabs = mix(_tabs, _small, small);
    final top = maxExtent - gone - tabs - (1 - small) * 0;
    final see = 1 - part(gone, room * .1, room * .55);
    return ClipRect(
      clipper: const _OpenTop(),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(child: ColoredBox(color: c.page)),
          Positioned(
            left: 0,
            right: 0,
            top: safe - gone * .9,
            child: Opacity(
              opacity: see,
              child: Column(
                children: [
                  SizedBox(height: _bar, child: const _Who()),
                  SizedBox(height: _next, child: const _Next()),
                ],
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: top - _pit,
            height: _pit,
            child: Pit(key: pitKey, items: balls, onTap: onTap, onGrab: onGrab),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: top,
            height: tabs,
            child: ColoredBox(
              color: c.page,
              child: _Filters(show: show, counts: counts, onShow: onShow, small: small),
            ),
          ),
          // Nothing may show behind the phone's own bar.
          if (gone > room * .6)
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: safe + 5,
              child: ColoredBox(color: c.page),
            ),
          Positioned(
            left: 0,
            right: 0,
            top: top + tabs - 1,
            height: 1,
            child: ColoredBox(color: c.line.withValues(alpha: part(small, .8, 1))),
          ),
        ],
      ),
    );
  }
}

/// Cuts off at the bottom only, so that balls can fall in from above.
class _OpenTop extends CustomClipper<Rect> {
  const _OpenTop();
  @override
  Rect getClip(Size size) => Rect.fromLTRB(0, -400, size.width, size.height);
  @override
  bool shouldReclip(_OpenTop oldClipper) => false;
}

class _Who extends StatelessWidget {
  const _Who();

  @override
  Widget build(BuildContext context) {
    final c = context.c, app = context.app, store = context.store;
    return Padding(
      padding: const EdgeInsets.only(left: 20, right: 10),
      child: Row(
        children: [
          Expanded(
            child: ListenableBuilder(
              listenable: app.clock,
              builder: (_, _) => FitText(dateWays(app.clock.now), style: c.text(17, 600)),
            ),
          ),
          Builder(
            builder: (context) => IconBtn(
              Glyph.search,
              label: 'Search',
              onTap: () => openSearch(context, from: whereIs(context)),
            ),
          ),
          Builder(
            builder: (context) => IconBtn(
              Glyph.bell,
              label: store.hasNews ? 'Notifications, some are new' : 'Notifications',
              dot: store.hasNews,
              onTap: () => openNotices(context, from: whereIs(context)),
            ),
          ),
          const SizedBox(width: 4),
          const _Me(),
        ],
      ),
    );
  }
}

/// Your portrait. While the account is open it is there, and not here as well.
class _Me extends StatefulWidget {
  const _Me();

  @override
  State<_Me> createState() => _MeState();
}

class _MeState extends State<_Me> {
  /// Not disposed here: the closing account may still tell it something after a sign-out.
  final _away = ValueNotifier(false);

  @override
  Widget build(BuildContext context) => Press(
    label: 'Your account',
    give: .1,
    onTap: () => openAccount(context, from: () => whereIs(context)()?.deflate(5), away: _away),
    child: Padding(
      padding: const EdgeInsets.all(5),
      child: ValueListenableBuilder(
        valueListenable: _away,
        builder: (_, away, child) => Visibility.maintain(visible: !away, child: child!),
        child: const Face(me, size: 36),
      ),
    ),
  );
}

/// What comes next today: a ball that counts down, and the way into the meeting.
class _Next extends StatelessWidget {
  const _Next();

  @override
  Widget build(BuildContext context) {
    final c = context.c, app = context.app, store = context.store;
    return ListenableBuilder(
      listenable: app.clock,
      builder: (context, _) {
        final now = app.clock.now, hour = app.clock.hour, today = store.meetingsOn(now);
        final live = today.where((m) => m.start <= hour && hour < m.end).firstOrNull;
        final next = live ?? today.where((m) => m.start > hour).firstOrNull;
        if (next == null) return _free(context, now, hour);
        final left = next.start - hour, soon = live != null || left <= .25;
        final others = [
          for (final w in next.who)
            if (w != me) people[w]!.first,
        ];
        final who = others.length > 2 ? '${others.length} others' : others.join(' and ');
        final when = live != null
            ? 'Ends in ${lasts(next.end - hour)}'
            : left < 1
            ? 'Starts in ${lasts(left)}'
            : 'At ${hourText(next.start)}';
        return Builder(
          builder: (context) => Press(
            label: '${next.title}. $when${who.isEmpty ? '' : ', with $who'}',
            onTap: () => openMeeting(context, next, dayOf(now), from: whereIs(context)),
            give: .015,
            child: Padding(
              padding: const EdgeInsets.only(left: 20, right: 16),
              child: Row(
                spacing: 14,
                children: [
                  CountBall(
                    minutes: live != null ? null : (left * 60 - .05).ceil(),
                    at: hourText(next.start),
                    size: 54,
                  ),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 2,
                      children: [
                        Text(
                          next.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: c.text(18, 700, wide: 106),
                        ),
                        Text(
                          who.isEmpty ? when : '$when, with $who',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: c.text(14.5, 450, color: c.ink2),
                        ),
                      ],
                    ),
                  ),
                  if (soon) Btn('Join', small: true, onTap: () => joinCall(context, next)),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _free(BuildContext context, DateTime now, double hour) {
    final c = context.c, open = isWorkday(now) && hour < shuts - .5;
    return Padding(
      padding: const EdgeInsets.only(left: 20, right: 16),
      child: Row(
        spacing: 14,
        children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(
                  open ? 'Free until ${hourText(shuts)}' : 'No more meetings today',
                  style: c.text(18, 700, wide: 106),
                ),
                Text(
                  open ? 'Nothing else is planned.' : 'The next ones are in the calendar.',
                  style: c.text(14.5, 450, color: c.ink2),
                ),
              ],
            ),
          ),
          if (open)
            Builder(
              builder: (context) => Btn(
                'Book',
                kind: BtnKind.soft,
                small: true,
                onTap: () => newMeeting(context, from: screenRect(context)),
              ),
            ),
        ],
      ),
    );
  }
}

/// A white ball that shows how many minutes are left, with a red rim that shrinks.
class CountBall extends StatelessWidget {
  const CountBall({super.key, required this.minutes, required this.at, this.size = 54});

  /// Null: it runs right now.
  final int? minutes;
  final String at;
  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _CountPainter(minutes, at, context.c));
}

class _CountPainter extends CustomPainter {
  _CountPainter(this.minutes, this.at, this.c);
  final int? minutes;
  final String at;
  final Palette c;

  @override
  void paint(Canvas canvas, Size size) {
    final m = minutes, r = size.width / 2, middle = size.center(Offset.zero), near = m != null && m < 60;
    final live = m == null;
    if (near || live) {
      final box = Rect.fromCircle(center: middle, radius: r - 1.6);
      final line = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2;
      canvas
        ..drawOval(box, line..color = c.wash2)
        ..drawArc(box, -pi / 2, live ? 2 * pi : -2 * pi * m / 60, false, line..color = c.red);
    }
    final ball = near || live ? r - 6 : r - 2;
    paintBall(
      canvas,
      middle,
      ball,
      BallSkin('', live ? const Color(0xFFE22B20) : const Color(0xFFF4F4F0)),
      Turn.front,
      disc: 0,
      gloss: live ? 1 : .8,
    );
    final words = TextPainter(
      text: TextSpan(
        text: live
            ? 'Now'
            : near
            ? '$m'
            : at,
        style: c.text(
          live
              ? 13.5
              : near
              ? 21
              : 14.5,
          780,
          color: live ? const Color(0xFFFFFFFF) : const Color(0xFF131313),
          height: 1,
          wide: 108,
          track: -.02,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    words.paint(canvas, middle - Offset(words.width / 2, words.height / 2));
    words.dispose();
  }

  @override
  bool shouldRepaint(_CountPainter old) => old.minutes != minutes || old.at != at || old.c != c;
}

/// The filters, as large words. Scrolling makes them small.
class _Filters extends StatefulWidget {
  const _Filters({required this.show, required this.counts, required this.onShow, required this.small});
  final Show show;
  final Map<Show, int> counts;
  final ValueChanged<Show> onShow;
  final double small;

  @override
  State<_Filters> createState() => _FiltersState();
}

class _FiltersState extends State<_Filters> {
  final _keys = {for (final s in Show.values) s: GlobalKey()};

  void _pick(Show s) {
    if (s == widget.show) return;
    Feel.tick();
    widget.onShow(s);
    final at = _keys[s]!.currentContext;
    if (at != null) {
      Scrollable.ensureVisible(
        at,
        alignment: .12,
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c, size = mix(33, 19, widget.small);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        spacing: mix(18, 16, widget.small),
        children: [
          for (final s in Show.values)
            Press(
              key: _keys[s],
              label: '${s.label}, ${widget.counts[s]}',
              picked: s == widget.show,
              onTap: () => _pick(s),
              child: Sprung(
                value: s == widget.show ? 1 : 0,
                spring: Springs.snap,
                builder: (_, v, _) {
                  final color = Color.lerp(
                    c.night ? const Color(0xFF6B6B6B) : const Color(0xFF9A9A9A),
                    c.ink,
                    v.clamp(0, 1),
                  )!;
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 3,
                    children: [
                      Text(s.label, style: c.title(size, color: color)),
                      Padding(
                        padding: EdgeInsets.only(top: size * .1),
                        child: RollText('${widget.counts[s]}', style: c.text(size * .46, 700, color: color)),
                      ),
                    ],
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

/// The lists in this space. Only the first one has tickets.
class _Lists extends StatelessWidget {
  const _Lists();

  @override
  Widget build(BuildContext context) {
    final c = context.c, store = context.store;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Head(spaceName),
        for (final (i, s) in spaces.indexed)
          Press(
            onTap: () => s.real ? context.app.nav.go(Place.board) : store.say('${s.name} has no sample tickets yet'),
            give: .015,
            wash: 20,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 9, 20, 9),
              child: Row(
                spacing: 12,
                children: [
                  Rack(s.real ? 6 : s.count ?? 0, size: 46, first: 1 + 2 * i),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 2,
                      children: [
                        Text(s.name, style: c.text(17, 600)),
                        Text(switch (s.real ? store.tickets.length : s.count) {
                          null => s.kind,
                          final n => '${s.kind}, $n tickets',
                        }, style: c.text(14, 450, color: c.ink2)),
                      ],
                    ),
                  ),
                  AppIcon(Glyph.right, size: 18, color: c.ink3),
                ],
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(left: 74),
          child: WordBtn('Add a list', onTap: () => store.notYet('Making a new list')),
        ),
      ],
    );
  }
}

class _Latest extends StatelessWidget {
  const _Latest();

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Head('Latest'),
        for (final (who, what, where, opens) in news)
          Builder(
            builder: (context) => Press(
              onTap: () => follow(context, opens, from: Origin(whereIs(context), radius: 20)),
              give: .015,
              wash: 20,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 14,
                  children: [
                    Face(who, size: 40),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 2,
                        children: [
                          Text(what, style: c.text(16, 460, height: 1.35)),
                          RichWords(
                            '${people[who]!.first} in $where',
                            style: c.text(14, 450, color: c.ink2, height: 1.5),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
