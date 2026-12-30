import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/dates.dart';
import '../data/models.dart';
import '../data/sample.dart';
import '../data/store.dart';
import '../look/ball.dart';
import '../look/face.dart';
import '../look/feel.dart';
import '../look/fields.dart';
import '../look/glide.dart';
import '../look/grow.dart';
import '../look/icons.dart';
import '../look/month.dart';
import '../look/press.dart';
import '../look/spring.dart';
import '../look/words.dart';
import '../scope.dart';
import '../shell/composer.dart';
import '../theme.dart';
import 'due.dart';
import 'open.dart';
import 'row.dart';

/// Opens a ticket. Its ball flies from where it was into the page.
void openTicket(BuildContext context, int id, {Origin? from}) {
  final page = GlobalKey<_TicketPageState>();
  grow<void>(
    context,
    (_) => TicketPage(id, key: page),
    label: 'RW-$id',
    from: from,
    bar: (context, open) => Composer(
      open: open,
      label: 'Write a comment',
      hint: 'Comment, or @ someone',
      onSend: (text, _) => page.currentState?.post(text),
    ),
  );
}

/// Everything about one ticket. Each change is kept at once; there is no save button.
class TicketPage extends StatefulWidget {
  const TicketPage(this.id, {super.key});
  final int id;

  @override
  State<TicketPage> createState() => _TicketPageState();
}

enum _Part { people, priority, due }

class _TicketPageState extends State<TicketPage> {
  final _comments = GlobalKey();
  _Part? _open;
  String? _typed;

  /// The stage under the ball while it is dragged along the track.
  Stage? _over;

  Store get _store => context.app.store;
  void _set(Ticket Function(Ticket t) change) => _store.updateTicket(widget.id, change);

