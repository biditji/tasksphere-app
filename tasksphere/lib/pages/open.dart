import 'package:flutter/material.dart';

import '../data/dates.dart';
import '../data/models.dart';
import '../look/ball.dart';
import '../look/grow.dart';
import '../scope.dart';
import 'chat.dart';
import 'ticket.dart';

/// A ball that travels from where it is into the page of its ticket, and back.
Flier ballFlier(int id, ValueGetter<Rect?> where) =>
    Flier(where, (turns) => Ball.of(id, turn: Turn.front.roll(turns * 6.2832)));

/// The place of a widget, asked again whenever it is needed.
ValueGetter<Rect?> whereIs(BuildContext context) =>
    () => screenRect(context);

/// Follows "ticket:1", "chat:g2" or "calendar".
void follow(BuildContext context, String opens, {Origin? from}) {
  final [what, ...rest] = opens.split(':');
  switch (what) {
    case 'ticket':
      openTicket(context, int.parse(rest.first), from: from);
    case 'chat':
      openChat(context, rest.first, from: from);
    case 'calendar':
      if (context.app.nav.place.value != Place.calendar) context.app.nav.go(Place.calendar);
  }
}

void joinCall(BuildContext context, Meeting m) => context.app.store.say('Opening Google Meet for “${m.title}”…');

/// "Today", "Tomorrow", "Yesterday", "Fri 2 Jan"
String nearDay(DateTime d, DateTime today) => switch (daysBetween(today, d)) {
  0 => 'today',
  1 => 'tomorrow',
  -1 => 'yesterday',
  > 1 && < 7 => weekdays[d.weekday - 1],
  _ => shortDate(d),
};

String capital(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
