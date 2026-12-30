import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../data/dates.dart';
import '../data/models.dart';
import '../data/sample.dart';
import '../look/face.dart';
import '../look/feel.dart';
import '../look/grow.dart';
import '../look/icons.dart';
import '../look/press.dart';
import '../look/spring.dart';
import '../look/swipe.dart';
import '../look/words.dart';
import '../scope.dart';
import '../theme.dart';
import 'open.dart';

/// What happened while you were away.
void openNotices(BuildContext context, {ValueGetter<Rect?>? from}) {
  grow<void>(
    context,
    (_) => const _Notices(),
    tray: true,
    label: 'Notifications',
    from: from == null ? null : Origin(from, radius: 23),
  );
}

class _Notices extends StatelessWidget {
  const _Notices();

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    return Tray(
      title: 'News',
      pad: 0,
      after: Sprung(
        value: store.hasNews ? 1 : 0,
        spring: Springs.fade,
        builder: (_, v, child) => IgnorePointer(
          ignoring: v < .5,
          child: ExcludeSemantics(
            excluding: v < .5,
            child: Opacity(opacity: v.clamp(0, 1), child: child),
          ),
        ),
        child: WordBtn(
          context.room < 300 ? 'All read' : 'Mark all read',
          size: 15.5,
          color: context.c.ink2,
          onTap: () {
            Feel.done();
            store.readNotices();
          },
        ),
      ),
      children: [
        for (final (i, n) in store.notices.indexed) Arrive(key: ValueKey(n.id), order: i, child: _NoticeRow(n)),
      ],
    );
  }
}

class _NoticeRow extends StatelessWidget {
  const _NoticeRow(this.n);
  final Notice n;

  @override
  Widget build(BuildContext context) {
    final c = context.c, store = context.app.store;
    void turn() {
      Feel.done();
      store.turnNotice(n.id);
    }

    void open() {
      final [what, ...rest] = n.opens.split(':');
      store.readNotices(n.id);
      if (what == 'calendar') {
        final to = Navigator.of(context)..pop();
        return follow(to.context, n.opens);
      }
      follow(context, n.opens, from: Origin(whereIs(context), radius: 20, color: c.sheet));
      assert(rest.isNotEmpty, 'A ticket or a chat has a number');
    }

    return Swipe(
      onGo: turn,
      behind: (_, open, ready) => Transform.scale(
        scale: open * (ready ? 1.15 : .9),
        child: n.unread
            ? AppIcon(Glyph.check, size: 26, color: ready ? c.ink : c.ink3, weight: 2.8)
            : Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(color: ready ? c.red : c.ink3, shape: BoxShape.circle),
              ),
      ),
      child: Semantics(
        customSemanticsActions: {CustomSemanticsAction(label: n.unread ? 'Mark as read' : 'Mark as unread'): turn},
        child: Press(
          label: '${n.who == null ? '' : '${people[n.who]!.first}: '}${n.text}${n.unread ? '. New' : ''}',
          onTap: open,
          wash: 20,
          give: .015,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 11, 20, 11),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 14,
              children: [
                if (n.who != null)
                  Face(n.who!, size: 46)
                else
                  Container(
                    width: 46,
                    height: 46,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: c.wash2, shape: BoxShape.circle),
                    child: AppIcon(Glyph.calendar, size: 22, color: c.ink),
                  ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 3,
                    children: [
                      RichWords(
                        n.text,
                        style: c.text(16.5, n.unread ? 580 : 440, color: n.unread ? c.ink : c.ink2, height: 1.32),
                      ),
                      Text(ago(n.at, context.app.clock.now), style: c.text(14, 450, color: c.ink3, height: 1.35)),
                    ],
                  ),
                ),
                Sprung(
                  value: n.unread ? 1 : 0,
                  spring: Springs.pop,
                  builder: (_, v, _) => Container(
                    width: 10,
                    height: 10,
                    margin: const EdgeInsets.only(top: 7),
                    transform: Matrix4.diagonal3Values(v.clamp(0, 2), v.clamp(0, 2), 1),
                    transformAlignment: Alignment.center,
                    decoration: BoxDecoration(color: c.red, shape: BoxShape.circle),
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
