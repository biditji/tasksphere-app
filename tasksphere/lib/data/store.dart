import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'dates.dart';
import 'models.dart';
import 'sample.dart';

enum Look { day, night, auto }

/// A short message at the bottom, with at most one thing to do about it.
class ToastMessage {
  ToastMessage(this.text, {this.action, this.onAction, this.ball}) : id = _next++;
  static int _next = 0;

  final int id;
  final String text;
  final String? action;
  final VoidCallback? onAction;

  /// The ticket it is about, to show its ball.
  final int? ball;

  Duration get life => Duration(seconds: action == null ? 3 : 6);
}

@immutable
class HuddleCall {
  const HuddleCall(this.chat, this.startedAt, {this.muted = false});
  final Chat chat;
  final DateTime startedAt;
  final bool muted;
}

/// Everything the app knows. Every screen reads the same tickets, meetings and
/// chats from here, and each change is saved on the phone.
class Store extends ChangeNotifier {
  Store(this.clock, {this.load, this.save}) {
    _fill(Sample(clock.now));
  }

  /// Opens the store with whatever was saved last time.
  static Future<Store> open(Clock clock) async {
    const key = 'tasksphere.state.v1';
    final box = SharedPreferencesAsync();
    final store = Store(clock, load: () => box.getString(key), save: (json) => box.setString(key, json));
    await store.restore();
    return store;
  }

  final Clock clock;
  final Future<String?> Function()? load;
  final Future<void> Function(String json)? save;

  late List<Ticket> tickets;
  late List<Meeting> meetings;
  late Map<String, List<Message>> talks;
  late List<Notice> notices;
  late Map<String, int> unread;
  bool signedIn = false;

  Look look = Look.day;

  // These change often or briefly, so they do not rebuild whole screens.
  final toast = ValueNotifier<ToastMessage?>(null);
  final huddle = ValueNotifier<HuddleCall?>(null);
  final typing = ValueNotifier<String?>(null);

  Timer? _saving;
  final List<Timer> _replies = [];

  void _fill(Sample sample) {
    tickets = sample.tickets();
    meetings = sample.meetings();
    talks = sample.talks();
    notices = sample.notices();
    unread = {'g2': 1};
  }

  // ---------- saving ----------

  /// Reads what was saved last time; without that, the sample content stays.
  Future<void> restore() async {
    try {
      final text = await load?.call();
      if (text == null) return;
      final j = jsonDecode(text) as Map<String, dynamic>;
      List<T> all<T>(String key, T Function(Map<String, dynamic>) read) => [
        for (final x in j[key] as List) read(x as Map<String, dynamic>),
      ];
      final t = all('tickets', Ticket.fromJson), m = all('meetings', Meeting.fromJson);
      final n = all('notices', Notice.fromJson);
      final chatLog = (j['talks'] as Map<String, dynamic>).map(
        (k, v) => MapEntry(k, [for (final x in v as List) Message.fromJson(x as Map<String, dynamic>)]),
      );
      tickets = t;
      meetings = m;
      notices = n;
      talks = {for (final c in chats) c.id: chatLog[c.id] ?? const []};
      unread = (j['unread'] as Map<String, dynamic>).cast<String, int>();
      look = Look.values.byName(j['look'] as String);
      signedIn = j['signedIn'] as bool;
    } catch (e) {
      // Saved by an older version, or damaged: the sample content is already in place.
      debugPrint('Could not read the saved state: $e');
    }
  }

  void _set(VoidCallback change) {
    change();
    _saving?.cancel();
    _saving = Timer(const Duration(milliseconds: 300), flush);
    notifyListeners();
  }

  /// Writes any waiting change now; also called when the app goes to the background.
  void flush() {
    if (_saving == null) return;
    _saving?.cancel();
    _saving = null;
    save
        ?.call(
          jsonEncode({
            'tickets': tickets,
            'meetings': meetings,
            'notices': notices,
            'talks': talks,
            'unread': unread,
            'look': look.name,
            'signedIn': signedIn,
          }),
        )
        .catchError((Object e) => debugPrint('Could not save: $e'));
  }

  void say(String text, {String? action, VoidCallback? onAction, int? ball}) =>
      toast.value = ToastMessage(text, action: action, onAction: onAction, ball: ball);
  void notYet(String what) => say('$what isn’t built yet');

