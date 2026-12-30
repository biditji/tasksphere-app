import 'package:flutter/material.dart';

import '../data/dates.dart';
import '../data/models.dart';
import '../look/ball.dart';
import '../look/feel.dart';
import '../look/grow.dart';
import '../look/icons.dart';
import '../look/month.dart';
import '../look/press.dart';
import '../scope.dart';
import '../theme.dart';

String lateBy(DateTime due, DateTime today) {
  final n = daysBetween(due, today);
  return n == 1 ? '1 day late' : '$n days late';
}

/// The dates people mean most of the time.
List<(String, DateTime)> soonDates(DateTime today) {
  var friday = today;
  while (friday.weekday != DateTime.friday) {
    friday = addDays(friday, 1);
  }
  final near = daysBetween(today, friday) < 2;
  return [
    ('Today', today),
    ('Tomorrow', addDays(today, 1)),
    near ? ('Next Friday', addDays(friday, 7)) : ('Friday', friday),
    ('Next Monday', addDays(mondayOf(today), 7)),
  ];
}

/// "When is it due?", growing out of the row that was pulled.
Future<void> askDue(BuildContext context, Ticket t, {required ValueGetter<Rect?> from}) =>
    grow<void>(context, (_) => _DueTray(t.id), tray: true, label: 'When is it due?', from: Origin(from, radius: 4));

class _DueTray extends StatelessWidget {
  const _DueTray(this.id);
  final int id;

  @override
  Widget build(BuildContext context) {
    final c = context.c, store = context.store, t = store.ticket(id), today = context.app.clock.today;
    if (t == null) return const SizedBox.shrink();
    void set(DateTime? d) {
      Feel.tick();
      Navigator.of(context).pop();
      store.setDue(id, d);
    }

    Widget line(String name, String date, bool picked, VoidCallback onTap) => Press(
      label: '$name, $date',
      picked: picked,
      onTap: onTap,
      wash: 16,
      give: .015,
      child: Container(
        constraints: const BoxConstraints(minHeight: 54),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          spacing: 12,
          children: [
            Expanded(child: Text(name, style: c.text(18, picked ? 720 : 560))),
            Text(date, style: c.text(16, 460, color: c.ink2)),
            if (picked) AppIcon(Glyph.check, size: 20, color: c.ink),
          ],
        ),
      ),
    );

    return Tray(
      title: 'When is it due?',
      lead: Ball.of(id, size: 34),
      pad: 8,
      children: [
        for (final (name, d) in soonDates(today))
          line(
            name,
            '${weekdays[d.weekday - 1].substring(0, 3)} ${shortDate(d)}',
            t.due != null && sameDay(t.due!, d),
            () => set(d),
          ),
        line('Another date', '', false, () async {
          final d = await askDate(context, label: 'Due', value: t.due, from: t.starts);
          if (d != null && context.mounted) set(d);
        }),
        if (t.due != null) line('No date', '', false, () => set(null)),
      ],
    );
  }
}
