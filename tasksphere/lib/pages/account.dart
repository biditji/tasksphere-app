import 'dart:async';

import 'package:flutter/material.dart';

import '../data/sample.dart';
import '../data/store.dart';
import '../look/face.dart';
import '../look/feel.dart';
import '../look/grow.dart';
import '../look/icons.dart';
import '../look/press.dart';
import '../look/reveal.dart';
import '../look/spring.dart';
import '../scope.dart';
import '../theme.dart';

/// Your name, day or night, and the way out.
void openAccount(BuildContext context, {ValueGetter<Rect?>? from, ValueNotifier<bool>? away}) {
  grow<void>(
    context,
    (_) => const _Account(),
    tray: true,
    label: 'Your account',
    from: from == null
        ? null
        : Origin(
            from,
            radius: 23,
            away: away,
            flier: Flier(from, (_) => const FittedBox(child: Face(me, size: 84))),
          ),
  );
}

class _Account extends StatefulWidget {
  const _Account();

  @override
  State<_Account> createState() => _AccountState();
}

class _AccountState extends State<_Account> {
  final _face = GlobalKey();
  Offset _eyes = Offset.zero;
  Timer? _rest;

  @override
  void dispose() {
    _rest?.cancel();
    super.dispose();
  }

  /// The portrait follows the finger, and looks up again when that is gone.
  void _look(PointerEvent e) {
    final at = screenRect(_face.currentContext)?.center;
    if (at == null) return;
    _rest?.cancel();
    final to = (e.position - at) / 130;
    setState(() => _eyes = to.distance > 1 ? to / to.distance : to);
  }

  void _away(PointerEvent _) {
    _rest?.cancel();
    _rest = Timer(const Duration(milliseconds: 900), () => setState(() => _eyes = Offset.zero));
  }

  void _leave(void Function(BuildContext context) then) {
    final to = Navigator.of(context)..pop();
    then(to.context);
  }

  void _signOut() {
    final reveal = LookReveal.of(context), store = context.app.store, size = MediaQuery.sizeOf(context);
    _leave((context) {
      final nav = context.app.nav;
      // The tray goes first; then the start screen opens from the middle.
      Timer(Duration(milliseconds: Springs.still ? 0 : 380), () {
        reveal.turn(size.center(Offset.zero), () {
          nav.place.value = Place.home;
          store.signOut();
        });
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c, store = context.store;
    return Listener(
      onPointerDown: _look,
      onPointerMove: _look,
      onPointerUp: _away,
      onPointerCancel: _away,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 8, 20),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Landing(
                  child: LiveFace(me, key: _face, size: 84, eyes: _eyes),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 5,
                      children: [
                        Semantics(header: true, child: Text(people[me]!.name, style: c.title(24))),
                        Text('Owner, $spaceName', style: c.text(15, 450, color: c.ink2, height: 1.35)),
                      ],
                    ),
                  ),
                ),
                IconBtn(Glyph.close, label: 'Close', icon: 21, onTap: () => Navigator.of(context).pop()),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Builder(
              builder: (context) => Segments<Look>(
                value: store.look,
                height: 52,
                options: const [
                  (value: Look.day, label: 'Day', glyph: Glyph.sun),
                  (value: Look.night, label: 'Night', glyph: Glyph.moon),
                  (value: Look.auto, label: 'Auto', glyph: Glyph.auto),
                ],
                onPick: (look) {
                  final r = screenRect(context) ?? Rect.zero;
                  LookReveal.of(context).turn(
                    Offset(r.left + r.width * (look.index * 2 + 1) / (Look.values.length * 2), r.center.dy),
                    () => store.setLook(look),
                  );
                },
              ),
            ),
          ),
          for (final (i, (glyph, text, color, run)) in <(Glyph, String, Color?, VoidCallback)>[
            (Glyph.user, 'My tickets', null, () => _leave((context) => context.app.nav.go(Place.home))),
            (Glyph.plug, 'Connect Claude', null, () => _leave((_) => store.notYet('Connecting Claude'))),
            (Glyph.restart, 'Start over with sample data', null, () => _leave((_) => store.startOver())),
            (Glyph.out, 'Sign out', c.red, _signOut),
          ].indexed)
            Arrive(
              order: i + 1,
              child: Press(
                onTap: () {
                  Feel.tick();
                  run();
                },
                wash: 18,
                give: .015,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 15),
                  child: Row(
                    spacing: 16,
                    children: [
                      AppIcon(glyph, size: 23, color: color ?? c.ink),
                      Expanded(
                        child: Text(text, style: c.text(17, 560, color: color)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 10, 22, 22),
            child: Text('TaskSphere 0.2', style: c.text(14, 450, color: c.ink3)),
          ),
        ],
      ),
    );
  }
}
