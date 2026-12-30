import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/sample.dart';
import '../data/store.dart';
import '../look/face.dart';
import '../look/feel.dart';
import '../look/grow.dart';
import '../look/icons.dart';
import '../look/press.dart';
import '../look/spring.dart';
import '../look/words.dart';
import '../scope.dart';
import '../shell/slot.dart';
import '../theme.dart';
import 'chat.dart';

const _room = Color(0xFF131313), _light = Color(0xFFFAFAF7), _soft = Color(0xFFA3A3A0), _key = Color(0xFF2C2C2C);
const _love = Color(0xFFFF5A4E);

/// Opens the running huddle. The room grows out of its strip and shrinks back into it.
void openHuddle(BuildContext context, {ValueGetter<Rect?>? from}) {
  final nav = context.app.nav, store = context.app.store, start = from?.call();
  if (nav.inHuddle.value || store.huddle.value == null) return;
  nav.inHuddle.value = true;
  grow<void>(
    context,
    (_) => const _Room(),
    label: 'Huddle',
    color: _room,
    // The strip has gone while the room is open, and is back in its place as soon as it closes.
    from: Origin(
      () => nav.inHuddle.value ? start : from?.call(),
      radius: 20,
      color: context.c.bar,
      same: () => store.huddle.value != null,
    ),
  );
}

class _Room extends StatefulWidget {
  const _Room();

  @override
  State<_Room> createState() => _RoomState();
}

class _RoomState extends State<_Room> {
  static final _chance = Random();
  late final Store _store = context.app.store;
  late final Nav _nav = context.app.nav;
  late final Chat _chat = _store.huddle.value!.chat;

  /// Who talks right now. Nobody is really there yet, so they take turns.
  late final _voice = ValueNotifier<String?>(_chat.people.first);
  final _stage = GlobalKey<_StageState>(), _heart = GlobalKey();
  Animation<double>? _open;
  Timer? _turn;

