import 'package:flutter/material.dart';

import '../data/dates.dart';
import '../data/models.dart';
import '../data/sample.dart';
import '../data/store.dart';
import '../look/ball.dart';
import '../look/feel.dart';
import '../look/glide.dart';
import '../look/grow.dart';
import '../look/icons.dart';
import '../look/press.dart';
import '../look/reveal.dart';
import '../look/spring.dart';
import '../scope.dart';
import '../shell/composer.dart';
import '../theme.dart';
import 'booking.dart';
import 'chat.dart';
import 'home.dart';
import 'meeting.dart';
import 'new_ticket.dart';
import 'open.dart';
import 'row.dart';
import 'ticket.dart';

/// What the page and its bar have in common.
class _Query {
  final text = TextEditingController();
  final focus = FocusNode();
  final page = GlobalKey<_SearchState>();

  void dispose() {
    text.dispose();
    focus.dispose();
  }
}

/// Finds anything: tickets, meetings, chats, places and things to do.
/// The bar at the bottom becomes the search field, right above the keyboard.
void openSearch(BuildContext context, {ValueGetter<Rect?>? from}) {
  final query = _Query();
  grow<void>(
    context,
    (_) => _Search(query, key: query.page),
    label: 'Search',
    from: from == null ? null : Origin(from, radius: 23),
    bar: (context, open) => Composer(
      open: open,
      label: 'Search',
      hint: 'Tickets, people, meetings',
      finds: true,
      from: const [],
      text: query.text,
      focus: query.focus,
      onSend: (_, _) => query.page.currentState?.openFirst(),
      lead: SizedBox.square(
        dimension: 48,
        child: Center(child: AppIcon(Glyph.search, size: 22, color: context.c.barInk2)),
      ),
    ),
  );
}

class _Hit {
  const _Hit(this.key, this.label, this.lead, this.open, {this.note, this.red});
  final String key, label;
  final String? note;

  /// Part of the note that asks for attention; it comes first.
  final String? red;
  final Widget lead;

  /// Opens it out of its row; the picture in the row travels along.
  final void Function(BuildContext row, ValueGetter<Rect?> lead) open;
}

class _Search extends StatefulWidget {
  const _Search(this.query, {super.key});
  final _Query query;

  @override
  State<_Search> createState() => _SearchState();
}

class _SearchState extends State<_Search> {
  _Query get _query => widget.query;
  final _first = GlobalKey<_HitRowState>();
  String _typed = '';

