import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../data/dates.dart';
import '../data/models.dart';
import '../data/sample.dart';
import '../data/store.dart';
import '../look/ball.dart';
import '../look/face.dart';
import '../look/feel.dart';
import '../look/glide.dart';
import '../look/grow.dart';
import '../look/icons.dart';
import '../look/press.dart';
import '../look/spring.dart';
import '../look/swipe.dart';
import '../look/words.dart';
import '../scope.dart';
import '../shell/composer.dart';
import '../theme.dart';
import 'new_ticket.dart';
import 'open.dart';
import 'search.dart';
import 'ticket.dart';

/// The sign of a chat: a person, two people of a group, or the rack of a whole space.
class ChatFace extends StatelessWidget {
  const ChatFace(this.chat, {super.key, this.size = 54, this.ring});
  final Chat chat;
  final double size;

  /// The colour it lies on.
  final Color? ring;

  @override
  Widget build(BuildContext context) {
    final c = context.c, back = ring ?? c.page, who = chat.person;
    final Widget face;
    if (who != null) {
      face = Stack(
        children: [
          Positioned.fill(child: Face(who, size: 54)),
          if (chat.online)
            Positioned(
              right: 0,
              bottom: 0,
              width: 16,
              height: 16,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(0xFF17A565),
                  shape: BoxShape.circle,
                  border: Border.all(color: back, width: 2.5),
                ),
              ),
            ),
        ],
      );
    } else if (chat.space) {
      face = Center(child: Rack(chat.id == 's1' ? 6 : 3, size: 50, first: chat.id == 's1' ? 1 : 6));
    } else {
      face = Stack(
        children: [
          Positioned(right: 0, top: 1, child: Face(chat.people[1], size: 34)),
          Positioned(
            left: 0,
            bottom: 0,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: back, width: 2.5, strokeAlign: BorderSide.strokeAlignOutside),
                color: back,
              ),
              child: Face(chat.people[0], size: 35),
            ),
          ),
        ],
      );
    }
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: FittedBox(child: SizedBox.square(dimension: 54, child: face)),
      ),
    );
  }
}

/// All chats; the last one somebody wrote in comes first.
class ChatPage extends StatefulWidget {
  const ChatPage({super.key, required this.active});
  final bool active;

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final _scroll = ScrollController();
  late final _again = context.app.nav.again;

  @override
  void initState() {
    super.initState();
    _again.addListener(_toTop);
  }

  void _toTop() {
    if (!widget.active || !_scroll.hasClients) return;
    _scroll.animateTo(0, duration: const Duration(milliseconds: 420), curve: Curves.easeOutCubic);
  }