  void post(String body) {
    _store.comment(widget.id, body);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final at = _comments.currentContext;
      if (at != null && at.mounted) {
        Scrollable.ensureVisible(
          at,
          duration: const Duration(milliseconds: 420),
          curve: Curves.easeOutCubic,
          alignment: .3,
        );
      }
    });
  }

  void _toggle(_Part part) {
    Feel.tick();
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _open = _open == part ? null : part);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c, t = context.store.ticket(widget.id), today = context.app.clock.today;
    if (t == null) {
      return SafeArea(
        child: Nothing(
          title: 'RW-${widget.id} isn’t here',
          text: 'It may have been deleted.',
          action: 'Go back',
          onAction: () => Navigator.of(context).pop(),
        ),
      );
    }
    final media = MediaQuery.of(context), width = min(media.size.width, 680.0);
    final ink = inkOn(BallSkin.of(t.id).color), style = c.title(width < 350 ? 27 : 31, color: ink, height: 1.1);
    final words = TextPainter(
      text: TextSpan(text: (_typed ?? t.title).isEmpty ? ' ' : _typed ?? t.title, style: style),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout(maxWidth: media.size.width - 40);
    final high = words.height;
    words.dispose();

    final thisYear = today.year;
    String date(DateTime d) =>
        '${weekdays[d.weekday - 1].substring(0, 3)} ${shortDate(d)}${d.year == thisYear ? '' : ' ${d.year}'}';
    final value = c.text(16.5, 620);

    return CustomScrollView(
      primary: true,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        SliverPersistentHeader(
          pinned: true,
          delegate: _Top(
            ticket: t,
            stage: _over ?? t.stage,
            about: aboutTicket(t, today).where((a) => a.$1 != t.stage.label).map((a) => a.$1).join(', '),
            safe: media.padding.top,
            title: high,
            style: style,
            big: context.big,
            onTyped: (v) => setState(() => _typed = v),
            onTitle: (v) {
              setState(() => _typed = null);
              if (v.isNotEmpty) _set((t) => t.copyWith(title: v));
            },
          ),
        ),
        SliverToBoxAdapter(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
                    child: StageTrack(
                      id: t.id,
                      stage: t.stage,
                      onOver: (s) => setState(() => _over = s),
                      onPick: (s) {
                        setState(() => _over = null);
                        if (s != t.stage) _store.moveTo(t.id, s);
                      },
                    ),
                  ),
                  if (t.stage.next case final next?)
                    Padding(
                      padding: const EdgeInsets.only(left: 20),
                      child: WordBtn(
                        next == Stage.delivered ? 'Deliver it' : 'Move to ${next.label}',
                        onTap: () {
                          Feel.tick();
                          _store.moveTo(t.id, next);
                        },
                      ),
                    )
                  else
                    const SizedBox(height: 16),
                  const SizedBox(height: 8),
                  Fact(
                    name: 'People',
                    label: 'People: ${t.who.isEmpty ? 'nobody' : t.who.map((w) => people[w]!.name).join(', ')}. Change',
                    open: _open == _Part.people,
                    onTap: () => _toggle(_Part.people),
                    value: t.who.isEmpty
                        ? Text('Nobody yet', style: value.copyWith(color: c.ink3))
                        : Row(
                            mainAxisSize: MainAxisSize.min,
                            spacing: 10,
                            children: [
                              Faces(t.who, size: 30, ring: c.page),
                              if (t.who.length == 1)
                                Text(t.who.first == me ? 'You' : people[t.who.first]!.first, style: value),
                            ],
                          ),
                    below: FacePick(
                      from: team,
                      picked: t.who,
                      onToggle: (w) =>
                          _set((t) => t.copyWith(who: t.who.contains(w) ? ([...t.who]..remove(w)) : [...t.who, w])),
                    ),
                  ),
                  const Hairline(),
                  Fact(
                    name: 'Priority',
                    label: 'Priority: ${t.priority.label}. Change',
                    open: _open == _Part.priority,
                    onTap: () => _toggle(_Part.priority),
                    value: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 10,
                      children: [
                        Sprung(
                          value: 4.0 - t.priority.index,
                          builder: (_, v, _) =>
                              Bars(v, on: t.priority == Priority.urgent ? c.red : c.ink, off: c.wash2),
                        ),
                        SwapText(t.priority.label, style: value, align: Alignment.centerRight),
                      ],
                    ),
                    below: PriorityPick(
                      value: t.priority,
                      onPick: (p) => _set((t) => t.copyWith(priority: p)),
                    ),
                  ),
                  const Hairline(),
                  Fact(
                    name: 'Starts',
                    label: 'Starts: ${t.starts == null ? 'no date' : date(t.starts!)}. Change',
                    open: false,
                    onTap: () async {
                      final d = await askDate(context, label: 'Starts', value: t.starts, until: t.due);
                      if (d != null) _set((t) => t.copyWith(starts: () => d));
                    },
                    value: t.starts == null
                        ? Text('No date', style: value.copyWith(color: c.ink3))
                        : Text(date(t.starts!), style: value),
                  ),
                  const Hairline(),
                  Fact(
                    name: 'Due',
                    label: 'Due: ${t.due == null ? 'no date' : date(t.due!)}. Change',
                    open: _open == _Part.due,
                    onTap: () => _toggle(_Part.due),
                    value: t.due == null
                        ? Text('No date', style: value.copyWith(color: c.ink3))
                        : Text(
                            t.lateOn(today) ? '${date(t.due!)}, ${lateBy(t.due!, today)}' : date(t.due!),
                            style: t.lateOn(today) ? value.copyWith(color: c.red) : value,
                          ),
                    below: DuePick(
                      value: t.due,
                      from: t.starts,
                      onPick: (d) => _set((t) => t.copyWith(due: () => d)),
                    ),
                  ),
                  const Head('About', top: 28),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: QuietField(
                      value: t.about,
                      label: 'Description',
                      hint: 'What is this about?',
                      style: c.text(17, 440, height: 1.5),
                      onDone: (v) => _set((t) => t.copyWith(about: v)),
                    ),
                  ),
                  _Steps(
                    ticket: t,
                    onChanged: (steps) => _set((t) => t.copyWith(subtasks: steps)),
                  ),
                  Head('Comments', key: _comments, top: 28),
                  if (t.notes.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Text(
                        'Nobody has written anything yet.',
                        style: c.text(16, 440, color: c.ink2, height: 1.45),
                      ),
                    ),
                  GlideColumn(
                    children: [
                      for (final n in t.notes) _NoteRow(n, key: ValueKey('${n.by}${n.at.microsecondsSinceEpoch}')),
                    ],
                  ),
                  SizedBox(height: max(media.viewInsets.bottom, media.viewPadding.bottom) + 130),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Four choices, from loud to quiet.
class PriorityPick extends StatelessWidget {
  const PriorityPick({super.key, required this.value, required this.onPick});
  final Priority value;
  final ValueChanged<Priority> onPick;