  @override
  void initState() {
    super.initState();
    _query.text.addListener(_changed);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _query.focus.requestFocus();
    });
  }

  void _changed() {
    if (_query.text.text.trim() == _typed) return;
    setState(() => _typed = _query.text.text.trim());
    final list = PrimaryScrollController.maybeOf(context);
    if (list != null && list.hasClients && list.offset > 0) list.jumpTo(0);
  }

  @override
  void dispose() {
    _query.text.removeListener(_changed);
    WidgetsBinding.instance.addPostFrameCallback((_) => _query.dispose());
    super.dispose();
  }

  void openFirst() => _first.currentState?.open();

  /// Closes the search and goes on from the page below it.
  void _leave(void Function(BuildContext context) then) {
    final to = Navigator.of(context)..pop();
    then(to.context);
  }

  List<(String, List<_Hit>)> _find(BuildContext context) {
    final store = context.store, clock = context.app.clock, c = context.c;
    final q = _typed.toLowerCase(), code = q.replaceAll(' ', '');
    bool fits(String s) => q.isEmpty || s.toLowerCase().contains(q);

    // An exact number first, then titles that start with the words, then the rest.
    int near(Ticket t) => 'rw-${t.id}' == code || '${t.id}' == code
        ? 0
        : t.title.toLowerCase().startsWith(q)
        ? 1
        : 2;
    final tickets = q.isEmpty
        ? ([
            for (final t in store.mine)
              if (t.hot) t,
          ]..sort((a, b) => byUrgency(a, b, clock.today))).take(5)
        : ([
            for (final t in store.tickets)
              if (t.matches(q)) t,
          ]..sort((a, b) => near(a) != near(b) ? near(a) - near(b) : a.id - b.id)).take(8);
    _Hit ticket(Ticket t) {
      final about = aboutTicket(t, clock.today), red = about.where((a) => a.$2).map((a) => a.$1);
      final rest = about.where((a) => !a.$2).map((a) => a.$1).join(', ');
      return _Hit(
        't${t.id}',
        t.title,
        Ball.of(t.id, size: 40),
        (row, ball) => openTicket(row, t.id, from: Origin(whereIs(row), radius: 20, flier: ballFlier(t.id, ball))),
        red: red.isEmpty ? null : capital(red.join(', ')),
        note: rest.isEmpty ? (red.isEmpty ? t.stage.label : null) : (red.isEmpty ? capital(rest) : rest),
      );
    }

    // The next time each meeting takes place, within four weeks.
    final meetings = <String, _Hit>{};
    for (var i = 0; i < 28 && q.isNotEmpty; i++) {
      final day = addDays(clock.today, i);
      for (final m in store.meetingsOn(day)) {
        if (!fits(m.title) || (i == 0 && m.end <= clock.hour)) continue;
        meetings[m.id] ??= _Hit(
          'm${m.id}',
          m.title,
          _Sign(Glyph.calendar),
          (row, _) => openMeeting(row, m, day, from: whereIs(row)),
          note: '${capital(nearDay(day, clock.today))}, ${hourText(m.start)}',
        );
      }
    }

    final rooms = [
      if (q.isNotEmpty)
        for (final x in chats)
          if (fits(x.name))
            _Hit(
              'c${x.id}',
              x.name,
              ChatFace(x, size: 44),
              (row, face) => openChat(
                row,
                x.id,
                from: Origin(whereIs(row), radius: 20, flier: Flier(face, (_) => FittedBox(child: ChatFace(x)))),
              ),
              note: x.about,
            ),
    ];

    final look = c.night ? 'Switch to day' : 'Switch to night';
    final actions = [
      if (fits('New ticket'))
        _Hit('new', 'New ticket', _Sign(Glyph.plus), (_, _) => _leave((context) => newTicket(context))),
      if (fits('Book a meeting'))
        _Hit('book', 'Book a meeting', _Sign(Glyph.clock), (_, _) => _leave((context) => newMeeting(context))),
      if (fits(look))
        _Hit('look', look, _Sign(c.night ? Glyph.sun : Glyph.moon), (_, lead) {
          final at = lead()?.center ?? Offset.zero, to = c.night ? Look.day : Look.night;
          LookReveal.of(context).turn(at, () => store.setLook(to));
        }),
    ];
    final places = [
      for (final p in Place.values)
        if (fits(p.label))
          _Hit(
            'p${p.name}',
            p.label,
            _Sign(p.glyph),
            (_, _) => _leave((context) {
              if (context.app.nav.place.value != p) context.app.nav.go(p);
            }),
          ),
    ];

    final found = [for (final t in tickets) ticket(t)];
    return [
      if (q.isEmpty) ...[
        ('Urgent and high', found),
        ('Actions', actions),
        ('Go to', places),
      ] else ...[
        ('Tickets', found),
        ('Meetings', [...meetings.values]),
        ('Chats', rooms),
        ('Go to', places),
        ('Actions', actions),
      ],
    ]..removeWhere((g) => g.$2.isEmpty);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c, media = MediaQuery.of(context), groups = _find(context);
    var n = 0;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: ListView(
          primary: true,
          physics: const AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics()),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: EdgeInsets.only(
            top: media.padding.top + 4,
            bottom: media.viewInsets.bottom + media.viewPadding.bottom + 110,
          ),
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 6, right: 20),
              child: Row(
                children: [
                  IconBtn(Glyph.down, label: 'Close', onTap: () => Navigator.of(context).pop()),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Semantics(header: true, child: Text('Search', style: c.title(24))),
                  ),
                ],
              ),
            ),
            GlideColumn(
              children: [
                if (groups.isEmpty)
                  Arrive(
                    key: const ValueKey('nothing'),
                    child: Nothing(
                      title: 'Nothing found',
                      text: 'There is no “$_typed” here. You can also type a number, such as 16.',
                      action: 'Make it a new ticket',
                      onAction: () => _leave((context) => newTicket(context, title: capital(_typed))),
                    ),
                  ),
                for (final (i, (name, hits)) in groups.indexed) ...[
                  Head(name, key: ValueKey('g$name'), top: i == 0 ? 18 : 28),
                  for (final h in hits)
                    KeyedSubtree(
                      key: ValueKey(h.key),
                      child: _HitRow(h, _typed, key: n++ == 0 ? _first : null),
                    ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The picture of something that has none of its own.
class _Sign extends StatelessWidget {
  const _Sign(this.glyph);
  final Glyph glyph;

  @override
  Widget build(BuildContext context) => Container(
    width: 42,
    height: 42,
    alignment: Alignment.center,
    decoration: ShapeDecoration(color: context.c.wash, shape: smooth(15)),
    child: AppIcon(glyph, size: 21, color: context.c.ink),
  );
}

class _HitRow extends StatefulWidget {
  const _HitRow(this.hit, this.typed, {super.key});
  final _Hit hit;
  final String typed;

  @override
  State<_HitRow> createState() => _HitRowState();
}

class _HitRowState extends State<_HitRow> {
  final _lead = GlobalKey();

  void open() {
    Feel.tick();
    widget.hit.open(context, () => screenRect(_lead.currentContext));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c, h = widget.hit;
    return Press(
      onTap: open,
      wash: 20,
      give: .015,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
        child: Row(
          spacing: 14,
          children: [
            SizedBox.square(
              dimension: 44,
              child: Center(
                child: KeyedSubtree(key: _lead, child: h.lead),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  _Marked(h.label, widget.typed),
                  if (h.note != null || h.red != null)
                    Text.rich(
                      TextSpan(
                        children: [
                          if (h.red != null)
                            TextSpan(
                              text: '${h.red}${h.note == null ? '' : ', '}',
                              style: c.text(14, 640, color: c.red, height: 1.35),
                            ),
                          TextSpan(text: h.note ?? ''),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: c.text(14, 450, color: c.ink2, height: 1.35),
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

/// The part you typed is strong, the rest steps back.
class _Marked extends StatelessWidget {
  const _Marked(this.text, this.typed);
  final String text, typed;

  @override
  Widget build(BuildContext context) {
    final c = context.c, at = typed.isEmpty ? -1 : text.toLowerCase().indexOf(typed.toLowerCase());
    final to = at + typed.length;
    return Text.rich(
      at < 0
          ? TextSpan(text: text)
          : TextSpan(
              children: [
                TextSpan(text: text.substring(0, at)),
                TextSpan(text: text.substring(at, to), style: c.text(17, 780, height: 1.25)),
                TextSpan(text: text.substring(to)),
              ],
            ),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: at < 0 ? c.text(17, 580, height: 1.25) : c.text(17, 480, color: c.ink2, height: 1.25),
    );
  }
}
