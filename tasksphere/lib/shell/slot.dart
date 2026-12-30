import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../data/store.dart';
import '../look/ball.dart';
import '../look/face.dart';
import '../look/feel.dart';
import '../look/glide.dart';
import '../look/icons.dart';
import '../look/press.dart';
import '../look/spring.dart';
import '../scope.dart';
import '../theme.dart';

/// Messages and a running huddle, right above the bar or, when that is rolled up, beside it.
class SlotLayer extends StatefulWidget {
  const SlotLayer({super.key, required this.child, required this.onHuddle});
  final Widget child;

  /// The strip of the huddle was tapped; it is at this place.
  final void Function(ValueGetter<Rect?> from) onHuddle;

  @override
  State<SlotLayer> createState() => _SlotLayerState();
}

class _SlotLayerState extends State<SlotLayer> with TickerProviderStateMixin {
  late final Nav _nav = context.app.nav;
  late final _up = SpringValue(this, _nav.slots.now.up, spring: Springs.snap, exact: .3);
  late final _right = SpringValue(this, _nav.slots.now.right, spring: Springs.snap, exact: .3);

  @override
  void initState() {
    super.initState();
    _nav.slots.addListener(_moved);
  }

  void _moved() {
    _up.to(_nav.slots.now.up);
    _right.to(_nav.slots.now.right);
  }

  /// Where the strip of the huddle is once everything has come to rest.
  Rect? _strip() {
    if (!mounted) return null;
    final size = MediaQuery.sizeOf(context), slot = _nav.slots.now;
    final room = size.width - 32 - max(0.0, slot.right), w = min(460.0, room), up = max(8.0, slot.up);
    return Rect.fromLTWH(16 + (room - w) / 2, size.height - up - 54, w, 54);
  }

  @override
  void dispose() {
    _nav.slots.removeListener(_moved);
    _up.dispose();
    _right.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.app.store;
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        AnimatedBuilder(
          animation: Listenable.merge([_up, _right]),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ValueListenableBuilder(
                valueListenable: store.toast,
                builder: (_, t, _) => t == null ? const SizedBox.shrink() : _Toast(t, key: ValueKey(t.id)),
              ),
              ListenableBuilder(
                listenable: Listenable.merge([store.huddle, _nav.inHuddle, _nav.slots]),
                builder: (_, _) {
                  final call = store.huddle.value;
                  // While its room is open the strip is part of that, and not here as well.
                  final away = _nav.inHuddle.value;
                  return Fold(
                    open: call != null && _nav.slots.now.calls,
                    child: Sprung(
                      value: away ? 0 : 1,
                      spring: Springs.fade,
                      builder: (_, v, child) => IgnorePointer(
                        ignoring: away,
                        child: Opacity(opacity: part(v, .55, 1), child: child),
                      ),
                      child: call == null
                          ? const SizedBox(height: 54)
                          : _Strip(call, onOpen: () => widget.onHuddle(_strip)),
                    ),
                  );
                },
              ),
            ],
          ),
          builder: (_, child) => Positioned(
            left: 16,
            right: 16 + max(0, _right.value),
            bottom: max(8, _up.value),
            child: Align(
              alignment: Alignment.bottomCenter,
              heightFactor: 1,
              child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 460), child: child),
            ),
          ),
        ),
      ],
    );
  }
}

/// The black surface that messages and the huddle lie on.
class BarBox extends StatelessWidget {
  const BarBox({super.key, required this.child, this.pad = const EdgeInsets.symmetric(horizontal: 8)});
  final Widget child;
  final EdgeInsets pad;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      constraints: const BoxConstraints(minHeight: 54),
      padding: pad,
      decoration: ShapeDecoration(
        color: c.bar,
        shape: smooth(20, c.night ? BorderSide(color: c.barLine) : BorderSide.none),
        shadows: [BoxShadow(color: c.shade, offset: const Offset(0, 6), blurRadius: 18)],
      ),
      child: child,
    );
  }
}

class _Toast extends StatefulWidget {
  const _Toast(this.toast, {super.key});
  final ToastMessage toast;

  @override
  State<_Toast> createState() => _ToastState();
}

class _ToastState extends State<_Toast> with TickerProviderStateMixin {
  late final _in = SpringValue(this, 0);
  late final _pull = SpringValue(this, 0, exact: .3);
  late final _life = AnimationController(vsync: this, duration: widget.toast.life);
  late final Store _store = context.app.store;
  bool _leaving = false;

  /// What it comes from, a tray or a card, gets out of the way first.
  late final Timer _wait;

  @override
  void initState() {
    super.initState();
    _wait = Timer(Duration(milliseconds: Springs.still ? 0 : 130), () => _in.to(1));
    _life.forward().whenComplete(_leave);
  }

  void _leave() {
    if (_leaving || !mounted) return;
    _leaving = true;
    _in.to(0, spring: Springs.fade);
    Timer(Duration(milliseconds: Springs.still ? 0 : 170), () {
      if (_store.toast.value?.id == widget.toast.id) _store.toast.value = null;
    });
  }

