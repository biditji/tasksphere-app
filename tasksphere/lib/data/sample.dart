import 'package:flutter/material.dart';

import 'dates.dart';
import 'models.dart';

/// Who is signed in.
const me = 'VP';

const people = <String, Person>{
  'VP': Person('VP', 'Vikalp Paliwal', Color(0xFF8A5A3C)),
  'AM': Person('AM', 'Aarav Mehta', Color(0xFF47617D)),
  'RJ': Person('RJ', 'Riya Jain', Color(0xFFB04E1E)),
  'KV': Person('KV', 'Karan Verma', Color(0xFF75598A)),
  'NS': Person('NS', 'Neha Sharma', Color(0xFF2C6E7C)),
};
const team = ['VP', 'AM', 'RJ', 'KV'];

const spaceName = 'Virtualsphere Products';
const spaces = [
  Space('RFID Warehouse App v2', 'Agile', Color(0xFF0B63D6), real: true),
  Space('School Attendance', 'Scrum', Color(0xFF6450D8), count: 3),
  Space('Jewellery ERP', 'SDLC', Color(0xFFA85B00), count: 2),
  Space('Lead follow-ups', 'Sales & Marketing', Color(0xFF0C7A6B)),
];

const chats = [
  Chat(
    id: 's1',
    name: 'Virtualsphere Products',
    color: Color(0xFF0B63D6),
    space: true,
    about: '4 members',
    people: ['AM', 'RJ'],
  ),
  Chat(id: 's2', name: 'Sales & Marketing', color: Color(0xFF0C7A6B), space: true, about: '5 members', people: ['AM']),
  Chat(id: 'g2', name: 'RFID Dev Team', color: Color(0xFF6450D8), about: 'Aarav, Riya and you', people: ['RJ', 'AM']),
  Chat(
    id: 'd1',
    name: 'Aarav Mehta',
    color: Color(0xFF47617D),
    person: 'AM',
    online: true,
    about: 'Online',
    people: ['AM'],
  ),
  Chat(
    id: 'd3',
    name: 'Riya Jain',
    color: Color(0xFFB04E1E),
    person: 'RJ',
    about: 'Last seen this morning',
    people: ['RJ'],
  ),
];

/// "Recent activity" on Home: who, what, where, and what it opens.
const news = [
  ('AM', 'Reader firmware updated on gate 2, please retest.', 'RW-1', 'ticket:1'),
  ('AM', 'Morning team, client demo moved to Friday.', 'Virtualsphere Products', 'chat:s1'),
  ('RJ', 'Build 2.3 is on staging.', 'RFID Dev Team', 'chat:g2'),
];

/// Sample content, dated around the moment the app is first opened.
class Sample {
  Sample(this.now);
  final DateTime now;

  DateTime get _today => dayOf(now);
  DateTime _in(int days) => addDays(_today, days);

  /// This morning, or yesterday morning if it is not that late yet.
  DateTime _morning(int hour, int minute) {
    final t = DateTime(now.year, now.month, now.day, hour, minute);
    return t.isBefore(now) ? t : t.subtract(const Duration(days: 1));
  }

  Note _passed() => Note('VP', _morning(9, 12), 'All formula tests pass (Nov 2026 UAT data).');