  @override
  Widget build(BuildContext context) => Segments(
    value: value,
    onPick: onPick,
    options: [for (final p in Priority.values.reversed) (value: p, label: p.label, glyph: null)],
  );
}

/// The dates people mean most, and any other.
class DuePick extends StatelessWidget {
  const DuePick({super.key, required this.value, required this.onPick, this.from});
  final DateTime? value, from;
  final ValueChanged<DateTime?> onPick;

  @override
  Widget build(BuildContext context) {
    final c = context.c, soon = soonDates(context.app.clock.today);
    final other = value != null && !soon.any((s) => sameDay(s.$2, value!));
    Widget one(String text, bool picked, VoidCallback onTap) => Press(
      picked: picked,
      onTap: () {
        Feel.tick();
        onTap();
      },
      child: Sprung(
        value: picked ? 1 : 0,
        spring: Springs.snap,
        builder: (_, v, _) => Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
          decoration: ShapeDecoration(color: Color.lerp(c.wash, c.ink, v.clamp(0, 1)), shape: smooth(15)),
          child: Text(text, style: c.text(15.5, 600, color: Color.lerp(c.ink, c.page, v.clamp(0, 1)))),
        ),
      ),
    );
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final (name, d) in soon) one(name, value != null && sameDay(value!, d), () => onPick(d)),
        one(other ? shortDate(value!) : 'Another day', other, () async {
          final d = await askDate(context, label: 'Due', value: value, from: from);
          if (d != null) onPick(d);
        }),
        if (value != null) one('No date', false, () => onPick(null)),
      ],
    );
  }
}

class _Top extends SliverPersistentHeaderDelegate {
  _Top({
    required this.ticket,
    required this.stage,
    required this.about,
    required this.safe,
    required this.title,
    required this.style,
    required this.big,
    required this.onTyped,
    required this.onTitle,
  });

  final Ticket ticket;
  final Stage stage;
  final String about;
  final double safe, title, big;
  final TextStyle style;
  final ValueChanged<String> onTyped, onTitle;

  static const _bar = 58.0, _ball = 158.0;

  @override
  double get maxExtent => safe + _bar + title + 16 + 14 + max(_ball, 96 * big) + 2;
  @override
  double get minExtent => safe + _bar;
  @override
  bool shouldRebuild(_Top oldDelegate) => true;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    final c = context.c,
        skin = BallSkin.of(ticket.id),
        ink = inkOn(skin.color),
        wide = MediaQuery.sizeOf(context).width;
    final room = maxExtent - minExtent, gone = min(shrinkOffset, room), k = gone / room, now = maxExtent - gone;
    final see = 1 - part(k, .1, .62), quiet = ink.withValues(alpha: .78);