  @override
  void dispose() {
    _wait.cancel();
    _in.dispose();
    _pull.dispose();
    _life.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c, t = widget.toast;
    return Semantics(
      liveRegion: true,
      container: true,
      child: AnimatedBuilder(
        animation: Listenable.merge([_in, _pull]),
        builder: (_, child) {
          final v = _in.value;
          return Align(
            heightFactor: v.clamp(0, 1),
            alignment: Alignment.bottomCenter,
            child: Opacity(
              opacity: (v * 1.4).clamp(0, 1),
              child: Transform.translate(
                offset: Offset(0, 8 * (1 - v) + _pull.value),
                child: Transform.scale(scale: .8 + .2 * v, alignment: Alignment.bottomCenter, child: child),
              ),
            ),
          );
        },
        child: GestureDetector(
          onVerticalDragStart: (_) => _life.stop(),
          onVerticalDragUpdate: (d) => _pull.jump(max(-10, _pull.value + d.delta.dy)),
          onVerticalDragEnd: (d) {
            if (_pull.value > 18 || (d.primaryVelocity ?? 0) > 300) return _leave();
            _pull.to(0);
            _life.forward().whenComplete(_leave);
          },
          child: Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: BarBox(
              pad: EdgeInsets.only(left: t.ball == null ? 18 : 11, right: t.action == null ? 18 : 6),
              child: Row(
                spacing: 12,
                children: [
                  if (t.ball != null) _Caught(t.ball!),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Text(t.text, style: c.text(15.5, 560, color: c.barInk, height: 1.3)),
                    ),
                  ),
                  if (t.action != null)
                    Press(
                      onTap: () {
                        Feel.tick();
                        t.onAction?.call();
                        _leave();
                      },
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 46),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Row(
                          spacing: 8,
                          children: [
                            CustomPaint(size: const Size.square(15), painter: _Left(_life, c.barInk)),
                            Text(t.action!, style: c.text(15.5, 720, color: c.barInk)),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The ball the message is about rolls in and stops.
class _Caught extends StatelessWidget {
  const _Caught(this.id);
  final int id;

  @override
  Widget build(BuildContext context) => Sprung(
    value: 1,
    from: 0,
    spring: Springs.slow,
    builder: (_, v, _) => Transform.translate(
      offset: Offset(-30 * (1 - v), 0),
      child: Ball.of(id, size: 32, turn: Turn.front.roll(-3.2 * (1 - v))),
    ),
  );
}

/// How much longer the message stays: a ring that empties.
class _Left extends CustomPainter {
  _Left(this.life, this.color) : super(repaint: life);
  final Animation<double> life;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final r = (Offset.zero & size).deflate(1.2);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4;
    canvas
      ..drawOval(r, line..color = color.withValues(alpha: .25))
      ..drawArc(r, -pi / 2, -2 * pi * (1 - life.value), false, line..color = color);
  }

  @override
  bool shouldRepaint(_Left old) => old.color != color;
}

/// The running huddle: who is in it, for how long, and the way out.
class _Strip extends StatelessWidget {
  const _Strip(this.call, {required this.onOpen});
  final HuddleCall call;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.c, app = context.app;
    return Press(
      label: 'Huddle in ${call.chat.name}. Open',
      holds: true,
      onTap: onOpen,
      give: .02,
      child: BarBox(
        pad: const EdgeInsets.only(left: 12, right: 4),
        child: Row(
          spacing: 10,
          children: [
            Faces(call.chat.people.take(2).toList(), size: 28, ring: c.bar),
            Expanded(
              child: Text(
                call.chat.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: c.text(15, 640, color: c.barInk, wide: 90),
              ),
            ),
            CallTime(style: c.text(15, 620, color: c.barInk2)),
            IconBtn(
              call.muted ? Glyph.micOff : Glyph.mic,
              label: call.muted ? 'Turn your microphone on' : 'Mute yourself',
              color: call.muted ? const Color(0xFFFF7A6E) : c.barInk,
              size: 44,
              icon: 21,
              onTap: () {
                call.muted ? Feel.on() : Feel.off();
                app.store.toggleMute();
              },
            ),
            Container(
              width: 40,
              height: 40,
              margin: const EdgeInsets.only(right: 4),
              child: IconBtn(
                Glyph.leave,
                label: 'Leave the huddle',
                color: const Color(0xFFFFFFFF),
                fill: const Color(0xFFD6241A),
                size: 40,
                icon: 22,
                onTap: () => app.store.toggleHuddle(call.chat),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// How long the huddle has been running.
class CallTime extends StatefulWidget {
  const CallTime({super.key, required this.style});
  final TextStyle style;

  @override
  State<CallTime> createState() => _CallTimeState();
}

class _CallTimeState extends State<CallTime> {
  late final Timer _second = Timer.periodic(const Duration(seconds: 1), (_) => setState(_look));
  int _s = 0;

  @override
  void initState() {
    super.initState();
    _second;
    _look();
  }

  /// Stays where it is once the call is over.
  void _look() {
    final app = context.app, call = app.store.huddle.value;
    if (call != null) _s = max(0, app.clock.now.difference(call.startedAt).inSeconds);
  }

  @override
  void dispose() {
    _second.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      RollText('${_s ~/ 60}:${(_s % 60).toString().padLeft(2, '0')}', style: widget.style);
}