  // ---------- account ----------

  void signIn() => _set(() => signedIn = true);
  void signOut() {
    huddle.value = null;
    toast.value = null;
    _set(() => signedIn = false);
  }

  void setLook(Look value) => _set(() => look = value);

  void startOver() {
    _set(() => _fill(Sample(clock.now)));
    say('Sample tickets, meetings and chats are back');
  }

  // ---------- tickets ----------

  Ticket? ticket(int id) => tickets.where((t) => t.id == id).firstOrNull;
  List<Ticket> inStage(Stage s) => [
    for (final t in tickets)
      if (t.stage == s) t,
  ];
  List<Ticket> get mine => [
    for (final t in tickets)
      if (t.who.contains(me)) t,
  ];

  void setDue(int id, DateTime? due) {
    final was = ticket(id)?.due;
    updateTicket(id, (t) => t.copyWith(due: () => due));
    say(
      due == null ? 'No due date' : 'Due ${longDate(due)}',
      action: 'Undo',
      onAction: () => updateTicket(id, (t) => t.copyWith(due: () => was)),
      ball: id,
    );
  }

  void updateTicket(int id, Ticket Function(Ticket t) change) =>
      _set(() => tickets = [for (final t in tickets) t.id == id ? change(t) : t]);

  int? _firstIn(Stage s, {int? except}) => tickets.where((t) => t.stage == s && t.id != except).firstOrNull?.id;

  /// The ticket right below this one, so an undo can put it back in the same spot.
  int? below(int id) {
    final t = ticket(id);
    if (t == null) return null;
    final column = inStage(t.stage), i = column.indexWhere((x) => x.id == id);
    return i + 1 < column.length ? column[i + 1].id : null;
  }

  /// Puts a ticket in a stage, above another ticket or last.
  void place(int id, Stage to, int? above) {
    final old = ticket(id);
    if (old == null) return;
    final moved = old.stage == to ? old : old.copyWith(stage: to, previous: old.stage);
    final rest = [
      for (final t in tickets)
        if (t.id != id) t,
    ];
    var at = above == null ? -1 : rest.indexWhere((t) => t.id == above);
    if (at < 0) at = rest.lastIndexWhere((t) => t.stage == to) + 1;
    if (at == 0 && above == null) at = rest.length;
    _set(() => tickets = rest..insert(at, moved));
  }

  /// Moves a ticket to the top of a stage and offers an undo.
  void moveTo(int id, Stage to) => drop(id, to, _firstIn(to, except: id));

  void drop(int id, Stage to, int? above) {
    final t = ticket(id);
    if (t == null) return;
    final from = t.stage, was = below(id);
    if (from == to && above == was) return;
    place(id, to, above);
    if (from != to) {
      say(
        to == Stage.delivered ? 'Delivered' : 'Moved to ${to.label}',
        action: 'Undo',
        onAction: () => place(id, from, was),
        ball: id,
      );
    }
  }

  /// The number the next new ticket gets.
  int get nextId => tickets.fold(0, (top, t) => t.id > top ? t.id : top) + 1;

  int addTicket({
    required String title,
    Stage stage = Stage.todo,
    Priority priority = Priority.normal,
    List<String> who = const [],
    DateTime? due,
  }) {
    final id = nextId;
    final t = Ticket(id: id, title: title, stage: stage, priority: priority, who: who, due: due);
    _set(() => tickets = [...tickets, t]);
    return id;
  }

  void comment(int id, String body) =>
      updateTicket(id, (t) => t.copyWith(notes: [Note(me, clock.now, body), ...t.notes]));

  // ---------- meetings ----------

  List<Meeting> meetingsOn(DateTime day) =>
      [
        for (final m in meetings)
          if (m.fallsOn(day)) m,
      ]..sort((a, b) {
        final byStart = a.start.compareTo(b.start);
        return byStart != 0 ? byStart : a.length.compareTo(b.length);
      });

  List<Meeting> clashes(DateTime day, double from, double to, {String? except}) => [
    for (final m in meetingsOn(day))
      if (m.id != except && m.overlaps(from, to)) m,
  ];

  void book(Meeting m) {
    _set(() => meetings = [...meetings, m]);
    say(
      'Booked for ${shortDate(m.day!)}, ${hourText(m.start)}',
      action: 'Undo',
      onAction: () => _set(() => meetings = [...meetings]..removeWhere((x) => x.id == m.id)),
    );
  }

