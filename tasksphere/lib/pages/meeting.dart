import 'package:flutter/material.dart';

import '../data/dates.dart';
import '../data/models.dart';
import '../data/sample.dart';
import '../look/face.dart';
import '../look/feel.dart';
import '../look/grow.dart';
import '../look/icons.dart';
import '../look/press.dart';
import '../look/spring.dart';
import '../look/words.dart';
import '../scope.dart';
import '../theme.dart';
import 'open.dart';

/// One meeting on one day, growing out of its block.
void openMeeting(BuildContext context, Meeting m, DateTime day, {ValueGetter<Rect?>? from, Color? color}) => grow<void>(
  context,
  (_) => _MeetingTray(m, day),
  tray: true,
  label: m.title,
  from: from == null ? null : Origin(from, radius: 12, color: color),
);

class _MeetingTray extends StatelessWidget {
  const _MeetingTray(this.meeting, this.day);
  final Meeting meeting;
  final DateTime day;

  @override
  Widget build(BuildContext context) {
    final c = context.c, now = context.app.clock.now;
    // It may have been moved meanwhile.
    final m = context.store.meetings.where((x) => x.id == meeting.id).firstOrNull ?? meeting;
    final today = sameDay(day, now), over = day.isBefore(dayOf(now)) || (today && m.end <= hourOf(now));
    return Tray(
      title: m.title,
      children: [
        Text('${longDate(day)}, ${span(m.start, m.end)}', style: c.text(18, 620, height: 1.4)),
        Text(
          over
              ? 'This meeting is over.'
              : m.daily
              ? 'Every working day, on Google Meet.'
              : 'On Google Meet.',
          style: c.text(16, 440, color: c.ink2, height: 1.5),
        ),
        if (m.about.isNotEmpty) ...[
          const SizedBox(height: 14),
          RichWords(m.about, style: c.text(17, 440, height: 1.5)),
        ],
        const SizedBox(height: 22),
        Wrap(
          spacing: 4,
          runSpacing: 10,
          children: [
            for (final (i, w) in m.who.indexed)
              Arrive(
                order: i + 2,
                from: const Offset(0, 20),
                child: SizedBox(
                  width: 64,
                  child: Column(
                    spacing: 5,
                    children: [
                      Face(w, size: 54),
                      Text(w == me ? 'You' : people[w]!.first, style: c.text(13, 600)),
                    ],
                  ),
                ),
              ),
          ],
        ),
        if (!over) ...[
          const SizedBox(height: 24),
          Row(
            spacing: 10,
            children: [
              Expanded(
                child: Btn(
                  m.daily ? 'Skip this day' : 'Cancel it',
                  kind: BtnKind.red,
                  onTap: () {
                    final store = context.app.store;
                    Feel.no();
                    Navigator.of(context).pop();
                    store.cancelMeeting(m, day);
                  },
                ),
              ),
              Expanded(
                child: Btn(
                  'Join',
                  glyph: Glyph.video,
                  onTap: () {
                    Feel.tick();
                    joinCall(context, m);
                    Navigator.of(context).pop();
                  },
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
