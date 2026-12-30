import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../look/ball.dart';
import '../look/feel.dart';
import '../look/icons.dart';
import '../look/pit.dart';
import '../look/press.dart';
import '../look/reveal.dart';
import '../look/spring.dart';
import '../scope.dart';
import '../theme.dart';
import 'chat.dart';

/// Sign in. The start screen's ball unrolls the cloth, the balls come down, and once you
/// are in, the table is cleared. The Google step is only acted out for now.
class Login extends StatefulWidget {
  const Login({super.key, required this.onOpen});

  /// Told where the logo is, right before the app opens out of it.
  final ValueChanged<Rect> onOpen;

  @override
  State<Login> createState() => _LoginState();
}

enum _Step { idle, busy, cleared }

class _LoginState extends State<Login> with TickerProviderStateMixin {
  late final _in = SpringValue(this, Springs.still ? 1 : 0, spring: Springs.slow);
  final _pit = GlobalKey<PitState>(), _logo = GlobalKey();
  final _timers = <Timer>[];
  _Step _step = _Step.idle;
  bool _rains = Springs.still;

  @override
  void initState() {
    super.initState();
    // Together with the phone's start screen, the ball rests in the middle for a moment.
    _after(260, () => _in.to(1));
    _after(640, () => setState(() => _rains = true));
  }