  /// Moves a meeting to another time or day, or makes it longer or shorter.
  void moveMeeting(Meeting m, double start, {double? length, DateTime? day}) {
    final was = m.day;
    if (was == null) return;
    final long = length ?? m.length, on = day ?? was, stays = sameDay(on, was);
    if (m.start == start && m.length == long && stays) return;
    void put(DateTime on, double at, double long) => _set(
      () => meetings = [for (final x in meetings) x.id == m.id ? x.copyWith(day: on, start: at, length: long) : x],
    );
    put(on, start, long);
    final hit = clashes(on, start, start + long, except: m.id).firstOrNull;
    final what = m.length != long
        ? '${m.title} now takes ${lasts(long)}'
        : '${m.title} moved to ${stays ? '' : '${weekdays[on.weekday - 1]}, '}${hourText(start)}';
    say(
      '$what${hit == null ? '' : ', which clashes with ${hit.title}'}',
      action: 'Undo',
      onAction: () => put(was, m.start, m.length),
    );
  }

  /// Cancels a meeting, or only this one day of a daily meeting.
  void cancelMeeting(Meeting m, DateTime day) {
    if (m.daily) {
      void skip(List<String> days) =>
          _set(() => meetings = [for (final x in meetings) x.id == m.id ? x.copyWith(skipped: days) : x]);
      skip([...m.skipped, dayKey(day)]);
      say('Cancelled “${m.title}” on ${longDate(day)}', action: 'Undo', onAction: () => skip(m.skipped));
    } else {
      _set(() => meetings = [...meetings]..removeWhere((x) => x.id == m.id));
      say('Cancelled “${m.title}”', action: 'Undo', onAction: () => _set(() => meetings = [...meetings, m]));
    }
  }

  // ---------- chats ----------

  Chat chat(String id) => chats.firstWhere((c) => c.id == id, orElse: () => chats.first);
  int get unreadTotal => unread.values.fold(0, (a, b) => a + b);

  void readChat(String id) {
    if ((unread[id] ?? 0) > 0) _set(() => unread = {...unread, id: 0});
  }

  void unreadChat(String id) => _set(() => unread = {...unread, id: max(1, unread[id] ?? 0)});

  void heart(String id, int index, [String who = me]) => _set(
    () => talks = {
      ...talks,
      id: [for (final (i, m) in talks[id]!.indexed) i == index ? m.hearted(who) : m],
    },
  );

  void send(String id, String body, {(String, String)? to}) {
    _set(
      () => talks = {
        ...talks,
        id: [...?talks[id], Message(me, clock.now, body, seen: false, to: to)],
      },
    );
    for (final t in _replies) {
      t.cancel();
    }
    _replies
      ..clear()
      ..add(
        Timer(const Duration(milliseconds: 1300), () {
          _set(
            () => talks = {
              ...talks,
              id: [for (final m in talks[id]!) m.read()],
            },
          );
          typing.value = id;
        }),
      )
      ..add(
        Timer(const Duration(milliseconds: 4200), () {
          typing.value = null;
          // Nobody can answer yet, so they like it instead.
          final talk = talks[id]!, last = talk.lastIndexWhere((m) => m.by == me), who = chat(id).people.first;
          if (last >= 0 && !talk[last].hearts.contains(who)) heart(id, last, who);
        }),
      );
  }

  void toggleHuddle(Chat c) => huddle.value = huddle.value?.chat.id == c.id ? null : HuddleCall(c, clock.now);
  void toggleMute() {
    final h = huddle.value;
    if (h != null) huddle.value = HuddleCall(h.chat, h.startedAt, muted: !h.muted);
  }

  // ---------- notifications ----------

  bool get hasNews => notices.any((n) => n.unread);
  void readNotices([int? id]) =>
      _set(() => notices = [for (final n in notices) id == null || n.id == id ? n.read() : n]);

  void turnNotice(int id) => _set(() => notices = [for (final n in notices) n.id == id ? n.read(!n.unread) : n]);

  @override
  void dispose() {
    flush();
    for (final t in _replies) {
      t.cancel();
    }
    toast.dispose();
    huddle.dispose();
    typing.dispose();
    super.dispose();
  }
}