  List<Ticket> tickets() {
    List<Subtask> steps(List<String> titles) => [for (final t in titles) Subtask(t, who: 'VP')];
    const pages = [
      'Analytics Intelligence V2',
      'Salon Heatmap V2',
      'Booking Intelligence V2',
      'Service Intelligence V2',
      'Salon Category Intelligence V2',
      'User Analytics Overview V2',
      'Click & Interaction V2',
      'User Analytics 360 V2',
      'Behavior Analytics V2',
      'Growth Dashboard V2',
      'Deep User Insights V2',
      'Partner Details V2',
    ];
    return [
      Ticket(id: 3, stage: Stage.backlog, title: 'Warehouse transfer report', due: _in(14), who: const ['AM']),
      Ticket(
        id: 17,
        title: 'Dashboard V2 – Formula Tests',
        priority: Priority.high,
        who: const ['VP'],
        about: 'Checks total bookings, cancellations, revenue, CAC, GMV, partners, users and alerts. File: 03-dashboard-v2.spec.js.',
        notes: [Note('VP', _morning(9, 20), '2 screen tests need Playwright browser installed.'), _passed()],
      ),
      Ticket(
        id: 16,
        title: 'Admin Panel Testing – Report Dashboard',
        who: const ['VP'],
        about: 'Automated formula tests for all 13 Report Dashboard pages, checked against live UAT data (read only). 172 tests, all formula tests passing.',
        subtasks: steps([
          'Salon Heatmap V2 tests',
          'Booking Intelligence V2 tests',
          'Dashboard V2 tests',
          'Partner Details V2 tests',
          'Salon Category Intelligence V2 tests',
          'Service Intelligence V2 tests',
          'User Analytics Overview V2 tests',
          'Click & Interaction V2 tests',
          'User Analytics 360 V2 tests',
          'Behavior Analytics V2 tests',
          'Growth Dashboard V2 tests',
          'Deep User Insights V2 tests',
          'Analytics Intelligence V2 tests',
          'Install Playwright browser, re-run screen tests',
        ]),
      ),
      Ticket(
        id: 31,
        title: 'Behavior Analytics – “Irregular” 60-Day Rule Mismatch',
        who: const ['VP'],
        about: 'The sheet and the screen label say “60+ days”, but the code counts only “more than 60 days”. This moved 1 customer in Nov.',
        subtasks: steps([
          'Decide: 60+ or more than 60',
          'Update code or sheet + label',
          'Update test in 10-behavior-analytics-v2.spec.js',
        ]),
      ),
      const Ticket(
        id: 30,
        title: 'Install Playwright Browser – Re-run Screen Tests',
        priority: Priority.low,
        who: ['VP'],
        about: '2 Dashboard V2 screen tests fail because the test browser isn’t installed. Run npx playwright install chromium, then re-run the tests.',
      ),
      const Ticket(id: 4, title: 'Low-stock SMS alerts', priority: Priority.low),
      for (final (i, name) in pages.indexed)
        Ticket(id: 18 + i, title: '$name – Formula Tests', who: const ['VP'], notes: [_passed()]),
      Ticket(
        id: 32,
        title: 'Click & Interaction – Tap Area Share Mismatch',
        priority: Priority.low,
        who: const ['VP'],
        subtasks: steps(['Confirm the correct formula', 'Update sheet or code']),
      ),
      Ticket(
        id: 33,
        title: 'Update CLAUDE.md – Analytics Pages Have APIs',
        priority: Priority.low,
        who: const ['VP'],
        subtasks: steps(['Rewrite the analytics pages section']),
      ),
      Ticket(
        id: 1,
        stage: Stage.progress,
        title: 'Gate reader In/Out API',
        priority: Priority.urgent,
        starts: _in(-5),
        due: _in(-1),
        who: const ['VP', 'RJ'],
        about: 'REST + socket endpoints for UHF gate readers; detect In vs Out by antenna.',
        subtasks: const [
          Subtask('Socket listener for reader events', who: 'RJ', done: true),
          Subtask('Debounce duplicate tag reads', who: 'VP'),
          Subtask('Write API docs'),
        ],
        notes: [
          Note('VP', _morning(9, 35), 'Retested – In events working, Out pending.'),
          Note('AM', _morning(9, 5), 'Reader firmware updated on gate 2, please retest.'),
        ],
      ),
      Ticket(
        id: 2,
        stage: Stage.progress,
        title: 'Handheld stock count sync',
        priority: Priority.high,
        starts: _in(-3),
        due: _in(6),
        who: const ['RJ'],
        about: 'Sync offline scans and show variance report.',
        subtasks: const [
          Subtask('Offline queue', who: 'RJ', done: true),
          Subtask('Variance report', who: 'RJ'),
        ],
      ),
      Ticket(
        id: 5,
        stage: Stage.update,
        title: 'Tag encoding screen fixes',
        priority: Priority.high,
        starts: _in(-6),
        due: _in(1),
        who: const ['RJ'],
        about: '128-bit EPC write fails on second attempt.',
        notes: [Note('AM', _morning(8, 50), 'QA: reproducible on handheld H2.')],
      ),
      Ticket(
        id: 6,
        stage: Stage.approved,
        title: 'Client UAT sign-off',
        starts: _in(-4),
        due: _in(3),
        who: const ['AM'],
      ),
      Ticket(
        id: 7,
        stage: Stage.delivered,
        title: 'Multi-warehouse setup',
        starts: _in(-25),
        due: _in(-12),
        who: const ['VP', 'AM'],
      ),
    ];
  }

