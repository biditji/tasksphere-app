import 'dart:async';

import 'package:flutter/material.dart';

import '../data/models.dart';
import '../look/edge.dart';
import '../look/feel.dart';
import '../look/spring.dart';
import '../pages/board.dart';
import '../pages/booking.dart';
import '../pages/calendar.dart';
import '../pages/chat.dart';
import '../pages/home.dart';
import '../pages/new_ticket.dart';
import '../scope.dart';
import '../theme.dart';
import 'dock.dart';
import 'hand.dart';

/// The four places, side by side, with the bar over them.
class Shell extends StatefulWidget {
  const Shell({super.key, this.from});

  /// Where the logo is when the app opens; it falls from there and becomes the bar.
  final Rect? from;

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with SingleTickerProviderStateMixin {
  late final Nav _nav = context.app.nav;
  late final _move = SpringValue(this, 1, spring: Springs.snap);
  late Place _now = _nav.place.value;
  Place? _was;
  final _seen = <Place>{};

  @override
  void initState() {
    super.initState();
    _seen.add(_now);
    _nav.place.addListener(_go);
    // The other places are built once the first one stands, so that changing to them is instant.
    unawaited(
      Future<void>.delayed(const Duration(milliseconds: 1500), () {
        if (mounted) setState(() => _seen.addAll(Place.values));
      }),
    );
  }

  @override
  void dispose() {
    _nav.place.removeListener(_go);
    _move.dispose();
    super.dispose();
  }

  void _go() {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _was = _now;
      _now = _nav.place.value;
      _seen.add(_now);
    });
    _move
      ..jump(0)
      ..to(1);
  }

  void _new(Rect from) =>
      _nav.place.value == Place.calendar ? newMeeting(context, from: from) : newTicket(context, from: from);

  void _fresh(Stage stage, Rect from) => newTicket(context, from: from, stage: stage);

  Widget _page(Place p, bool active) => switch (p) {
    Place.home => HomePage(active: active),
    Place.board => BoardPage(active: active),
    Place.chat => ChatPage(active: active),
    Place.calendar => CalendarPage(active: active),
  };

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return PopScope(
      canPop: _now == Place.home,
      onPopInvokedWithResult: (popped, _) {
        if (popped) return;
        Feel.tick();
        _nav.go(Place.home);
      },
      child: ColoredBox(
        color: c.page,
        child: Stack(
          fit: StackFit.expand,
          children: [
            NotificationListener<ScrollUpdateNotification>(
              onNotification: (n) {
                _nav.dock.currentState?.scrolled(n.scrollDelta ?? 0, n.metrics);
                return false;
              },
              child: Stack(
                fit: StackFit.expand,
                children: [
                  for (final p in Place.values)
                    if (_seen.contains(p))
                      AnimatedBuilder(
                        key: ValueKey(p),
                        animation: _move,
                        child: RepaintBoundary(child: _page(p, p == _now)),
                        builder: (_, child) {
                          final v = _move.value, here = p == _now, leaves = p == _was && v < .9 && !here;
                          // They lie side by side, so they come from the side they are on.
                          final way = _was == null ? 0 : (_now.index - _was!.index).sign;
                          return Offstage(
                            offstage: !here && !leaves,
                            child: TickerMode(
                              enabled: here,
                              child: IgnorePointer(
                                ignoring: !here,
                                child: Opacity(
                                  opacity: here ? part(v, .05, .7) : 1 - part(v, 0, .45),
                                  child: Transform.translate(
                                    offset: Offset(here ? 64.0 * way * (1 - v) : -44.0 * way * v, 0),
                                    child: child,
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
            const _Fade(),
            Dock(key: _nav.dock, onNew: _new, from: widget.from),
            HandLayer(onFresh: _fresh),
          ],
        ),
      ),
    );
  }
}

/// Behind the bar the page fades out; when the bar is rolled up, only behind the phone's own buttons.
class _Fade extends StatelessWidget {
  const _Fade();

  @override
  Widget build(BuildContext context) {
    final slots = context.app.nav.slots, safe = MediaQuery.viewPaddingOf(context).bottom;
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: IgnorePointer(
        child: ListenableBuilder(
          listenable: slots,
          builder: (_, _) {
            final open = 1 - part(slots.now.right, 0, DockSpots.high);
            return SizedBox(height: safe + mix(14, 104, open), child: const EdgeFade());
          },
        ),
      ),
    );
  }
}
