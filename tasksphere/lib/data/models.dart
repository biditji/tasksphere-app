import 'package:flutter/material.dart';

import 'dates.dart';

DateTime? _date(Object? v) => v == null ? null : DateTime.parse(v as String);
List<String> _strings(Object? v) => [...(v as List? ?? const []).cast<String>()];

enum Stage {
  backlog('Backlog'),
  todo('To Do'),
  progress('In Progress'),
  testing('In Testing'),
  update('In Update'),
  approved('Approved'),
  delivered('Delivered');

  const Stage(this.label);
  final String label;

  Stage? get next => index + 1 < values.length ? values[index + 1] : null;
}

enum Priority {
  urgent('Urgent'),
  high('High'),
  normal('Normal'),
  low('Low');

  const Priority(this.label);
  final String label;

  bool get hot => index <= high.index;
}

@immutable
class Person {
  const Person(this.id, this.name, this.color);
  final String id, name;
  final Color color;

  String get first => name.split(' ').first;
}

@immutable
class Subtask {
  const Subtask(this.title, {this.who, this.done = false});
  final String title;
  final String? who;
  final bool done;

  Subtask toggled() => Subtask(title, who: who, done: !done);

  Map<String, dynamic> toJson() => {'title': title, 'who': who, 'done': done};
  factory Subtask.fromJson(Map<String, dynamic> j) =>
      Subtask(j['title'] as String, who: j['who'] as String?, done: j['done'] as bool? ?? false);
}

/// A comment on a ticket.
@immutable
class Note {
  const Note(this.by, this.at, this.body);
  final String by, body;
  final DateTime at;

  Map<String, dynamic> toJson() => {'by': by, 'at': at.toIso8601String(), 'body': body};
  factory Note.fromJson(Map<String, dynamic> j) =>
      Note(j['by'] as String, DateTime.parse(j['at'] as String), j['body'] as String);
}

@immutable
class Ticket {
  const Ticket({
    required this.id,
    required this.title,
    this.stage = Stage.todo,
    this.previous,
    this.priority = Priority.normal,
    this.about = '',
    this.starts,
    this.due,
    this.who = const [],
    this.subtasks = const [],
    this.notes = const [],
  });

  final int id;
  final String title, about;
  final Stage stage;

  /// Where it was before its last move, so a delivered ticket can be brought back.
  final Stage? previous;
  final Priority priority;
  final DateTime? starts, due;
  final List<String> who;
  final List<Subtask> subtasks;

  /// Newest first.
  final List<Note> notes;

  String get code => 'RW-$id';
  bool get delivered => stage == Stage.delivered;
  bool get hot => !delivered && priority.hot;
  bool lateOn(DateTime day) => !delivered && due != null && daysBetween(day, due!) < 0;
  int get stepsDone => subtasks.where((s) => s.done).length;

  bool matches(String query) {
    final q = query.trim().toLowerCase();
    return q.isEmpty || title.toLowerCase().contains(q) || code.toLowerCase().contains(q.replaceAll(' ', ''));
  }

  Ticket copyWith({
    String? title,
    String? about,
    Stage? stage,
    Stage? previous,
    Priority? priority,
    DateTime? Function()? starts,
    DateTime? Function()? due,
    List<String>? who,
    List<Subtask>? subtasks,
    List<Note>? notes,
  }) => Ticket(
    id: id,
    title: title ?? this.title,
    about: about ?? this.about,
    stage: stage ?? this.stage,
    previous: previous ?? this.previous,
    priority: priority ?? this.priority,
    starts: starts == null ? this.starts : starts(),
    due: due == null ? this.due : due(),
    who: who ?? this.who,
    subtasks: subtasks ?? this.subtasks,
    notes: notes ?? this.notes,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'about': about,
    'stage': stage.name,
    'previous': previous?.name,
    'priority': priority.name,
    'starts': starts == null ? null : dayKey(starts!),
    'due': due == null ? null : dayKey(due!),
    'who': who,
    'subtasks': [for (final s in subtasks) s.toJson()],
    'notes': [for (final n in notes) n.toJson()],
  };

  factory Ticket.fromJson(Map<String, dynamic> j) => Ticket(
    id: j['id'] as int,
    title: j['title'] as String,
    about: j['about'] as String? ?? '',
    stage: Stage.values.byName(j['stage'] as String),
    previous: j['previous'] == null ? null : Stage.values.byName(j['previous'] as String),
    priority: Priority.values.byName(j['priority'] as String),
    starts: _date(j['starts']),
    due: _date(j['due']),
    who: _strings(j['who']),
    subtasks: [for (final s in j['subtasks'] as List) Subtask.fromJson(s as Map<String, dynamic>)],
    notes: [for (final n in j['notes'] as List) Note.fromJson(n as Map<String, dynamic>)],
  );
}