    // The ball rolls up into the bar while the page is scrolled.
    final size = mix(_ball, 34, Curves.easeInOut.transform(k));
    final at = Offset(mix(wide - 60, wide - 84, k), mix(maxExtent - _ball / 2 - 2, safe + _bar / 2, k));
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: barsOn(dark: ink.computeLuminance() > .5),
      child: ColoredBox(
        color: skin.color,
        child: Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            Positioned(
              left: 8,
              right: 8,
              top: safe + _bar - gone,
              child: IgnorePointer(
                ignoring: k > .4,
                child: Opacity(
                  opacity: see,
                  child: QuietField(
                    value: ticket.title,
                    label: 'Title',
                    oneLine: true,
                    style: style,
                    wash: ink.withValues(alpha: .14),
                    hintColor: quiet,
                    cursor: ink,
                    onChanged: onTyped,
                    onDone: onTitle,
                  ),
                ),
              ),
            ),
            Positioned(
              left: 20,
              right: _ball + 6,
              bottom: 24 - gone * .3,
              child: Opacity(
                opacity: see,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 3,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: SwapText(stage.label, style: c.title(23, color: ink)),
                    ),
                    Text(
                      about.isEmpty ? 'Stage ${stage.index + 1} of ${Stage.values.length}' : capital(about),
                      maxLines: 2,
                      style: c.text(15.5, 560, color: quiet, height: 1.3),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              left: at.dx - size / 2,
              top: now > 0 ? at.dy - size / 2 : 0,
              child: Landing(
                child: CustomPaint(
                  painter: _Floor(size, k),
                  child: SpinBall(skin, size: size),
                ),
              ),
            ),
            Positioned(
              left: 8,
              right: 6,
              top: safe,
              height: _bar,
              child: Row(
                children: [
                  IconBtn(Glyph.down, label: 'Close', color: ink, onTap: () => Navigator.of(context).pop()),
                  Expanded(
                    child: Stack(
                      alignment: Alignment.centerLeft,
                      children: [
                        Opacity(
                          opacity: 1 - part(k, .3, .6),
                          child: Text(ticket.code, style: c.text(17, 680, color: ink)),
                        ),
                        Opacity(
                          opacity: part(k, .72, 1),
                          child: Transform.translate(
                            offset: Offset(0, 12 * (1 - part(k, .72, 1))),
                            child: Padding(
                              padding: const EdgeInsets.only(right: 50),
                              child: ExcludeSemantics(
                                child: Text(
                                  ticket.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: c.text(17, 700, color: ink, wide: 106),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  _Copy('${ticket.code} ${ticket.title}', ink),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The shadow under the large ball.
class _Floor extends CustomPainter {
  _Floor(this.size, this.k);
  final double size, k;

  @override
  void paint(Canvas canvas, Size box) {
    if (k < .5) paintBallShadow(canvas, Offset(size / 2, size - 1), size / 2, up: size * k * 2);
  }

  @override
  bool shouldRepaint(_Floor old) => old.size != size || old.k != k;
}

/// Copies, then shows a tick for a moment.
class _Copy extends StatefulWidget {
  const _Copy(this.text, this.ink);
  final String text;
  final Color ink;

  @override
  State<_Copy> createState() => _CopyState();
}

class _CopyState extends State<_Copy> {
  bool _done = false;

  Future<void> _copy() async {
    Feel.tick();
    await Clipboard.setData(ClipboardData(text: widget.text));
    if (!mounted) return;
    setState(() => _done = true);
    await Future<void>.delayed(const Duration(milliseconds: 1600));
    if (mounted) setState(() => _done = false);
  }

  @override
  Widget build(BuildContext context) => Press(
    label: _done ? 'Copied' : 'Copy number and title',
    onTap: _copy,
    give: .12,
    child: SizedBox.square(
      dimension: 46,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Sprung(
            value: _done ? 0 : 1,
            spring: Springs.snap,
            builder: (_, v, child) => Transform.scale(scale: v.clamp(0, 1), child: child),
            child: AppIcon(Glyph.copy, color: widget.ink, size: 22),
          ),
          Tick(on: _done, color: widget.ink),
        ],
      ),
    ),
  );
}

/// The way of a ticket through its seven stages: a groove with its ball in it.
/// Drag the ball, or tap where it should go. At the end it drops into the pocket.
class StageTrack extends StatefulWidget {
  const StageTrack({super.key, required this.id, required this.stage, required this.onPick, required this.onOver});
  final int id;
  final Stage stage;
  final ValueChanged<Stage> onPick;
  final ValueChanged<Stage> onOver;

  @override
  State<StageTrack> createState() => _StageTrackState();
}

class _StageTrackState extends State<StageTrack> with TickerProviderStateMixin {
  static const _high = 54.0, _r = 22.0;
  late final _at = SpringValue(this, widget.stage.index.toDouble()), _roll = SpringValue(this, 0);
  double _step = 50;
  Stage? _near;

  @override
  void didUpdateWidget(StageTrack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.stage != widget.stage && _near == null) _go(widget.stage);
  }

  @override
  void dispose() {
    _at.dispose();
    _roll.dispose();
    super.dispose();
  }

  /// Rolls there, and ends with the number upright.
  void _go(Stage to, [double speed = 0]) {
    final way = (to.index - _at.value) * _step / _r, turns = ((_roll.value + way) / (2 * pi)).round();
    _at.to(to.index.toDouble(), speed: speed / _step);
    _roll.to(turns * 2 * pi, speed: speed / _r);
  }

  void _drag(double x) {
    final at = ((x - _high / 2) / _step).clamp(0.0, 6.0);
    _roll.jump(_roll.value + (at - _at.value) * _step / _r);
    _at.jump(at);
    final near = Stage.values[at.round()];
    if (near != _near) {
      if (_near != null) Feel.tick();
      _near = near;
      widget.onOver(near);
    }
  }

  void _drop([double speed = 0]) {
    final to = _near;
    if (to == null) return;
    _near = null;
    _go(to, speed);
    if (to == Stage.delivered && widget.stage != to) Feel.done();
    widget.onPick(to);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c, i = widget.stage.index;
    return Semantics(
      slider: true,
      label: 'Stage',
      value: '${widget.stage.label}, ${i + 1} of ${Stage.values.length}',
      increasedValue: i < 6 ? Stage.values[i + 1].label : null,
      decreasedValue: i > 0 ? Stage.values[i - 1].label : null,
      onIncrease: i < 6 ? () => widget.onPick(Stage.values[i + 1]) : null,
      onDecrease: i > 0 ? () => widget.onPick(Stage.values[i - 1]) : null,
      child: LayoutBuilder(
        builder: (context, room) {
          _step = (room.maxWidth - _high) / 6;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTapUp: (d) {
              final to = Stage.values[((d.localPosition.dx - _high / 2) / _step).round().clamp(0, 6)];
              if (to == widget.stage) return;
              Feel.tick();
              _go(to);
              widget.onPick(to);
            },
            onHorizontalDragStart: (d) {
              Feel.grab();
              _drag(d.localPosition.dx);
            },
            onHorizontalDragUpdate: (d) => _drag(d.localPosition.dx),
            onHorizontalDragEnd: (d) => _drop(d.primaryVelocity ?? 0),
            onHorizontalDragCancel: _drop,
            child: AnimatedBuilder(
              animation: Listenable.merge([_at, _roll]),
              builder: (_, _) => CustomPaint(
                size: Size(room.maxWidth, _high),
                painter: _TrackPainter(widget.id, _at.value, _roll.value, c),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _TrackPainter extends CustomPainter {
  _TrackPainter(this.id, this.at, this.roll, this.c);
  final int id;
  final double at, roll;
  final Palette c;

  @override
  void paint(Canvas canvas, Size size) {
    const r = _StageTrackState._r;
    final h = size.height, y = h / 2, step = (size.width - h) / 6, skin = BallSkin.of(id), x = h / 2 + at * step;
    double spot(int i) => h / 2 + i * step;
    final groove = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(h / 2));
    canvas
      ..drawRRect(groove, Paint()..color = c.wash)
      ..save()
      ..clipRRect(groove)
      // Where it has been.
      ..drawRRect(
        RRect.fromLTRBR(0, 0, x + h / 2, h, Radius.circular(h / 2)),
        Paint()..color = c.night && skin.color == ballColors[7] ? c.wash2 : skin.color.withValues(alpha: 1),
      )
      ..restore();
    for (var i = 0; i < 6; i++) {
      final passed = i < at, color = passed ? inkOn(skin.color).withValues(alpha: .55) : c.ink3.withValues(alpha: .55);
      canvas.drawCircle(Offset(spot(i), y), 3, Paint()..color = color);
    }
    // The last stop is a pocket.
    canvas
      ..drawCircle(Offset(spot(6), y), 21, Paint()..color = c.night ? const Color(0xFF000000) : const Color(0xFF131313))
      ..drawCircle(
        Offset(spot(6), y),
        21,
        Paint()
          ..color = c.night ? const Color(0x33FFFFFF) : const Color(0x00000000)
          ..style = PaintingStyle.stroke,
      );
    final deep = part(at, 5.55, 6);
    if (deep < 1) paintBallShadow(canvas, Offset(x, y + r - 1), r);
    paintBall(canvas, Offset(x, y), r * (1 - .2 * deep), skin, Turn.front.roll(roll), night: c.night);
    if (deep > 0) {
      canvas.drawCircle(Offset(x, y), r * (1 - .2 * deep) + .5, Paint()..color = Color.fromRGBO(0, 0, 0, .34 * deep));
    }
  }

  @override
  bool shouldRepaint(_TrackPainter old) => old.at != at || old.roll != roll || old.id != id || old.c != c;
}

class _Steps extends StatefulWidget {
  const _Steps({required this.ticket, required this.onChanged});
  final Ticket ticket;
  final ValueChanged<List<Subtask>> onChanged;

  @override
  State<_Steps> createState() => _StepsState();
}

class _StepsState extends State<_Steps> {
  final _text = TextEditingController();
  final _focus = FocusNode();

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _add() {
    final title = _text.text.trim();
    if (title.isEmpty) return _focus.unfocus();
    Feel.tick();
    widget.onChanged([...widget.ticket.subtasks, Subtask(title)]);
    _text.clear();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c, steps = widget.ticket.subtasks, done = widget.ticket.stepsDone;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Head(
          'Subtasks',
          top: 28,
          after: steps.isEmpty
              ? null
              : Row(
                  children: [
                    RollText('$done', style: c.text(16, 640)),
                    Text(' of ${steps.length}', style: c.text(16, 460, color: c.ink2)),
                  ],
                ),
        ),
        for (final (i, s) in steps.indexed)
          _Step(
            s,
            id: widget.ticket.id,
            onTap: () {
              s.done ? Feel.off() : Feel.on();
              widget.onChanged([for (final (j, x) in steps.indexed) i == j ? x.toggled() : x]);
            },
          ),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Row(
            children: [
              const SizedBox(width: 22),
              AppIcon(Glyph.plus, color: c.ink3, size: 22),
              const SizedBox(width: 16),
              Expanded(
                child: TextField(
                  controller: _text,
                  focusNode: _focus,
                  textInputAction: TextInputAction.done,
                  textCapitalization: TextCapitalization.sentences,
                  onEditingComplete: _add, // stays open for the next one
                  onTapOutside: (_) => _focus.unfocus(),
                  style: c.text(17, 460),
                  decoration: InputDecoration.collapsed(
                    hintText: 'Add a subtask',
                    hintStyle: c.text(17, 460, color: c.ink3),
                  ),
                ),
              ),
              ValueListenableBuilder(
                valueListenable: _text,
                builder: (_, v, _) => v.text.trim().isEmpty
                    ? const SizedBox.shrink()
                    : TapRegion(
                        groupId: EditableText,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: WordBtn('Add', onTap: _add),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// One step. Its small ball rolls into the ring when it is done.
class _Step extends StatelessWidget {
  const _Step(this.step, {required this.id, required this.onTap});
  final Subtask step;
  final int id;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Semantics(
      checked: step.done,
      child: Press(
        onTap: onTap,
        give: .015,
        wash: 18,
        child: Container(
          constraints: const BoxConstraints(minHeight: 50),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: Row(
            spacing: 14,
            children: [
              Sprung(
                value: step.done ? 1 : 0,
                builder: (_, v, _) => CustomPaint(size: const Size.square(26), painter: _StepPainter(id, v, c)),
              ),
              Expanded(
                child: StrikeText(step.title, struck: step.done, quiet: c.ink3, style: c.text(17, 480, height: 1.35)),
              ),
              if (step.who case final who?) Face(who, size: 28),
            ],
          ),
        ),
      ),
    );
  }
}

class _StepPainter extends CustomPainter {
  _StepPainter(this.id, this.v, this.c);
  final int id;
  final double v;
  final Palette c;

  @override
  void paint(Canvas canvas, Size size) {
    final at = size.center(Offset.zero);
    canvas
      ..drawCircle(
        at,
        11.5,
        Paint()..color = Color.lerp(c.page, c.night ? c.wash2 : const Color(0xFF131313), part(v, 0, .3))!,
      )
      ..drawCircle(
        at,
        11.5,
        Paint()
          ..color = Color.lerp(c.ink3.withValues(alpha: .6), const Color(0x00000000), part(v, 0, .3))!
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    if (v < .02) return;
    final way = 26 * (1 - v);
    canvas
      ..save()
      ..clipRect(Rect.fromLTRB(-16, -3, size.width + 6, size.height + 3));
    paintBall(
      canvas,
      at - Offset(way, 0),
      13,
      BallSkin('', BallSkin.of(id).color, mark: true),
      Turn.front.roll(-way / 13 * 2),
      disc: .68,
      night: c.night,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_StepPainter old) => old.v != v || old.c != c || old.id != id;
}

class _NoteRow extends StatelessWidget {
  const _NoteRow(this.note, {super.key});
  final Note note;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 13,
        children: [
          Face(note.by, size: 38),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    text: note.by == me ? 'You' : people[note.by]!.first,
                    children: [
                      TextSpan(
                        text: '  ${ago(note.at, context.app.clock.now)}',
                        style: c.text(14, 450, color: c.ink3),
                      ),
                    ],
                  ),
                  style: c.text(16, 680, height: 1.4),
                ),
                RichWords(note.body, style: c.text(17, 440, height: 1.45)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