  @override
  void initState() {
    super.initState();
    _store.huddle.addListener(_ended);
    _next();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_open != null) return;
    _open = ModalRoute.of(context)?.animation?..addStatusListener(_status);
  }

  void _status(AnimationStatus s) {
    if (s == AnimationStatus.reverse) _nav.inHuddle.value = false;
  }

  void _ended() {
    if (_store.huddle.value == null && mounted && (ModalRoute.of(context)?.isCurrent ?? false)) {
      Navigator.of(context).pop();
    }
  }

  void _next() {
    _turn = Timer(Duration(milliseconds: 2600 + _chance.nextInt(3400)), () {
      final others = [..._chat.people]..remove(_voice.value);
      _voice.value = others.isEmpty ? null : others[_chance.nextInt(others.length)];
      _next();
    });
  }

  @override
  void dispose() {
    _turn?.cancel();
    _open?.removeStatusListener(_status);
    _store.huddle.removeListener(_ended);
    _voice.dispose();
    WidgetsBinding.instance.addPostFrameCallback((_) => _nav.inHuddle.value = false);
    super.dispose();
  }

  void _love() {
    Feel.tick();
    _stage.currentState?.love(screenRect(_heart.currentContext));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c, media = MediaQuery.of(context);
    return AnnotatedRegion(
      value: barsOn(dark: true),
      child: Padding(
        padding: EdgeInsets.only(top: media.padding.top + 4, bottom: max(18, media.viewPadding.bottom + 14)),
        child: Column(
          children: [
            PullHandle(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(6, 0, 20, 8),
                child: Row(
                  children: [
                    IconBtn(
                      Glyph.down,
                      label: 'Make it small',
                      color: _light,
                      onTap: () => Navigator.of(context).pop(),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _chat.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: c.text(18, 720, color: _light, wide: 108, height: 1.25),
                          ),
                          CallTime(style: c.text(14.5, 540, color: _soft, height: 1.35)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(child: _Stage(_chat, _voice, key: _stage)),
            ValueListenableBuilder(
              valueListenable: _store.huddle,
              builder: (_, call, _) => ValueListenableBuilder(
                valueListenable: _voice,
                builder: (_, who, _) => Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
                  child: SwapText(
                    call?.muted ?? false
                        ? 'You are muted. Hold the microphone to talk.'
                        : who == null
                        ? 'You and ${people[_chat.people.first]!.first}'
                        : '${people[who]!.first} is talking',
                    style: c.text(15.5, 560, color: _soft, height: 1.3),
                    align: Alignment.center,
                  ),
                ),
              ),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: 12,
                  children: [
                    const _Mic(),
                    IconBtn(
                      Glyph.heart,
                      key: _heart,
                      label: 'Send a heart',
                      color: _light,
                      fill: _key,
                      size: 62,
                      icon: 26,
                      onTap: _love,
                    ),
                    IconBtn(
                      Glyph.chat,
                      label: 'Open the chat',
                      color: _light,
                      fill: _key,
                      size: 62,
                      icon: 26,
                      onTap: () {
                        final to = Navigator.of(context);
                        to.pop();
                        openChat(to.context, _chat.id);
                      },
                    ),
                    Press(
                      label: 'Leave the huddle',
                      give: .08,
                      onTap: () {
                        Feel.off();
                        _store.toggleHuddle(_chat);
                      },
                      child: Container(
                        width: 92,
                        height: 62,
                        decoration: ShapeDecoration(color: const Color(0xFFD6241A), shape: smooth(31)),
                        child: const Center(child: AppIcon(Glyph.leave, size: 28, color: Color(0xFFFFFFFF))),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The microphone: tap it to mute yourself; while muted, hold it to talk for a moment.
class _Mic extends StatefulWidget {
  const _Mic();

  @override
  State<_Mic> createState() => _MicState();
}

class _MicState extends State<_Mic> {
  late final Store _store = context.app.store;
  bool _lent = false;

  void _turn() {
    (_store.huddle.value?.muted ?? false) ? Feel.on() : Feel.off();
    _store.toggleMute();
  }

  void _lend(bool on) {
    if (on ? !(_store.huddle.value?.muted ?? false) : !_lent) return;
    _lent = on;
    _turn();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: _store.huddle,
    builder: (_, call, _) {
      final muted = call?.muted ?? false;
      return Semantics(
        button: true,
        label: muted ? 'Turn your microphone on' : 'Mute yourself',
        excludeSemantics: true,
        onTap: _turn,
        child: GestureDetector(
          excludeFromSemantics: true,
          onTap: _turn,
          onLongPressStart: (_) => _lend(true),
          onLongPressEnd: (_) => _lend(false),
          onLongPressCancel: () => _lend(false),
          child: Sprung(
            value: muted ? 1 : 0,
            spring: Springs.pop,
            builder: (_, v, _) => Container(
              width: 62,
              height: 62,
              decoration: ShapeDecoration(
                color: Color.lerp(_key, _light, v.clamp(0, 1)),
                shape: smooth(31 - 10 * v.clamp(0.0, 1.0)),
              ),
              child: Center(
                child: Transform.rotate(
                  angle: (v < .5 ? v : v - 1) * .9,
                  child: AppIcon(
                    v < .5 ? Glyph.mic : Glyph.micOff,
                    size: 27,
                    color: Color.lerp(_light, _room, v.clamp(0, 1))!,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

// ---------- the people in the room ----------

class _Guest {
  _Guest(this.who, this.at, this.phase);
  final String who;

  /// So that they do not all blink and sway at once.
  final double phase;
  Offset at, v = const Offset(0, -760), eyes = Offset.zero;
  double r = 14, lean = 0, voice = 0;
  bool held = false, inside = false;
}

class _Heart {
  _Heart(this.at, this.v, this.size, this.phase);
  Offset at, v;
  final double size, phase;
  double age = 0;
  static const life = 2.1;
}

/// Everyone floats in the room like balls without gravity: whoever talks comes to the middle and
/// grows, the others make room and look there. You can take them and throw them around.
class _Stage extends StatefulWidget {
  const _Stage(this.chat, this.voice, {super.key});
  final Chat chat;
  final ValueNotifier<String?> voice;

  @override
  State<_Stage> createState() => _StageState();
}

class _StageState extends State<_Stage> with SingleTickerProviderStateMixin {
  static final _chance = Random();
  late final _tick = createTicker(_step);
  final _frame = ValueNotifier(0);
  final _guests = <_Guest>[], _hearts = <_Heart>[];

  /// The one in the middle comes first; whoever talks next changes places with them.
  late final List<String> _order = [...widget.chat.people, me];
  Size _size = Size.zero;
  Duration _last = Duration.zero;
  double _time = 0, _muted = 0;
  _Guest? _held;
  Offset _finger = Offset.zero, _grip = Offset.zero;
  bool _pulls = false;

  @override
  void initState() {
    super.initState();
    widget.voice.addListener(_talks);
    _tick.start();
  }

  @override
  void dispose() {
    widget.voice.removeListener(_talks);
    _tick.dispose();
    _frame.dispose();
    super.dispose();
  }

  void _talks() {
    final who = widget.voice.value, i = who == null ? 0 : _order.indexOf(who);
    if (i <= 0) return;
    _order[i] = _order[0];
    _order[0] = who!;
  }

  double get _big => min(_size.width * .25, _size.height * .2).clamp(44.0, 118.0);

  /// Where everyone belongs: the first in the middle, the others around it.
  Offset _home(int i, double r) {
    final middle = Offset(_size.width / 2, _size.height * .47);
    if (i == 0) return middle;
    final angles = switch (_order.length - 1) {
      1 => const [52.0],
      2 => const [220.0, 42.0],
      3 => const [222.0, 322.0, 84.0],
      _ => const [225.0, 315.0, 135.0, 45.0],
    };
    final a = angles[(i - 1) % angles.length] * pi / 180;
    return middle + Offset(cos(a) * (_size.width / 2 - r - 6), sin(a) * (_size.height * .47 - r - 12));
  }

  void _start(Size size) {
    if (_size == size) return;
    _size = size;
    if (_guests.isNotEmpty) return;
    for (final (i, who) in _order.indexed) {
      // They jump up from where the strip was.
      _guests.add(_Guest(who, Offset(44.0 + i * 22, size.height + 90), i * 2.17 + .4));
    }
    if (Springs.still) _rest();
  }

  /// For phones that want no motion: everyone just sits in their place.
  void _rest() {
    for (final g in _guests) {
      final i = _order.indexOf(g.who);
      g
        ..r = i == 0 ? _big : _big * .62
        ..voice = 0
        ..eyes = Offset.zero
        ..inside = true;
      if (!g.held) g.at = _home(i, g.r);
    }
  }

  void _step(Duration now) {
    final dt = min(.032, (now - _last).inMicroseconds / 1e6);
    _last = now;
    if (_guests.isEmpty || dt <= 0) return;
    final mute = context.app.store.huddle.value?.muted ?? false;
    if (Springs.still) {
      _muted = mute ? 1 : 0;
      _rest();
      _frame.value++;
      return;
    }
    _time += dt;
    _muted += ((mute ? 1 : 0) - _muted) * (1 - exp(-dt * 14));
    for (var i = 0; i < 2; i++) {
      _move(dt / 2);
    }
    for (final h in _hearts) {
      h
        ..age += dt
        ..v = Offset(h.v.dx * (1 - dt), h.v.dy + (-170 - h.v.dy) * (1 - exp(-dt * 2.2)))
        ..at += Offset(h.v.dx + sin(h.age * 5 + h.phase) * 34, h.v.dy) * dt;
    }
    _hearts.removeWhere((h) => h.age > _Heart.life);
    _frame.value++;
  }

  void _move(double dt) {
    final talking = widget.voice.value, w = _size.width, h = _size.height;
    double soon(double k) => 1 - exp(-dt * k);
    final star = _held ?? _guests.firstWhere((g) => g.who == _order[0]);
    for (final g in _guests) {
      final i = _order.indexOf(g.who), first = i == 0;
      final goal = first ? _big * (talking == null ? .88 : 1) : _big * .62;
      g.r += (goal * (g.held ? 1.08 : 1) - g.r) * soon(6);
      g.voice += ((talking == g.who ? 1 : 0) - g.voice) * soon(8);
      if (g.held) {
        final to = _finger - _grip, before = g.at;
        g.at += (to - g.at) * soon(34);
        g.v = g.v * .7 + (g.at - before) / dt * .3;
      } else {
        final sway = Offset(sin(_time * .7 + g.phase) * 8, cos(_time * .55 + g.phase * 1.7) * 7);
        g.v += ((_home(i, g.r) + sway - g.at) * 8 - g.v * 2.7) * dt;
        g.at += g.v * dt;
      }
      g.lean += ((g.v.dx / 1500).clamp(-.5, .5) - g.lean) * soon(12);
      final to = star.at - g.at, far = to.distance;
      final eyes = g == star
          ? Offset(sin(_time * .9 + g.phase) * .5, sin(_time * .61) * .25)
          : far < 1
          ? Offset.zero
          : to / far * min(1, far / 120);
      g.eyes += (eyes - g.eyes) * soon(7);
    }
    for (var i = 0; i < _guests.length; i++) {
      for (var j = i + 1; j < _guests.length; j++) {
        final a = _guests[i], b = _guests[j], d = b.at - a.at, far = d.distance;
        // The name of the upper one is between them.
        final room = a.r + b.r + 9 + (far < .01 ? 0 : 19 * (d.dy / far).abs());
        if (far >= room || far < .01 || !a.inside || !b.inside) continue;
        final n = d / far, ma = a.held ? 1e6 : a.r * a.r, mb = b.held ? 1e6 : b.r * b.r, all = ma + mb;
        a.at -= n * ((room - far) * mb / all);
        b.at += n * ((room - far) * ma / all);
        final speed = (b.v.dx - a.v.dx) * n.dx + (b.v.dy - a.v.dy) * n.dy;
        if (speed >= 0) continue;
        a.v += n * (speed * 1.7 * mb / all);
        b.v -= n * (speed * 1.7 * ma / all);
        if (speed < -420) Feel.tick();
      }
    }
    for (final g in _guests) {
      final low = h - g.r - 24;
      if (!g.inside) {
        g.inside = g.at.dy < low;
        continue;
      }
      if (g.held) continue;
      final x = g.at.dx.clamp(g.r + 6, max(g.r + 6, w - g.r - 6)), y = g.at.dy.clamp(g.r + 4, max(g.r + 4, low));
      if (x != g.at.dx) {
        if (g.v.dx.abs() > 420) Feel.tick();
        g.v = Offset(-g.v.dx * .78, g.v.dy);
      }
      if (y != g.at.dy) {
        if (g.v.dy.abs() > 420) Feel.tick();
        g.v = Offset(g.v.dx, -g.v.dy * .78);
      }
      g.at = Offset(x.toDouble(), y.toDouble());
    }
  }

  void love(Rect? from) {
    final box = context.findRenderObject();
    if (from == null || box is! RenderBox) return;
    _throw(box.globalToLocal(from.center));
    // Someone sends one back.
    final other = widget.chat.people[_chance.nextInt(widget.chat.people.length)];
    Timer(Duration(milliseconds: 500 + _chance.nextInt(700)), () {
      if (!mounted) return;
      final g = _guests.where((g) => g.who == other).firstOrNull;
      if (g != null) _throw(g.at - Offset(0, g.r * .6));
    });
  }

  void _throw(Offset at) {
    if (Springs.still || _hearts.length > 40) return;
    _hearts.add(
      _Heart(
        at,
        Offset(_chance.nextDouble() * 120 - 60, -520 - _chance.nextDouble() * 160),
        26 + _chance.nextDouble() * 12,
        _chance.nextDouble() * 6,
      ),
    );
  }

  _Guest? _at(Offset p) => _guests.where((g) => (g.at - p).distance < g.r + 6).lastOrNull;

  void _down(DragStartDetails d) {
    _held = _at(d.localPosition);
    _pulls = _held == null;
    if (_held == null) return;
    Feel.grab();
    _finger = d.localPosition;
    _grip = _finger - _held!.at;
    _held!.held = true;
  }

  void _up([Offset speed = Offset.zero]) {
    if (_pulls) GrowScope.maybeOf(context)?.letGo(speed.dy);
    _held
      ?..held = false
      ..v = speed.distance > 2600 ? speed / speed.distance * 2600 : speed;
    _held = null;
    _pulls = false;
  }

  @override
  Widget build(BuildContext context) {
    final names = [for (final w in _order) w == me ? 'You' : people[w]!.first];
    return LayoutBuilder(
      builder: (context, room) {
        _start(room.biggest);
        return Semantics(
          label: 'In the huddle: ${names.join(', ')}',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTapUp: (d) {
              final g = _at(d.localPosition);
              if (g == null) return;
              Feel.tick();
              g.v += Offset((_chance.nextDouble() - .5) * 500, -620);
            },
            onPanStart: _down,
            onPanUpdate: (d) {
              _finger = d.localPosition;
              if (_pulls) GrowScope.maybeOf(context)?.pull(d.delta.dy);
            },
            onPanEnd: (d) => _up(d.velocity.pixelsPerSecond),
            onPanCancel: _up,
            child: CustomPaint(size: Size.infinite, painter: _RoomPainter(this, context.c)),
          ),
        );
      },
    );
  }
}

class _RoomPainter extends CustomPainter {
  _RoomPainter(this.s, this.c) : super(repaint: s._frame);
  final _StageState s;
  final Palette c;

  @override
  void paint(Canvas canvas, Size size) {
    final first = s._order[0];
    // Whoever is held or in the middle is on top.
    int rank(_Guest g) => g.held ? 2 : (g.who == first ? 1 : 0);
    for (final g in [...s._guests]..sort((a, b) => rank(a) - rank(b))) {
      _guest(canvas, g);
    }
    for (final h in s._hearts) {
      final k = h.age / _Heart.life, big = Curves.easeOutBack.transform(part(h.age, 0, .22)) * h.size / 24;
      canvas
        ..save()
        ..translate(h.at.dx, h.at.dy)
        ..rotate(sin(h.age * 5 + h.phase) * .16)
        ..scale(big)
        ..translate(-12, -12);
      paintGlyph(canvas, Glyph.heart, _love.withValues(alpha: 1 - part(k, .62, 1)));
      canvas.restore();
    }
  }

  void _guest(Canvas canvas, _Guest g) {
    final t = s._time, loud = speech(t + g.phase) * g.voice, back = faceColor(g.who);
    if (g.voice > .02) {
      canvas
        ..drawCircle(g.at, g.r + 5 + 16 * loud, Paint()..color = back.withValues(alpha: .2 * g.voice))
        ..drawCircle(g.at, g.r + 4 + 7 * loud, Paint()..color = back.withValues(alpha: .38 * g.voice));
    }
    final every = 3.3 + (g.phase * 1.31) % 2.4, blink = (t + g.phase * 2) % every;
    canvas
      ..save()
      ..translate(g.at.dx, g.at.dy)
      ..rotate(g.lean)
      ..translate(-g.r, -g.r);
    FacePainter(
      g.who,
      eyes: g.eyes,
      lids: blink < .17 && !Springs.still ? 1 - sin(pi * blink / .17) : 1,
      mouth: loud,
    ).paint(canvas, Size.square(g.r * 2));
    canvas.restore();

    final main = g.who == s._order[0],
        name = laid(
          g.who == me ? 'You' : people[g.who]!.first,
          c.text(14.5, main ? 660 : 540, color: main ? _light : _soft, height: 1.2),
        );
    if (g.r > 24) name.paint(canvas, g.at + Offset(-name.width / 2, g.r + 5));

    if (g.who == me && s._muted > .02) {
      final k = Curves.easeOutBack.transform(s._muted.clamp(0, 1)), at = g.at + Offset(g.r, g.r) * .7;
      canvas
        ..drawCircle(at, 15.5 * k, Paint()..color = _room)
        ..drawCircle(at, 13 * k, Paint()..color = _light)
        ..save()
        ..translate(at.dx, at.dy)
        ..scale(k * 16 / 24)
        ..translate(-12, -12);
      paintGlyph(canvas, Glyph.micOff, _room, weight: 2.5);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_RoomPainter old) => old.s != s || old.c != c;
}
