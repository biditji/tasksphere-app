import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/semantics.dart';

import '../data/models.dart';
import '../data/sample.dart';
import '../look/ball.dart';
import '../look/face.dart';
import '../look/feel.dart';
import '../look/glide.dart';
import '../look/grow.dart';
import '../look/icons.dart';
import '../look/press.dart';
import '../look/spring.dart';
import '../scope.dart';
import '../shell/hand.dart';
import '../theme.dart';
import 'home.dart';
import 'new_ticket.dart';
import 'open.dart';
import 'row.dart';
import 'ticket.dart';
import 'tubes.dart';

enum _View {
  cards('Cards', Glyph.cards),
  tubes('Tubes', Glyph.tubes),
  list('List', Glyph.rows);

  const _View(this.label, this.glyph);
  final String label;
  final Glyph glyph;
}

enum _Only {
  all('All'),
  mine('Mine'),
  hot('Urgent'),
  late('Overdue');

  const _Only(this.label);
  final String label;

  bool keeps(Ticket t, DateTime today) => switch (this) {
    all => true,
    mine => t.who.contains(me),
    hot => t.hot,
    late => t.lateOn(today),
  };
}

/// All tickets of the list, by stage: as cards, as balls in tubes, or as one list.
class BoardPage extends StatefulWidget {
  const BoardPage({super.key, required this.active});
  final bool active;

  @override
  State<BoardPage> createState() => _BoardPageState();
}

class _BoardPageState extends State<BoardPage> {
  _View _view = _View.cards;
  _Only _only = _Only.all;
  final _cards = GlobalKey<_CardsState>();

  /// Where every ball was before the view changed, so that it can fly from there.
  Map<int, Rect> _from = const {};

  void _see(_View v) {
    if (v == _view) return;
    setState(() {
      _from = _view == _View.cards ? _cards.currentState?.balls() ?? const {} : const {};
      _view = v;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c, today = context.app.clock.today, all = context.store.tickets;
    final shown = [
      for (final t in all)
        if (_only.keeps(t, today)) t,
    ];
    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 14, 0),
            child: Row(
              spacing: 10,
              children: [
                Expanded(
                  child: Builder(
                    builder: (context) => Press(
                      label: 'List: ${spaces.first.name}. Change',
                      onTap: () => _pickList(context),
                      child: SizedBox(
                        height: 48,
                        child: Row(
                          spacing: 6,
                          children: [
                            Flexible(
                              child: Text(
                                spaces.first.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: c.text(17, 600),
                              ),
                            ),
                            AppIcon(Glyph.down, size: 16, color: c.ink),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                _Views(view: _view, onPick: _see),
              ],
            ),
          ),
          SizedBox(
            height: 44 * context.big.clamp(1, 1.25),
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 11),
              children: [
                for (final o in _Only.values)
                  WordTab(
                    o.label,
                    count: all.where((t) => o.keeps(t, today)).length,
                    on: o == _only,
                    onTap: () => setState(() => _only = o),
                  ),
              ],
            ),
          ),
          Expanded(
            child: AnimatedSwitcher(
              duration: Springs.still ? Duration.zero : const Duration(milliseconds: 240),
              reverseDuration: const Duration(milliseconds: 120),
              child: switch (_view) {
                _View.cards => _Cards(key: _cards, tickets: shown, active: widget.active),
                _View.tubes => Tubes(tickets: shown, active: widget.active, from: _from),
                _View.list => _Sections(tickets: shown),
              },
            ),
          ),
        ],
      ),
    );
  }

  void _pickList(BuildContext context) {
    final store = context.app.store;
    grow<void>(
      context,
      (context) => Tray(
        title: spaceName,
        pad: 8,
        children: [
          for (final (i, s) in spaces.indexed)
            Press(
              onTap: () {
                Navigator.of(context).pop();
                if (!s.real) store.say('${s.name} has no sample tickets yet');
              },
              wash: 18,
              give: .015,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  spacing: 14,
                  children: [
                    Rack(s.real ? 6 : s.count ?? 0, size: 44, first: 1 + 2 * i),
                    Expanded(child: Text(s.name, style: context.c.text(17, s.real ? 700 : 560))),
                    if (s.real) AppIcon(Glyph.check, size: 20, color: context.c.ink),
                  ],
                ),
              ),
            ),
        ],
      ),
      tray: true,
      label: 'Lists',
      from: Origin(whereIs(context), radius: 14),
    );
  }
}

