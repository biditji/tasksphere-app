import 'dart:async';
import 'dart:math';

import 'package:flutter/widgets.dart';

/// Meetings can be booked between these hours.
const double opens = 10, shuts = 19.5;

const weekdays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

String _two(int n) => n.toString().padLeft(2, '0');

DateTime dayOf(DateTime t) => DateTime(t.year, t.month, t.day);
DateTime addDays(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);
int daysBetween(DateTime a, DateTime b) =>
    DateTime.utc(b.year, b.month, b.day).difference(DateTime.utc(a.year, a.month, a.day)).inDays;
bool sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;
double hourOf(DateTime t) => t.hour + t.minute / 60 + t.second / 3600;
DateTime mondayOf(DateTime d) => addDays(d, 1 - d.weekday);

bool isWorkday(DateTime d) => d.weekday != DateTime.sunday;
DateTime nextWorkday(DateTime d) {
  var n = addDays(d, 1);
  while (!isWorkday(n)) {
    n = addDays(n, 1);
  }
  return n;
}

/// The day worth looking at: today, or the next working day once today's hours are over.
DateTime focusDay(DateTime now) => isWorkday(now) && hourOf(now) < shuts ? dayOf(now) : nextWorkday(now);

/// 2026-12-28, for storage.
String dayKey(DateTime d) => '${d.year}-${_two(d.month)}-${_two(d.day)}';

/// 10.5 becomes 10:30.
String hourText(double hour) {
  final m = (hour * 60).round();
  return '${_two(m ~/ 60)}:${_two(m % 60)}';
}

String span(double from, double to) => '${hourText(from)}–${hourText(to)}';

/// "30 minutes", "1 h 5 min"
String lasts(double hours) {
  final m = max(1, (hours * 60 - 0.05).ceil()), h = m ~/ 60, r = m % 60;
  if (h > 0) return '$h h${r > 0 ? ' $r min' : ''}';
  return '$r minute${r == 1 ? '' : 's'}';
}

String shortDate(DateTime d) => '${d.day} ${months[d.month - 1].substring(0, 3)}';
String longDate(DateTime d) => '${weekdays[d.weekday - 1]} ${d.day} ${months[d.month - 1]}';

/// The same date in fewer and fewer letters: "Monday 28 December", "Monday 28 Dec", "Mon 28 Dec".
List<String> dateWays(DateTime d) {
  final day = weekdays[d.weekday - 1];
  return [longDate(d), '$day ${shortDate(d)}', '${day.substring(0, 3)} ${shortDate(d)}'];
}

/// "10:42", "Yesterday, 10:42" or "3 Dec, 10:42"
String stamp(DateTime t, DateTime now) {
  final at = '${_two(t.hour)}:${_two(t.minute)}';
  return switch (daysBetween(t, now)) {
    0 => at,
    1 => 'Yesterday, $at',
    _ => '${shortDate(t)}, $at',
  };
}

/// "Just now", "5 min ago", then the time or the date.
String ago(DateTime t, DateTime now) {
  final m = now.difference(t).inMinutes;
  if (m < 1) return 'Just now';
  if (m < 60) return '$m min ago';
  return stamp(t, now);
}

/// The time, refreshed every ten seconds and whenever the app comes back to the front.
///
/// To look at another moment while developing, run with
/// `--dart-define=NOW=2026-12-28T10:30`; the clock then starts there and runs on.
class Clock extends ChangeNotifier with WidgetsBindingObserver {
  Clock({DateTime? startAt}) {
    final from = startAt ?? DateTime.tryParse(const String.fromEnvironment('NOW'));
    if (from != null) _shift = from.difference(DateTime.now());
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(const Duration(seconds: 10), (_) => notifyListeners());
  }

  Duration _shift = Duration.zero;
  late final Timer _timer;

  DateTime get now => DateTime.now().add(_shift);
  double get hour => hourOf(now);
  DateTime get today => dayOf(now);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) notifyListeners();
  }

  @override
  void dispose() {
    _timer.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