  @override
  void dispose() {
    _again.removeListener(_toTop);
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c, store = context.store, safe = MediaQuery.paddingOf(context).top;
    final order = [...chats]
      ..sort((a, b) {
        final x = store.talks[a.id]?.lastOrNull?.at, y = store.talks[b.id]?.lastOrNull?.at;
        if (x == null || y == null) return x == y ? 0 : (x == null ? 1 : -1);
        return y.compareTo(x);
      });
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: ListView(
          controller: _scroll,
          padding: EdgeInsets.only(top: safe + 4, bottom: MediaQuery.viewPaddingOf(context).bottom + 130),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 10, 12),
              child: SizedBox(
                height: 52 * context.big.clamp(1, 1.2),
                child: Row(
                  children: [
                    Expanded(
                      child: Semantics(header: true, child: Text('Chat', style: c.title(29))),
                    ),
                    Builder(
                      builder: (context) => IconBtn(
                        Glyph.search,
                        label: 'Search',
                        onTap: () => openSearch(context, from: whereIs(context)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            GlideColumn(
              children: [
                for (final (i, chat) in order.indexed) Arrive(key: ValueKey(chat.id), order: i, child: _ChatRow(chat)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ChatRow extends StatefulWidget {
  const _ChatRow(this.chat);
  final Chat chat;

  @override
  State<_ChatRow> createState() => _ChatRowState();
}

class _ChatRowState extends State<_ChatRow> {
  final _face = GlobalKey();

  void _open() => openChat(
    context,
    widget.chat.id,
    from: Origin(
      whereIs(context),
      radius: 20,
      flier: Flier(() => screenRect(_face.currentContext), (_) => FittedBox(child: ChatFace(widget.chat))),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final c = context.c, store = context.store, now = context.app.clock.now, chat = widget.chat;
    final last = store.talks[chat.id]?.lastOrNull, unread = store.unread[chat.id] ?? 0;
    final when = last == null
        ? null
        : switch (daysBetween(last.at, now)) {
            0 => hourText(hourOf(last.at)),
            1 => 'Yesterday',
            _ => shortDate(last.at),
          };
    final said = last == null
        ? 'No messages yet'
        : last.by == me
        ? 'You: ${last.body}'
        : chat.person == null
        ? '${people[last.by]!.first}: ${last.body}'
        : last.body;
    void turn() {
      Feel.done();
      unread > 0 ? store.readChat(chat.id) : store.unreadChat(chat.id);
    }

    return Semantics(
      customSemanticsActions: {CustomSemanticsAction(label: unread > 0 ? 'Mark as read' : 'Mark as unread'): turn},
      child: Swipe(
        onGo: turn,
        behind: (_, open, ready) => Transform.scale(
          scale: open * (ready ? 1.15 : .9),
          child: unread > 0
              ? AppIcon(Glyph.check, size: 26, color: ready ? c.ink : c.ink3, weight: 2.8)
              : _Count(1, color: ready ? c.red : c.ink3),
        ),
        child: Press(
          label: '${chat.name}${unread > 0 ? ', $unread unread' : ''}. $said${when == null ? '' : ', $when'}',
          onTap: _open,
          wash: 22,
          give: .015,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 11, 20, 11),
            child: Row(
              spacing: 14,
              children: [
                ChatFace(chat, key: _face),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 3,
                    children: [
                      Row(
                        spacing: 10,
                        children: [
                          Expanded(
                            child: Text(
                              chat.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: c.text(17, 640),
                            ),
                          ),
                          if (when != null)
                            Text(when, style: c.text(13.5, unread > 0 ? 660 : 460, color: unread > 0 ? c.red : c.ink3)),
                        ],
                      ),
                      Row(
                        spacing: 10,
                        children: [
                          Expanded(
                            child: ValueListenableBuilder(
                              valueListenable: store.typing,
                              builder: (_, typing, _) => typing == chat.id
                                  ? Row(
                                      spacing: 8,
                                      children: [
                                        Text(
                                          '${people[chat.people.first]!.first} is typing',
                                          style: c.text(15, 560, color: c.good),
                                        ),
                                        const HopBalls(size: 5),
                                      ],
                                    )
                                  : Text(
                                      said,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: unread > 0 ? c.text(15, 640) : c.text(15, 440, color: c.ink2),
                                    ),
                            ),
                          ),
                          Sprung(
                            value: unread > 0 ? 1 : 0,
                            spring: Springs.pop,
                            builder: (_, v, child) =>
                                v < .02 ? const SizedBox(height: 22) : Transform.scale(scale: max(0, v), child: child),
                            child: _Count(max(1, unread), color: c.red),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Count extends StatelessWidget {
  const _Count(this.n, {required this.color});
  final int n;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 22,
    height: 22,
    alignment: Alignment.center,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    child: Text(
      '$n',
      textScaler: TextScaler.noScaling,
      style: context.c.text(12.5, 760, color: context.c.page, height: 1),
    ),
  );
}

/// Three small balls that take turns to bounce.
class HopBalls extends StatefulWidget {
  const HopBalls({super.key, this.size = 9});
  final double size;

  @override
  State<HopBalls> createState() => _HopBallsState();
}

class _HopBallsState extends State<HopBalls> with SingleTickerProviderStateMixin {
  late final _run = AnimationController(vsync: this, duration: const Duration(milliseconds: 1050));

  @override
  void initState() {
    super.initState();
    if (!Springs.still) _run.repeat();
  }

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size(widget.size * 4.4, widget.size * 2.1),
    painter: _HopPainter(_run, widget.size / 2, context.c.night),
  );
}

class _HopPainter extends CustomPainter {
  _HopPainter(this.run, this.r, this.night) : super(repaint: run);
  final Animation<double> run;
  final double r;
  final bool night;

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < 3; i++) {
      final t = (run.value - i * .15) % 1, u = t / .52, up = u < 1 ? 4 * u * (1 - u) : 0.0;
      paintBall(
        canvas,
        Offset(r + i * r * 3.4, size.height - r - up * (size.height - 2 * r)),
        r,
        BallSkin('', ballColors[i]),
        Turn.front,
        disc: 0,
        night: night,
      );
    }
  }

  @override
  bool shouldRepaint(_HopPainter old) => old.night != night;
}

// ---------- one chat ----------

/// What the page of a chat and its bar have in common.
class _Talk {
  _Talk(this.chat);
  final Chat chat;

  /// What was typed but not sent, kept while the app is open.
  static final _drafts = <String, TextEditingController>{};
  TextEditingController get text => _drafts.putIfAbsent(chat.id, TextEditingController.new);

  final focus = FocusNode();

  /// The message you answer: who said it, and what.
  final to = ValueNotifier<(String, String)?>(null);
  final page = GlobalKey<_ChatRoomState>();

  void dispose() {
    focus.dispose();
    to.dispose();
  }
}

/// Opens a chat. The bar at the bottom becomes the place to write.
void openChat(BuildContext context, String id, {Origin? from}) {
  final talk = _Talk(context.app.store.chat(id));
  grow<void>(
    context,
    (_) => _ChatRoom(talk, key: talk.page),
    label: talk.chat.name,
    from: from,
    bar: (context, open) => ValueListenableBuilder(
      valueListenable: talk.to,
      builder: (context, to, _) => Composer(
        open: open,
        label: 'Message ${talk.chat.name}',
        hint: 'Message',
        text: talk.text,
        focus: talk.focus,
        from: talk.chat.people,
        onSend: (text, from) => talk.page.currentState?.send(text, from),
        above: to == null ? null : _Answering(to, onClose: () => talk.to.value = null),
        lead: IconBtn(
          Glyph.clip,
          label: 'Attach a file',
          color: context.c.barInk2,
          size: 48,
          icon: 22,
          onTap: () => context.app.store.notYet('Attaching files'),
        ),
      ),
    ),
  );
}

/// The message you answer, on top of what you write.
class _Answering extends StatelessWidget {
  const _Answering(this.to, {required this.onClose});
  final (String, String) to;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final (who, text) = to;
    return Arrive(
      from: const Offset(0, 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 8, 0),
        child: Row(
          spacing: 12,
          children: [
            AppIcon(Glyph.reply, size: 19, color: c.barInk2),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(who == me ? 'You' : people[who]!.first, style: c.text(14, 680, color: c.barInk)),
                  Text(
                    text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: c.text(14, 440, color: c.barInk2, height: 1.35),
                  ),
                ],
              ),
            ),
            IconBtn(Glyph.close, label: 'Don’t answer this', color: c.barInk2, size: 40, icon: 18, onTap: onClose),
          ],
        ),
      ),
    );
  }
}

class _ChatRoom extends StatefulWidget {
  const _ChatRoom(this._talk, {super.key});
  final _Talk _talk;

  @override
  State<_ChatRoom> createState() => _ChatRoomState();
}

class _ChatRoomState extends State<_ChatRoom> with TickerProviderStateMixin {
  _Talk get _talk => widget._talk;
  Chat get _chat => _talk.chat;
  late final Store _store = context.app.store;
  late final Nav _nav = context.app.nav;

  /// How far the times are pulled into view.
  late final _times = SpringValue(this, 0, spring: Springs.snap);

  /// Messages up to here have been on the screen; the others still have to arrive.
  late int _known = _store.talks[_chat.id]?.length ?? 0;
  Rect? _sentFrom;

  /// The message whose tools are open.
  int? _open;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _store
        ..toast.value = null
        ..readChat(_chat.id);
    });
  }

  @override
  void dispose() {
    _times.dispose();
    // The bar is still there for a moment.
    WidgetsBinding.instance.addPostFrameCallback((_) => _talk.dispose());
    super.dispose();
  }

  void send(String body, Rect? from) {
    _sentFrom = from;
    _store.send(_chat.id, body, to: _talk.to.value);
    _talk.to.value = null;
    setState(() => _open = null);
    _down();
  }

  void _down() {
    final list = PrimaryScrollController.maybeOf(_list.currentContext ?? context);
    if (list != null && list.hasClients && list.offset > 0) {
      list.animateTo(0, duration: const Duration(milliseconds: 380), curve: Curves.easeOutCubic);
    }
  }

  final _list = GlobalKey();

  void answer(Message m) {
    _talk.to.value = (m.by, m.body);
    _talk.focus.requestFocus();
    if (_open != null) setState(() => _open = null);
  }

  String _day(DateTime d) => switch (daysBetween(d, context.app.clock.now)) {
    0 => 'Today',
    1 => 'Yesterday',
    _ => longDate(d),
  };

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context), store = context.store;
    final talk = store.talks[_chat.id] ?? const <Message>[];
    final rest = max(media.viewInsets.bottom + 10, max(16.0, media.viewPadding.bottom + 8));
    return Column(
      children: [
        _RoomHead(_chat),
        Expanded(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: GestureDetector(
                excludeFromSemantics: true,
                onTap: () {
                  _talk.focus.unfocus();
                  if (_open != null) setState(() => _open = null);
                },
                child: ListenableBuilder(
                  listenable: Listenable.merge([_nav.slots, store.huddle, _nav.inHuddle]),
                  builder: (context, _) {
                    final call = store.huddle.value != null && !_nav.inHuddle.value;
                    final bar = max(62.0, _nav.bars.lastOrNull?.call()?.height ?? 0);
                    // It goes along with the keyboard, and gives way to a bar that gets higher.
                    return Sprung(
                      value: bar + 14 + (call ? 62 : 0),
                      spring: Springs.snap,
                      builder: (context, up, _) => talk.isEmpty
                          ? _empty(rest + up)
                          : Stack(
                              children: [
                                _messages(talk, rest + up),
                                Positioned(
                                  left: 0,
                                  right: 0,
                                  top: 0,
                                  height: 20,
                                  child: IgnorePointer(
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          begin: Alignment.topCenter,
                                          end: Alignment.bottomCenter,
                                          colors: [context.c.page, context.c.page.withValues(alpha: 0)],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _empty(double up) {
    final c = context.c;
    return Padding(
      padding: EdgeInsets.fromLTRB(24, 0, 24, up),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ChatFace(_chat, size: 76),
          const SizedBox(height: 18),
          Text('Nothing here yet', style: c.title(25)),
          const SizedBox(height: 6),
          Text('Say hello to ${_chat.name}.', style: c.text(16.5, 440, color: c.ink2, height: 1.45)),
          const SizedBox(height: 18),
        ],
      ),
    );
  }

  Widget _messages(List<Message> talk, double up) {
    final c = context.c;
    final lastMine = talk.lastIndexWhere((m) => m.by == me);
    return ListView.builder(
      key: _list,
      primary: true,
      reverse: true,
      physics: const AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics()),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.only(top: 14, bottom: up),
      itemCount: talk.length + 1,
      itemBuilder: (context, n) {
        if (n == 0) {
          return ValueListenableBuilder(
            key: const ValueKey('typing'),
            valueListenable: _store.typing,
            builder: (_, typing, _) => Fold(open: typing == _chat.id, child: _Typing(_chat.people.first)),
          );
        }
        final i = talk.length - n, m = talk[i];
        final first = i == 0 || talk[i - 1].by != m.by || !sameDay(talk[i - 1].at, m.at);
        final last = i == talk.length - 1 || talk[i + 1].by != m.by || !sameDay(talk[i + 1].at, m.at);
        final comes = i >= _known, from = comes && m.by == me ? _sentFrom : null;
        if (comes) {
          _known = i + 1;
          _sentFrom = null;
        }
        return Column(
          key: ValueKey(i),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (i == 0 || !sameDay(m.at, talk[i - 1].at))
              Padding(
                padding: const EdgeInsets.fromLTRB(0, 14, 0, 6),
                child: Text(
                  _day(m.at),
                  textAlign: TextAlign.center,
                  style: c.text(13.5, 620, color: c.ink3),
                ),
              ),
            _Said(
              m,
              chat: _chat,
              first: first,
              last: last,
              newest: i == lastMine,
              comes: comes,
              from: from,
              times: _times,
              open: _open == i,
              dim: _open != null && _open != i,
              onTap: () => setState(() => _open = null),
              onHold: () {
                Feel.grab();
                _talk.focus.unfocus();
                setState(() => _open = _open == i ? null : i);
              },
              onAnswer: () => answer(m),
              onHeart: () {
                m.hearts.contains(me) ? Feel.off() : Feel.on();
                _store.heart(_chat.id, i);
                if (_open != null) setState(() => _open = null);
              },
              onCopy: () {
                Feel.tick();
                Clipboard.setData(ClipboardData(text: m.body));
                setState(() => _open = null);
                _store.say('Copied');
              },
              onTicket: (from) {
                Feel.tick();
                setState(() => _open = null);
                newTicket(context, from: from, title: m.body);
              },
            ),
          ],
        );
      },
    );
  }
}

class _RoomHead extends StatelessWidget {
  const _RoomHead(this.chat);
  final Chat chat;

  @override
  Widget build(BuildContext context) {
    final c = context.c, store = context.app.store;
    return PullHandle(
      child: Container(
        color: c.page,
        padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top + 4, left: 6, right: 12, bottom: 8),
        child: Row(
          children: [
            IconBtn(Glyph.down, label: 'Back', onTap: () => Navigator.of(context).pop()),
            const SizedBox(width: 2),
            Landing(child: ChatFace(chat, size: 44)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      chat.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: c.text(18, 720, wide: 108, height: 1.25),
                    ),
                  ),
                  Text(
                    chat.about,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: c.text(14, 460, color: c.ink2, height: 1.35),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            ValueListenableBuilder(
              valueListenable: store.huddle,
              builder: (context, call, _) {
                // Once it runs, the strip above the bar is the huddle, and this button steps back.
                final here = call?.chat.id == chat.id;
                return ExcludeSemantics(
                  excluding: here,
                  child: IgnorePointer(
                    ignoring: here,
                    child: Sprung(
                      value: here ? 0 : 1,
                      spring: here ? Springs.snap : Springs.pop,
                      builder: (_, v, child) => Transform.scale(
                        scale: max(0, v),
                        child: Transform.rotate(angle: (1 - v) * -1.2, child: child),
                      ),
                      child: Press(
                        label: 'Start a huddle',
                        give: .12,
                        onTap: () {
                          Feel.on();
                          store.toggleHuddle(chat);
                        },
                        child: Container(
                          width: 48,
                          height: 48,
                          decoration: ShapeDecoration(color: c.wash, shape: smooth(18)),
                          child: Center(child: AppIcon(Glyph.head, size: 23, color: c.ink)),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// One message. Pull it to the right to answer it, to the left to see the times; tap it twice
/// to like it; hold it for more.
class _Said extends StatefulWidget {
  const _Said(
    this.m, {
    required this.chat,
    required this.first,
    required this.last,
    required this.newest,
    required this.comes,
    required this.from,
    required this.times,
    required this.open,
    required this.dim,
    required this.onTap,
    required this.onHold,
    required this.onAnswer,
    required this.onHeart,
    required this.onCopy,
    required this.onTicket,
  });

  final Message m;
  final Chat chat;

  /// First and last of a few messages in a row by the same person; the newest of your own.
  final bool first, last, newest;

  /// It is new and still has to arrive, from this place in the bar.
  final bool comes;
  final Rect? from;
  final SpringValue times;
  final bool open, dim;
  final VoidCallback onTap, onHold, onAnswer, onHeart, onCopy;
  final ValueChanged<Rect?> onTicket;

  @override
  State<_Said> createState() => _SaidState();
}

class _SaidState extends State<_Said> with TickerProviderStateMixin {
  late final _come = SpringValue(this, widget.comes && !Springs.still ? 0 : 1);
  late final _x = SpringValue(this, 0, exact: .3), _down = SpringValue(this, 0, spring: Springs.snap);
  late final Rect? _from = widget.from;
  final _bubble = GlobalKey();
  double _finger = 0;
  bool _ready = false;

  static const _far = 58.0;
  DateTime _tapped = DateTime(0);

  /// Counts the taps itself: a double-tap recognizer would hold up every single tap for a moment.
  void _tap() {
    final now = DateTime.now();
    if (now.difference(_tapped).inMilliseconds < 320) {
      _tapped = DateTime(0);
      widget.onHeart();
    } else {
      _tapped = now;
      if (widget.open || widget.dim) widget.onTap();
    }
  }

  @override
  void initState() {
    super.initState();
    _from;
    _come.to(1);
  }

  @override
  void dispose() {
    _come.dispose();
    _x.dispose();
    _down.dispose();
    super.dispose();
  }

  void _drag(double dx) {
    _finger += dx;
    if (_finger < 0) {
      _x.jump(0);
      widget.times.jump((-_finger / 86).clamp(0, 1.12));
      return;
    }
    widget.times.jump(0);
    _x.jump(_far * 1.5 * (1 - exp(-_finger / (_far * 1.5))));
    final ready = _x.value > _far * .84;
    if (ready == _ready) return;
    _ready = ready;
    ready ? Feel.ready() : Feel.unready();
  }

  void _end() {
    final go = _ready;
    _finger = 0;
    _ready = false;
    _x.to(0);
    widget.times.to(0);
    if (go) widget.onAnswer();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c, m = widget.m, mine = m.by == me, liked = m.hearts.isNotEmpty;
    final wide = min(MediaQuery.sizeOf(context).width, 720) * .78;
    final ink = mine ? c.page : c.ink, at = hourText(hourOf(m.at));
    const round = Radius.circular(21), tail = Radius.circular(7);
    final bubble = Container(
      key: _bubble,
      constraints: BoxConstraints(maxWidth: wide),
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
      decoration: ShapeDecoration(
        color: mine ? c.ink : c.wash,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.only(
            topLeft: round,
            topRight: round,
            bottomLeft: widget.last && !mine ? tail : round,
            bottomRight: widget.last && mine ? tail : round,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (m.to case (final who, final text)) ...[
            Text(who == me ? 'You' : people[who]!.first, style: c.text(13.5, 700, color: ink.withValues(alpha: .8))),
            Text(
              text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: c.text(14, 440, color: ink.withValues(alpha: .68), height: 1.35),
            ),
            Container(
              width: 34,
              height: 1.5,
              margin: const EdgeInsets.symmetric(vertical: 7),
              color: ink.withValues(alpha: .28),
            ),
          ],
          RichWords(
            m.body,
            style: c.text(16.5, 450, color: ink, height: 1.36),
            onTicket: (id, ball) => openTicket(
              context,
              id,
              from: Origin(
                whereIs(ball),
                radius: 12,
                color: BallSkin.of(id).color,
                flier: ballFlier(id, whereIs(ball)),
              ),
            ),
          ),
        ],
      ),
    );

    final body = Stack(
      clipBehavior: Clip.none,
      children: [
        AnimatedBuilder(
          animation: _down,
          child: bubble,
          builder: (_, child) => Transform.scale(
            scale: 1 - .035 * _down.value,
            alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
            child: child,
          ),
        ),
        Positioned(bottom: -19, left: mine ? 12 : null, right: mine ? null : 12, child: _Hearts(m.hearts.length)),
      ],
    );

    final row = Padding(
      padding: EdgeInsets.only(left: 14, right: 14, top: widget.first ? 12 : 3),
      child: Column(
        crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          if (!mine && widget.first && widget.chat.person == null)
            Padding(
              padding: const EdgeInsets.only(left: 50, bottom: 4),
              child: Text(people[m.by]!.first, style: c.text(13.5, 640, color: c.ink2)),
            ),
          Row(
            mainAxisAlignment: mine ? MainAxisAlignment.end : MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (!mine)
                Padding(
                  padding: const EdgeInsets.only(right: 7),
                  child: widget.last
                      ? ValueListenableBuilder(
                          valueListenable: context.app.store.typing,
                          // While the same person types, the portrait is down there.
                          builder: (_, typing, child) => Sprung(
                            value: typing == widget.chat.id && m.by == widget.chat.people.first ? 0 : 1,
                            spring: Springs.snap,
                            builder: (_, v, child) => Opacity(opacity: v.clamp(0, 1), child: child),
                            child: child,
                          ),
                          child: Face(m.by, size: 30),
                        )
                      : const SizedBox(width: 30),
                ),
              Flexible(child: body),
            ],
          ),
          Sprung(
            value: liked ? 1 : 0,
            builder: (_, v, _) => SizedBox(height: 18 * v.clamp(0, 1.2)),
          ),
          SpringSize(
            down: true,
            child: widget.open
                ? Arrive(
                    from: const Offset(0, -14),
                    child: Padding(
                      padding: EdgeInsets.only(top: 8, bottom: 8, left: mine ? 0 : 37),
                      child: _Tools(
                        liked: m.hearts.contains(me),
                        onHeart: widget.onHeart,
                        onAnswer: widget.onAnswer,
                        onCopy: widget.onCopy,
                        onTicket: () => widget.onTicket(screenRect(_bubble.currentContext)),
                      ),
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
          if (mine && widget.newest) _Seen(m, by: widget.chat.people),
        ],
      ),
    );

    return Semantics(
      container: true,
      label: '${mine ? 'You' : people[m.by]!.first}, $at: ${m.body}${liked ? '. Liked' : ''}',
      customSemanticsActions: {
        const CustomSemanticsAction(label: 'Answer'): widget.onAnswer,
        const CustomSemanticsAction(label: 'Like'): widget.onHeart,
        const CustomSemanticsAction(label: 'Copy'): widget.onCopy,
        const CustomSemanticsAction(label: 'Make a ticket of it'): () => widget.onTicket(null),
      },
      excludeSemantics: !widget.open,
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        excludeFromSemantics: true,
        onTap: _tap,
        onLongPressDown: (_) => _down.to(1),
        onLongPressCancel: () => _down.to(0, spring: Springs.pop),
        onLongPressStart: (_) {
          _down.to(0, spring: Springs.pop);
          widget.onHold();
        },
        onHorizontalDragUpdate: (d) => _drag(d.delta.dx),
        onHorizontalDragEnd: (_) => _end(),
        onHorizontalDragCancel: _end,
        child: AnimatedOpacity(
          opacity: widget.dim ? .3 : 1,
          duration: const Duration(milliseconds: 160),
          child: AnimatedBuilder(
            animation: Listenable.merge([_come, _x, widget.times]),
            child: row,
            builder: (_, child) {
              final t = _come.value, x = _x.value, pull = widget.times.value;
              return Align(
                alignment: Alignment.topCenter,
                heightFactor: t < 1 ? t.clamp(0, 1) : 1,
                child: _Flight(
                  t: t,
                  from: _from,
                  right: mine,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      if (x > 4)
                        Positioned(
                          left: mine ? null : x * .5 - 8,
                          right: mine ? 14 : null,
                          top: 0,
                          bottom: 0,
                          child: Center(
                            child: Opacity(
                              opacity: part(x, 8, _far * .8),
                              child: Transform.scale(
                                scale: _ready ? 1.2 : mix(.5, .95, part(x, 8, _far)),
                                child: AppIcon(Glyph.reply, size: 23, color: _ready ? c.ink : c.ink3, weight: 2.5),
                              ),
                            ),
                          ),
                        ),
                      Transform.translate(offset: Offset((mine ? -1 : 1) * x - 58 * pull, 0), child: child),
                      if (pull > .02)
                        Positioned(
                          right: 14 - 40 * (1 - min(1, pull)),
                          top: 0,
                          bottom: 0,
                          child: Center(
                            child: Opacity(
                              opacity: part(pull, .2, .9),
                              child: Text(at, style: c.text(13.5, 560, color: c.ink2)),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// A message on its way: out of the bar for your own, up from below for the others.
class _Flight extends SingleChildRenderObjectWidget {
  const _Flight({required this.t, required this.from, required this.right, super.child});
  final double t;
  final Rect? from;
  final bool right;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderFlight(this);
  @override
  void updateRenderObject(BuildContext context, _RenderFlight renderObject) => renderObject.w = this;
}

class _RenderFlight extends RenderProxyBox {
  _RenderFlight(this._w);
  _Flight _w;
  set w(_Flight v) {
    if (v.t == _w.t) return;
    _w = v;
    markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final k = 1 - _w.t, from = _w.from;
    if (k.abs() < .001) return super.paint(context, offset);
    if (from == null) return super.paint(context, offset + Offset(0, 40 * k));
    // The bar is where it was written; the bubble leaves from behind it.
    final here = localToGlobal(Offset(0, size.height)), dx = from.left - 20 - (size.width - from.width) * .5;
    super.paint(context, offset + Offset(min(0, dx - here.dx) * k * .6, (from.bottom - here.dy) * k));
  }
}

/// The likes of a message: a heart that pops up and throws a few small balls around.
class _Hearts extends StatefulWidget {
  const _Hearts(this.count);
  final int count;

  @override
  State<_Hearts> createState() => _HeartsState();
}

class _HeartsState extends State<_Hearts> with SingleTickerProviderStateMixin {
  late final _burst = AnimationController(vsync: this, duration: const Duration(milliseconds: 620), value: 1);

  @override
  void didUpdateWidget(_Hearts oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.count > oldWidget.count && !Springs.still) _burst.forward(from: 0);
  }

  @override
  void dispose() {
    _burst.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c, n = widget.count;
    return Sprung(
      value: n > 0 ? 1 : 0,
      spring: Springs.pop,
      builder: (_, v, child) => v < .02 ? const SizedBox.shrink() : Transform.scale(scale: max(0, v), child: child),
      child: CustomPaint(
        painter: _Burst(_burst, c.night),
        child: Container(
          height: 27,
          padding: const EdgeInsets.symmetric(horizontal: 7),
          decoration: ShapeDecoration(
            color: c.wash2,
            shape: StadiumBorder(
              side: BorderSide(color: c.page, width: 2.5, strokeAlign: BorderSide.strokeAlignOutside),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 4,
            children: [
              AppIcon(Glyph.heart, size: 15, color: c.red),
              if (n > 1) Text('$n', textScaler: TextScaler.noScaling, style: c.text(12.5, 700, height: 1)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Burst extends CustomPainter {
  _Burst(this.run, this.night) : super(repaint: run);
  final Animation<double> run;
  final bool night;

  @override
  void paint(Canvas canvas, Size size) {
    final t = run.value;
    if (t >= 1) return;
    final middle = size.center(Offset.zero);
    for (var i = 0; i < 7; i++) {
      // Thrown up in a fan, and pulled down again.
      final a = -pi / 2 + (i - 3) * .42, speed = 74.0 + 16 * (i.isEven ? 1 : 0);
      final at = middle + Offset(cos(a) * speed * t, sin(a) * speed * t + 90 * t * t);
      paintBall(
        canvas,
        at,
        3.6 * (1 - part(t, .55, 1)),
        BallSkin('', ballColors[i]),
        Turn.front,
        disc: 0,
        night: night,
      );
    }
  }

  @override
  bool shouldRepaint(_Burst old) => old.night != night;
}

/// What you can do with a message.
class _Tools extends StatelessWidget {
  const _Tools({
    required this.liked,
    required this.onHeart,
    required this.onAnswer,
    required this.onCopy,
    required this.onTicket,
  });
  final bool liked;
  final VoidCallback onHeart, onAnswer, onCopy, onTicket;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: c.bar,
        shape: smooth(20, c.night ? BorderSide(color: c.barLine) : BorderSide.none),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (i, (glyph, label, run)) in [
              (Glyph.heart, liked ? 'Take the heart back' : 'Like', onHeart),
              (Glyph.reply, 'Answer', onAnswer),
              (Glyph.copy, 'Copy', onCopy),
            ].indexed)
              Arrive(
                order: i,
                from: const Offset(0, 12),
                child: IconBtn(
                  glyph,
                  label: label,
                  size: 48,
                  icon: 22,
                  color: glyph == Glyph.heart && liked ? const Color(0xFFFF6B5E) : c.barInk,
                  onTap: run,
                ),
              ),
            Arrive(
              order: 3,
              from: const Offset(0, 12),
              child: Press(
                onTap: onTicket,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 12, 14, 12),
                  child: Text('Make a ticket', style: c.text(15.5, 640, color: c.barInk)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Under your newest message: sent, and then the people who have seen it.
class _Seen extends StatelessWidget {
  const _Seen(this.m, {required this.by});
  final Message m;
  final List<String> by;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.only(top: 6, right: 2),
      child: SizedBox(
        height: 18 * context.big,
        child: Semantics(
          label: m.seen ? 'Seen by ${by.map((w) => people[w]!.first).join(' and ')}' : 'Sent',
          excludeSemantics: true,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 4,
            children: [
              SwapText(
                m.seen ? 'Seen' : 'Sent',
                style: c.text(13, 560, color: c.ink3, height: 1.2),
                align: Alignment.centerRight,
              ),
              for (final (i, w) in by.take(3).indexed)
                Sprung(
                  value: m.seen ? 1 : 0,
                  spring: Springs.pop,
                  builder: (_, v, child) => v < .02
                      ? const SizedBox.shrink()
                      : Transform.translate(
                          offset: Offset(0, (i + 1) * -10 * (1 - v)),
                          child: Transform.scale(scale: max(0, v), child: child),
                        ),
                  child: Face(w, size: 17),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Typing extends StatelessWidget {
  const _Typing(this.who);
  final String who;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Semantics(
      label: '${people[who]!.first} is typing',
      liveRegion: true,
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          spacing: 7,
          children: [
            LiveFace(who, size: 30, eyes: const Offset(.3, 1)),
            Container(
              padding: const EdgeInsets.fromLTRB(17, 13, 17, 15),
              decoration: ShapeDecoration(
                color: c.wash,
                shape: const RoundedSuperellipseBorder(borderRadius: BorderRadius.all(Radius.circular(21))),
              ),
              child: const HopBalls(),
            ),
          ],
        ),
      ),
    );
  }
}