/// A word that filters what is under it, with how many there are.
class WordTab extends StatelessWidget {
  const WordTab(this.text, {super.key, required this.on, required this.onTap, this.count, this.label});
  final String text;
  final String? label;
  final int? count;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Press(
      label: label ?? (count == null ? text : '$text, $count'),
      picked: on,
      onTap: () {
        if (!on) Feel.tick();
        onTap();
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9),
        child: Center(
          child: Sprung(
            value: on ? 1 : 0,
            spring: Springs.snap,
            builder: (_, v, _) {
              final color = Color.lerp(c.ink3, c.ink, v.clamp(0, 1))!;
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 3,
                children: [
                  Text(
                    text,
                    style: c.text(17.5, 660, color: color, wide: 100 + 8 * v.clamp(0, 1)),
                  ),
                  if (count != null) RollText('$count', style: c.text(11.5, 700, color: color)),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Three small icons; the black mark slides to the one you see.
class _Views extends StatelessWidget {
  const _Views({required this.view, required this.onPick});
  final _View view;
  final ValueChanged<_View> onPick;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return SizedBox(
      width: 3 * 42 + 6,
      height: 44,
      child: DecoratedBox(
        decoration: ShapeDecoration(color: c.wash, shape: smooth(16)),
        child: Stack(
          children: [
            Sprung(
              value: view.index.toDouble(),
              builder: (_, v, child) => Positioned(left: 3 + 42 * v, top: 3, bottom: 3, width: 42, child: child!),
              child: DecoratedBox(
                decoration: ShapeDecoration(color: c.ink, shape: smooth(13)),
              ),
            ),
            Positioned.fill(
              left: 3,
              right: 3,
              child: Row(
                children: [
                  for (final v in _View.values)
                    Press(
                      label: 'Show as ${v.label.toLowerCase()}',
                      picked: v == view,
                      give: .1,
                      onTap: () {
                        if (v != view) Feel.tick();
                        onPick(v);
                      },
                      child: SizedBox(
                        width: 42,
                        height: 44,
                        child: Center(child: AppIcon(v.glyph, size: 21, weight: 2, color: v == view ? c.page : c.ink2)),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Seven columns side by side. Hold a card to pick it up; bring it to an edge and the next column comes.
class _Cards extends StatefulWidget {
  const _Cards({super.key, required this.tickets, required this.active});
  final List<Ticket> tickets;
  final bool active;

  @override
  State<_Cards> createState() => _CardsState();
}

class _CardsState extends State<_Cards> with SingleTickerProviderStateMixin implements HandZone {
  static int _last = Stage.todo.index;
  PageController? _pages;
  double _fraction = 0;
  late final Nav _nav = context.app.nav;
  late final Ticker _ticker = createTicker(_tick);
  final _scrolls = {for (final s in Stage.values) s: ScrollController()};
  final _lists = {for (final s in Stage.values) s: GlobalKey()},
      _frames = {for (final s in Stage.values) s: GlobalKey()};
  final _balls = <int, GlobalKey>{};

  /// Where the held card would land: in which stage, and above how many others.
  Stage? _over;
  int _index = 0;
  Offset _finger = Offset.zero;
  Duration _before = Duration.zero, _edgeSince = Duration.zero;
  int _edge = 0;

  @override
  void initState() {
    super.initState();
    _nav.zones[Place.board] = this;
    _nav.hand.addListener(_handed);
  }

  @override
  void dispose() {
    if (_nav.zones[Place.board] == this) _nav.zones.remove(Place.board);
    _nav.hand.removeListener(_handed);
    _ticker.dispose();
    _pages?.dispose();
    for (final s in _scrolls.values) {
      s.dispose();
    }
    super.dispose();
  }

  /// Where the balls on the cards are right now.
  Map<int, Rect> balls() => {
    for (final e in _balls.entries)
      if (e.value.currentContext != null) e.key: ?screenRect(e.value.currentContext),
  };

  void _handed() {
    final hand = _nav.hand;
    if (hand.zone == this && hand.holds) {
      if (!_ticker.isActive) {
        _before = Duration.zero;
        _edge = 0;
        _ticker.start();
      }
    } else {
      if (_ticker.isActive) _ticker.stop();
      if (_over != null) setState(() => _over = null);
    }
  }

  // ---------- a card in the hand ----------

  @override
  bool hover(Offset at) {
    _finger = at;
    _aim();
    return true;
  }

  @override
  void leave() {}

  /// Finds the column and the place in it under the finger.
  void _aim() {
    if (!mounted) return;
    Stage? stage;
    for (final s in Stage.values) {
      final r = screenRect(_frames[s]!.currentContext);
      if (r != null && _finger.dx >= r.left - 6 && _finger.dx < r.right + 6) stage = s;
    }
    stage ??= _over;
    if (stage == null) return;
    final box = _lists[stage]!.currentContext?.findRenderObject();
    var index = 0;
    if (box is RenderGlide && box.attached) {
      final y = box.globalToLocal(_finger).dy, held = _nav.hand.id;
      final order = _shown(stage);
      var i = 0;
      box.visitChildren((child) {
        if (i >= order.length) return;
        final d = child.parentData! as GlideData;
        if (order[i].id != held && d.target! + (child as RenderBox).size.height / 2 < y) index++;
        i++;
      });
    }
    if (stage == _over && index == _index) return;
    if (_over != null) Feel.tick();
    setState(() {
      _over = stage;
      _index = index;
    });
  }

  @override
  Rect? drop(Offset at, Offset speed) {
    final hand = _nav.hand, id = hand.id!, to = _over;
    if (to == null) return null;
    if (hand.fresh) {
      final frame = screenRect(_frames[to]!.currentContext);
      _over = null;
      newTicket(
        context,
        from: Rect.fromCenter(center: Offset(frame?.center.dx ?? at.dx, at.dy), width: 60, height: 60),
        stage: to,
      );
      return Rect.zero;
    }
    final others = _shown(to).where((t) => t.id != id).toList();
    final above = _index < others.length ? others[_index].id : null;
    // It rests where the gap is; the card shows itself there once it has landed.
    final gap = _cardKeys[id]?.currentContext, rect = screenRect(gap);
    context.app.store.drop(id, to, above);
    Feel.tick();
    return rect;
  }

  final _cardKeys = <int, GlobalKey>{};

  /// Turns the page at the edges and scrolls near the top and the bottom.
  void _tick(Duration now) {
    final dt = (now - _before).inMicroseconds / 1e6;
    _before = now;
    if (_nav.hand.over != null || _finger == Offset.zero) return;
    final size = MediaQuery.sizeOf(context), pages = _pages!;
    final edge = _finger.dx < 30
        ? -1
        : _finger.dx > size.width - 30
        ? 1
        : 0;
    if (edge != _edge) {
      _edge = edge;
      _edgeSince = now;
    } else if (edge != 0 && now - _edgeSince > const Duration(milliseconds: 320)) {
      final to = (pages.page!.round() + edge).clamp(0, 6);
      _edgeSince = now + const Duration(milliseconds: 380);
      if (to != pages.page!.round()) {
        Feel.tick();
        pages.animateToPage(to, duration: const Duration(milliseconds: 380), curve: Curves.easeOutCubic);
      }
    }
    final s = _over;
    if (s == null || !_scrolls[s]!.hasClients) return;
    final frame = screenRect(_frames[s]!.currentContext);
    if (frame == null) return;
    final list = _scrolls[s]!.position;
    final up = part(_finger.dy, frame.top + 110, frame.top + 40),
        down = part(_finger.dy, size.height - 230, size.height - 140);
    final by = (down - up) * 620 * dt;
    if (by != 0) {
      list.jumpTo((list.pixels + by).clamp(list.minScrollExtent, list.maxScrollExtent));
      _aim();
    }
  }

  List<Ticket> _in(Stage s) => [
    for (final t in widget.tickets)
      if (t.stage == s) t,
  ];

  /// The cards of a column, with the held one where it would land.
  List<Ticket> _shown(Stage s) {
    final hand = _nav.hand, list = _in(s);
    if (_over == null || !hand.holds || hand.fresh) return list;
    final held = widget.tickets.where((t) => t.id == hand.id).firstOrNull;
    if (held == null) return list;
    list.removeWhere((t) => t.id == held.id);
    if (s == _over) list.insert(min(_index, list.length), held);
    return list;
  }

  void _grab(Ticket t, Offset at, BuildContext card) {
    final from = screenRect(card);
    if (from == null) return;
    final list = _in(t.stage);
    setState(() {
      _over = t.stage;
      _index = max(0, list.indexWhere((x) => x.id == t.id));
    });
    _finger = at;
    _nav.hand.grab(
      t.id,
      at,
      from: from,
      card: _CardFace(t, lifted: true),
      zone: this,
      back: (_, _) => screenRect(_cardKeys[t.id]?.currentContext),
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, room) {
      final fraction = room.maxWidth > 560 ? 330 / room.maxWidth : (room.maxWidth - 36) / room.maxWidth;
      if (fraction != _fraction) {
        _fraction = fraction;
        final old = _pages;
        _pages = PageController(viewportFraction: fraction, initialPage: _last);
        if (old != null) WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Rail(
            _pages!,
            onPick: (i) {
              Feel.tick();
              _pages!.animateToPage(i, duration: const Duration(milliseconds: 460), curve: Curves.easeOutCubic);
            },
          ),
          Expanded(
            child: ListenableBuilder(
              listenable: _nav.hand,
              builder: (context, _) => PageView.builder(
                key: ValueKey(_fraction),
                controller: _pages,
                clipBehavior: Clip.none,
                onPageChanged: (i) {
                  _last = i;
                  if (!_nav.hand.holds) Feel.tick();
                },
                itemCount: Stage.values.length,
                itemBuilder: (context, i) => _column(Stage.values[i]),
              ),
            ),
          ),
        ],
      );
    },
  );

  Widget _column(Stage s) {
    final c = context.c, list = _shown(s), held = _nav.hand.holds && !_nav.hand.fresh ? _nav.hand.id : null;
    final wanted = _nav.hand.fresh && _nav.hand.holds && _over == s;
    return Padding(
      key: _frames[s],
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 0, 6),
            child: Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    label: '${s.label}, ${_in(s).length} tickets',
                    excludeSemantics: true,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 4,
                      children: [
                        Flexible(
                          child: Text(
                            s.label,
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.fade,
                            style: c.title(29),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: RollText('${_in(s).length}', style: c.text(14, 700)),
                        ),
                      ],
                    ),
                  ),
                ),
                Builder(
                  builder: (context) => IconBtn(
                    Glyph.plus,
                    label: 'New ticket in ${s.label}',
                    onTap: () => newTicket(context, from: screenRect(context), stage: s),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              controller: _scrolls[s],
              clipBehavior: Clip.none,
              physics: held != null ? const NeverScrollableScrollPhysics() : null,
              padding: EdgeInsets.only(bottom: MediaQuery.viewPaddingOf(context).bottom + 130),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (wanted)
                    Arrive(
                      from: const Offset(0, -20),
                      child: Container(
                        height: 74,
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: ShapeDecoration(shape: smooth(22, BorderSide(color: c.ink, width: 2))),
                      ),
                    ),
                  if (list.isEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                      child: Text(
                        s == Stage.delivered ? 'Nothing delivered yet.' : 'Nothing here. Drop a card in, or add one.',
                        style: c.text(16, 440, color: c.ink2, height: 1.45),
                      ),
                    ),
                  GlideColumn(
                    key: _lists[s],
                    gap: 10,
                    children: [
                      for (final (i, t) in list.indexed)
                        Arrive(
                          key: ValueKey(t.id),
                          order: min(i, 6),
                          child: Visibility.maintain(
                            key: _cardKeys.putIfAbsent(t.id, GlobalKey.new),
                            visible: t.id != held,
                            child: Builder(
                              builder: (context) => _Card(
                                t,
                                ball: _balls.putIfAbsent(t.id, GlobalKey.new),
                                onHold: (at) => _grab(t, at, context),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Where you are on the board: a small ball that rolls along seven dots as the columns pass.
class _Rail extends StatelessWidget {
  const _Rail(this.pages, {required this.onPick});
  final PageController pages;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, room) {
      final step = min(30.0, (room.maxWidth - 48) / 6);
      return Semantics(
        label: 'Columns',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) => onPick(((d.localPosition.dx - 24) / step).round().clamp(0, 6)),
          child: AnimatedBuilder(
            animation: pages,
            builder: (context, _) => CustomPaint(
              size: Size(room.maxWidth, 34),
              painter: _RailPainter(
                pages.hasClients && pages.position.haveDimensions ? pages.page! : pages.initialPage.toDouble(),
                step,
                context.c,
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _RailPainter extends CustomPainter {
  _RailPainter(this.at, this.step, this.c);
  final double at, step;
  final Palette c;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    for (var i = 0; i < 7; i++) {
      canvas.drawCircle(Offset(24 + i * step, y), 3, Paint()..color = c.night ? c.wash2 : const Color(0xFFCFCFCF));
    }
    const r = 9.0;
    paintBall(canvas, Offset(24 + at * step, y), r, BallSkin.logo, Turn.front.roll(at * 2 * pi), night: c.night);
  }

  @override
  bool shouldRepaint(_RailPainter old) => old.at != at || old.step != step || old.c != c;
}

class _Card extends StatelessWidget {
  const _Card(this.ticket, {required this.ball, required this.onHold});
  final Ticket ticket;
  final GlobalKey ball;
  final ValueChanged<Offset> onHold;

  @override
  Widget build(BuildContext context) {
    final t = ticket, next = t.stage.next, about = aboutTicket(t, context.app.clock.today);
    void open() => openTicket(
      context,
      t.id,
      from: Origin(
        whereIs(context),
        radius: 22,
        color: context.c.wash,
        flier: ballFlier(t.id, () => screenRect(ball.currentContext)),
      ),
    );
    return Semantics(
      button: true,
      label: '${t.code}, ${t.title}. ${capital(about.map((a) => a.$1).join(', '))}',
      onTap: open,
      customSemanticsActions: {
        if (next != null)
          CustomSemanticsAction(label: 'Move to ${next.label}'): () => context.app.store.moveTo(t.id, next),
      },
      excludeSemantics: true,
      child: Press(
        onTap: open,
        onHold: onHold,
        give: .025,
        child: _CardFace(t, ball: ball),
      ),
    );
  }
}

class _CardFace extends StatelessWidget {
  const _CardFace(this.ticket, {this.ball, this.lifted = false});
  final Ticket ticket;
  final GlobalKey? ball;
  final bool lifted;

  @override
  Widget build(BuildContext context) {
    final c = context.c, t = ticket;
    final about = aboutTicket(t, context.app.clock.today, stage: false);
    final small = c.text(14, 560, color: c.ink2);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      decoration: ShapeDecoration(
        color: lifted && c.night ? c.wash2 : c.wash,
        shape: smooth(22),
        shadows: lifted ? [BoxShadow(color: c.shade, offset: const Offset(0, 14), blurRadius: 30)] : null,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          Ball.of(t.id, key: ball, size: 38),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Text(
                    t.title,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: c.text(17, 600, height: 1.25),
                  ),
                ),
                if (about.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text.rich(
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
                  ),
                if (t.who.isNotEmpty || t.subtasks.isNotEmpty || t.notes.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Row(
                      spacing: 14,
                      children: [
                        if (t.who.isNotEmpty) Faces(t.who, size: 26, ring: lifted && c.night ? c.wash2 : c.wash),
                        if (t.subtasks.isNotEmpty)
                          Row(
                            spacing: 5,
                            children: [
                              AppIcon(Glyph.steps, size: 17, color: c.ink2, weight: 2.3),
                              Text('${t.stepsDone} of ${t.subtasks.length}', style: small),
                            ],
                          ),
                        if (t.notes.isNotEmpty)
                          Row(
                            spacing: 5,
                            children: [
                              AppIcon(Glyph.chat, size: 16, color: c.ink2),
                              Text('${t.notes.length}', style: small),
                            ],
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Everything in one list, stage after stage.
class _Sections extends StatelessWidget {
  const _Sections({required this.tickets});
  final List<Ticket> tickets;

  @override
  Widget build(BuildContext context) {
    final c = context.c, today = context.app.clock.today;
    if (tickets.isEmpty) return const Nothing(title: 'Nothing here', text: 'No ticket fits this filter.');
    var n = 0;
    return ListView(
      padding: EdgeInsets.only(top: 6, bottom: MediaQuery.viewPaddingOf(context).bottom + 130),
      children: [
        for (final s in Stage.values)
          if (tickets.where((t) => t.stage == s).toList() case final list when list.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  Semantics(header: true, child: Text(s.label, style: c.title(23))),
                  RollText('${list.length}', style: c.text(12.5, 700)),
                ],
              ),
            ),
            GlideColumn(
              children: [
                for (final t in list..sort((a, b) => byUrgency(a, b, today)))
                  Arrive(key: ValueKey(t.id), order: min(n++, 10), child: TicketRow(t, stage: false)),
              ],
            ),
          ],
      ],
    );
  }
}