enum Tone { violet, blue, amber }

@immutable
class Meeting {
  const Meeting({
    required this.id,
    required this.title,
    required this.start,
    required this.length,
    this.day,
    this.skipped = const [],
    this.who = const [],
    this.tone = Tone.blue,
    this.about = '',
  });

  final String id, title, about;

  /// The date, or null for a meeting that happens every working day.
  final DateTime? day;

  /// Dates on which a daily meeting was cancelled.
  final List<String> skipped;

  /// In hours: 10.25 is a quarter past ten.
  final double start, length;
  final List<String> who;
  final Tone tone;

  bool get daily => day == null;
  double get end => start + length;
  bool fallsOn(DateTime d) => daily ? isWorkday(d) && !skipped.contains(dayKey(d)) : sameDay(day!, d);
  bool overlaps(double from, double to) => start < to - 0.001 && from < end - 0.001;

  Meeting copyWith({DateTime? day, double? start, double? length, List<String>? skipped}) => Meeting(
    id: id,
    title: title,
    about: about,
    day: day ?? this.day,
    start: start ?? this.start,
    length: length ?? this.length,
    skipped: skipped ?? this.skipped,
    who: who,
    tone: tone,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'about': about,
    'day': day == null ? null : dayKey(day!),
    'skipped': skipped,
    'start': start,
    'length': length,
    'who': who,
    'tone': tone.name,
  };

  factory Meeting.fromJson(Map<String, dynamic> j) => Meeting(
    id: j['id'] as String,
    title: j['title'] as String,
    about: j['about'] as String? ?? '',
    day: _date(j['day']),
    skipped: _strings(j['skipped']),
    start: (j['start'] as num).toDouble(),
    length: (j['length'] as num).toDouble(),
    who: _strings(j['who']),
    tone: Tone.values.byName(j['tone'] as String),
  );
}

/// A chat: a whole space, a group or one person.
@immutable
class Chat {
  const Chat({
    required this.id,
    required this.name,
    required this.color,
    required this.people,
    this.person,
    this.online = false,
    this.space = false,
    this.about = '',
  });

  final String id, name, about;
  final Color color;

  /// Set when this is a chat with one person.
  final String? person;
  final bool online, space;

  /// Everyone else in it. The first one answers.
  final List<String> people;
}

@immutable
class Message {
  const Message(this.by, this.at, this.body, {this.seen = true, this.hearts = const [], this.to});
  final String by, body;
  final DateTime at;
  final bool seen;

  /// Who liked it.
  final List<String> hearts;

  /// What it answers: who said it, and what.
  final (String, String)? to;

  Message read() => Message(by, at, body, hearts: hearts, to: to);
  Message hearted(String who) => Message(
    by,
    at,
    body,
    seen: seen,
    to: to,
    hearts: hearts.contains(who) ? ([...hearts]..remove(who)) : [...hearts, who],
  );

  Map<String, dynamic> toJson() => {
    'by': by,
    'at': at.toIso8601String(),
    'body': body,
    if (hearts.isNotEmpty) 'hearts': hearts,
    if (to case (final by, final body)) 'to': {'by': by, 'body': body},
  };
  factory Message.fromJson(Map<String, dynamic> j) => Message(
    j['by'] as String,
    DateTime.parse(j['at'] as String),
    j['body'] as String,
    hearts: _strings(j['hearts']),
    to: switch (j['to']) {
      {'by': final String by, 'body': final String body} => (by, body),
      _ => null,
    },
  );
}

/// Something in the bell menu. [opens] is "ticket:1", "chat:g2" or "calendar".
@immutable
class Notice {
  const Notice(this.id, this.text, this.at, this.opens, {this.who, this.unread = true});
  final int id;
  final String text, opens;
  final String? who;
  final DateTime at;
  final bool unread;

  Notice read([bool unread = false]) => Notice(id, text, at, opens, who: who, unread: unread);

  Map<String, dynamic> toJson() => {
    'id': id,
    'text': text,
    'at': at.toIso8601String(),
    'opens': opens,
    'who': who,
    'unread': unread,
  };
  factory Notice.fromJson(Map<String, dynamic> j) => Notice(
    j['id'] as int,
    j['text'] as String,
    DateTime.parse(j['at'] as String),
    j['opens'] as String,
    who: j['who'] as String?,
    unread: j['unread'] as bool? ?? false,
  );
}

/// A list of tickets inside the space. Only the first one has tickets for now.
@immutable
class Space {
  const Space(this.name, this.kind, this.color, {this.count, this.real = false});
  final String name, kind;
  final Color color;
  final int? count;
  final bool real;
}