  /// The gate retest is the next one still ahead at 11:00.
  DateTime get _retest {
    final d = focusDay(now);
    return sameDay(d, now) && hourOf(now) >= 11 ? nextWorkday(d) : d;
  }

  DateTime get _demo {
    var d = addDays(_retest, 1);
    while (d.weekday != DateTime.friday) {
      d = addDays(d, 1);
    }
    return d;
  }

  List<Meeting> meetings() => [
    const Meeting(
      id: 'standup',
      title: 'Daily stand-up',
      start: 10,
      length: .25,
      tone: Tone.violet,
      who: ['AM', 'RJ', 'VP', 'KV', 'NS'],
      about: 'Quick round: what you finished, what’s next, and anything blocking you.',
    ),
    Meeting(
      id: 'retest',
      title: 'Gate API retest',
      day: _retest,
      start: 11,
      length: 1,
      who: const ['VP', 'RJ', 'AM'],
      about: 'Retest In/Out events on gate 2 after the reader firmware update (RW-1).',
    ),
    Meeting(
      id: 'demo',
      title: 'Client demo',
      day: _demo,
      start: 15,
      length: 1,
      tone: Tone.amber,
      who: const ['VP', 'AM', 'RJ'],
      about: 'RFID Warehouse App v2 walkthrough for the client.',
    ),
  ];

  Map<String, List<Message>> talks() => {
    's1': [
      Message('AM', _morning(9, 14), 'Morning team, client demo moved to Friday.'),
      Message('VP', _morning(9, 20), 'Noted. Gate API will be ready by Thursday.'),
      Message('RJ', _morning(9, 41), 'Stock count sync done today.'),
    ],
    's2': [],
    'g2': [Message('RJ', _morning(9, 41), 'Build 2.3 is on staging.')],
    'd1': [
      Message('AM', _morning(9, 2), 'Hey, can we quickly discuss the gate API?'),
      Message('VP', _morning(9, 3), 'Sure, start a huddle in 5 min'),
    ],
    'd3': [Message('RJ', _morning(8, 30), 'Leave applied on greytHR for Monday')],
  };

  List<Notice> notices() {
    final when = sameDay(_retest, now)
        ? ''
        : daysBetween(now, _retest) == 1
        ? 'tomorrow '
        : 'on ${weekdays[_retest.weekday - 1]} ';
    return [
      Notice(
        1,
        'Aarav mentioned you on RW-1: “Reader firmware updated on gate 2, please retest.”',
        now.subtract(const Duration(minutes: 5)),
        'ticket:1',
        who: 'AM',
      ),
      Notice(2, 'Riya posted in RFID Dev Team: “Build 2.3 is on staging.”', _morning(9, 41), 'chat:g2', who: 'RJ'),
      Notice(
        3,
        'Gate API retest starts ${when}at 11:00 with Riya and Aarav',
        _morning(8, 0),
        'calendar',
        unread: false,
      ),
    ];
  }
}