  void _after(int ms, VoidCallback run) => _timers.add(
    Timer(Duration(milliseconds: Springs.still ? 0 : ms), () {
      if (mounted) run();
    }),
  );

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    _in.dispose();
    super.dispose();
  }

  void _signIn() {
    if (_step != _Step.idle) return;
    Feel.tick();
    setState(() => _step = _Step.busy);
    _after(1300, () {
      Feel.done();
      setState(() => _step = _Step.cleared);
    });
    _after(1300 + 800, () {
      final box = _logo.currentContext?.findRenderObject();
      final at = box is RenderBox ? box.localToGlobal(Offset.zero) & box.size : Offset.zero & const Size.square(42);
      final store = context.app.store;
      widget.onOpen(at);
      LookReveal.of(context).turn(at.center, store.signIn);
    });
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, room) {
      final size = room.biggest, top = MediaQuery.viewPaddingOf(context).top;
      return AnnotatedRegion(
        value: barsOn(dark: true),
        child: AnimatedBuilder(
          animation: _in,
          child: _table(context),
          builder: (context, table) {
            final t = _in.value, from = Rect.fromCircle(center: size.center(Offset.zero), radius: 48);
            final to = Rect.fromLTWH(20, top + 14, 42, 42), logo = Rect.lerp(from, to, t)!;
            return Stack(
              fit: StackFit.expand,
              children: [
                CustomPaint(painter: _Cloth(t, from.center, context.c)),
                _Moving(t: t, child: table!),
                Positioned.fromRect(
                  rect: logo.shift(Offset(-46 * sin(pi * t.clamp(0, 1)), 0)),
                  child: Ball(
                    BallSkin.logo,
                    key: _logo,
                    size: logo.width,
                    turn: Turn.front.roll((1 - t) * 2 * pi),
                    night: false,
                  ),
                ),
              ],
            );
          },
        ),
      );
    },
  );

  Widget _table(BuildContext context) {
    final c = context.c, media = MediaQuery.of(context);
    const white = Color(0xFFFFFFFF);
    return CustomScrollView(
      physics: const ClampingScrollPhysics(),
      slivers: [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: 380 + media.viewPadding.top),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned(
                        left: 74,
                        top: media.viewPadding.top + 14,
                        height: 42,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: _Line(
                            0,
                            child: Text('TaskSphere', style: c.title(22, color: white, height: 1)),
                          ),
                        ),
                      ),
                      Positioned(
                        left: 20,
                        right: 20,
                        top: media.viewPadding.top + 88,
                        child: Semantics(
                          header: true,
                          label: 'Every ticket is a ball. Clear the table.',
                          excludeSemantics: true,
                          child: FittedBox(
                            alignment: Alignment.topLeft,
                            fit: BoxFit.scaleDown,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                for (final (i, words) in const [
                                  'Every ticket',
                                  'is a ball.',
                                  'Clear the table.',
                                ].indexed)
                                  _Line(
                                    i + 1,
                                    child: Text(
                                      words,
                                      textScaler: TextScaler.noScaling,
                                      maxLines: 1,
                                      softWrap: false,
                                      style: c.title(45, color: white, wide: 122, weight: 800, height: 1.06),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        // Below the words, which are smaller on a narrow phone.
                        top: media.viewPadding.top + 88 + 134 * min(1, (media.size.width - 40) / 362),
                        child: Pit(
                          key: _pit,
                          biggest: 40,
                          items: [
                            if (_rains && _step != _Step.cleared)
                              for (var i = 1; i <= 15; i++) (id: i, hot: false),
                          ],
                          onTap: (id) => _pit.currentState?.hop(id),
                          onGrab: (id, _) => _pit.currentState?.hop(id),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              _Rise(
                child: Container(
                  color: c.page,
                  padding: EdgeInsets.fromLTRB(20, 20, 20, 16 + media.viewPadding.bottom),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 480),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _GoogleBtn(step: _step, onTap: _signIn),
                          const SizedBox(height: 14),
                          Text(
                            'Only company accounts can sign in. We’ll ask for your calendar, to book meetings with Google Meet links.',
                            style: c.text(15, 440, color: c.ink2, height: 1.42),
                          ),
                        ],
                      ),
                    ),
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

/// How far the start screen has opened, for everything that moves with it.
class _Moving extends InheritedWidget {
  const _Moving({required this.t, required super.child});
  final double t;

  static double of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<_Moving>()!.t;

  @override
  bool updateShouldNotify(_Moving old) => old.t != t;
}

/// A line that comes up out of nowhere, one after the other.
class _Line extends StatelessWidget {
  const _Line(this.order, {required this.child});
  final int order;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final v = Curves.easeOutCubic.transform(part(_Moving.of(context), .3 + order * .1, .68 + order * .1));
    return ClipRect(
      child: FractionalTranslation(
        translation: Offset(0, 1.05 * (1 - v)),
        child: Opacity(opacity: v, child: child),
      ),
    );
  }
}

class _Rise extends StatelessWidget {
  const _Rise({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      FractionalTranslation(translation: Offset(0, 1 - part(_Moving.of(context), .1, 1)), child: child);
}

/// The cloth unrolls from the ball over the whole table.
class _Cloth extends CustomPainter {
  _Cloth(this.t, this.from, this.c);
  final double t;
  final Offset from;
  final Palette c;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawColor(c.page, BlendMode.src);
    final k = part(t, .02, .62);
    if (k <= 0) return;
    final far = size.bottomRight(Offset.zero).distance / 2 + 20;
    canvas.drawCircle(from, mix(40, far, k), Paint()..color = c.cloth);
  }

  @override
  bool shouldRepaint(_Cloth old) => old.t != t || old.c != c || old.from != from;
}

class _GoogleBtn extends StatelessWidget {
  const _GoogleBtn({required this.step, required this.onTap});
  final _Step step;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c, idle = step == _Step.idle;
    return Press(
      label: idle ? 'Sign in with Google' : 'Signing you in',
      onTap: idle ? onTap : null,
      child: AnimatedContainer(
        duration: Springs.still ? Duration.zero : const Duration(milliseconds: 220),
        constraints: const BoxConstraints(minHeight: 60),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        decoration: ShapeDecoration(color: idle ? c.ink : c.wash, shape: smooth(20)),
        child: AnimatedSwitcher(
          duration: Springs.still ? Duration.zero : const Duration(milliseconds: 220),
          transitionBuilder: (child, run) => FadeTransition(
            opacity: run,
            child: ScaleTransition(scale: run.drive(Tween(begin: .9, end: 1)), child: child),
          ),
          child: Row(
            key: ValueKey(idle),
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 13,
            children: [
              if (idle) const CustomPaint(size: Size.square(23), painter: _GoogleMark()) else const HopBalls(size: 10),
              Flexible(
                child: Text(
                  idle ? 'Sign in with Google' : 'Signing you in',
                  style: c.text(17.5, 660, color: idle ? c.page : c.ink, wide: 104),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GoogleMark extends CustomPainter {
  const _GoogleMark();

  static final _parts = [
    (
      const Color(0xFF4285F4),
      'M45 24.5c0-1.600-.1-3.100-.4-4.500H24v8.500h11.800c-.5 2.700-2 5-4.400 6.600v5.500h7.100c4.200-3.900 6.500-9.600 6.500-16.100z',
    ),
    (
      const Color(0xFF34A853),
      'M24 46c5.900 0 10.900-2 14.500-5.400l-7.100-5.500c-2 1.300-4.500 2.100-7.400 2.100-5.700 0-10.500-3.800-12.200-9H4.500v5.700C8.100 41.100 15.500 46 24 46z',
    ),
    (
      const Color(0xFFFBBC05),
      'M11.800 28.200c-.4-1.300-.7-2.700-.7-4.200s.3-2.900.7-4.200v-5.700H4.500C3 17.100 2 20.400 2 24s1 6.900 2.500 9.900z',
    ),
    (
      const Color(0xFFEA4335),
      'M24 10.800c3.200 0 6.100 1.100 8.400 3.300l6.300-6.300C34.900 4.200 29.900 2 24 2 15.500 2 8.100 6.900 4.500 14.100l7.300 5.700c1.700-5.200 6.500-9 12.200-9z',
    ),
  ].map((p) => (p.$1, svgPath(p.$2))).toList();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(min(size.width, size.height) / 48);
    for (final (color, path) in _parts) {
      canvas.drawPath(path, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_GoogleMark old) => false;
}
