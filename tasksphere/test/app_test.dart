import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tasksphere/app.dart';
import 'package:tasksphere/data/dates.dart';
import 'package:tasksphere/data/models.dart';
import 'package:tasksphere/data/store.dart';
import 'package:tasksphere/pages/row.dart';

final _morning = DateTime(2026, 12, 28, 10, 30);

/// Starts the app at half past ten on a Monday, with the sample content.
Future<Store> _start(WidgetTester t, {Size size = const Size(411, 914), double text = 1, bool night = false}) async {
  await t.runAsync(() => (FontLoader('Mona')..addFont(rootBundle.load('assets/fonts/MonaSans.ttf'))).load());
  t.view
    ..devicePixelRatio = 1
    ..physicalSize = size;
  t.platformDispatcher.textScaleFactorTestValue = text;
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearAllTestValues);
  final store = Store(Clock(startAt: _morning))..signIn();
  if (night) store.setLook(Look.night);
  await t.pumpWidget(TaskSphere(store: store));
  await _wait(t, 3000);
  return store;
}

/// Lets things move for a while. Some never rest, so there is no pumpAndSettle.
Future<void> _wait(WidgetTester t, [int ms = 1100]) async {
  for (var i = 0; i < ms ~/ 16; i++) {
    await t.pump(const Duration(milliseconds: 16));
  }
}

Future<void> _tap(WidgetTester t, Pattern label) async {
  await t.tap(find.bySemanticsLabel(label).last, warnIfMissed: false);
  await _wait(t);
}

Future<void> _stop(WidgetTester t, Store store) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 8));
  store.dispose();
  store.clock.dispose();
}

void main() {
  // A page that does not fit throws an error, which fails the test.
  for (final (name, size, text, night) in [
    ('a very small phone', const Size(320, 568), 1.0, false),
    ('a common phone at night', const Size(411, 914), 1.0, true),
    ('a phone with very large text', const Size(411, 914), 2.0, false),
    ('a tablet', const Size(1100, 760), 1.0, false),
  ]) {
    testWidgets('every page fits on $name', (t) async {
      final store = await _start(t, size: size, text: text, night: night);
      await _tap(t, RegExp('^Board'));
      await _tap(t, 'Show as tubes');
      await _tap(t, 'Show as list');
      await _tap(t, 'Show as cards');
      await _tap(t, RegExp('^RW-17,'));
      expect(find.text('About'), findsOneWidget);
      await _tap(t, 'Close');
      await _tap(t, RegExp('^Chat'));
      await t.tap(find.text('RFID Dev Team').last);
      await _wait(t);
      await _tap(t, 'Start a huddle');
      await _tap(t, RegExp('^Huddle in RFID Dev Team'));
      await _tap(t, 'Make it small');
      await _tap(t, 'Leave the huddle');
      await _tap(t, 'Back');
      await _tap(t, RegExp('^Calendar'));
      await _tap(t, 'New meeting');
      await _tap(t, 'Close');
      await _tap(t, RegExp('^Home'));
      for (final label in [RegExp('^New ticket'), RegExp('^Notifications'), 'Your account', 'Search']) {
        await _tap(t, label);
        await _tap(t, 'Close');
      }
      await _stop(t, store);
    });
  }

  testWidgets('the bar rolls into the corner on the way down and opens again on the way up', (t) async {
    final store = await _start(t);
    expect(find.bySemanticsLabel('Show the menu'), findsNothing);
    await t.drag(find.byType(TicketRow).at(3), const Offset(0, -300));
    await _wait(t);
    expect(find.bySemanticsLabel('Show the menu'), findsOneWidget);
    await t.drag(find.byType(TicketRow).at(3), const Offset(0, 300));
    await _wait(t);
    expect(find.bySemanticsLabel('Show the menu'), findsNothing);
    await _stop(t, store);
  });

  testWidgets('a pulled row delivers its ticket, and Undo brings it back', (t) async {
    final store = await _start(t);
    final id = t.widget<TicketRow>(find.byType(TicketRow).first).ticket.id, stage = store.ticket(id)!.stage;
    await t.timedDrag(find.byType(TicketRow).first, const Offset(280, 0), const Duration(milliseconds: 400));
    await _wait(t);
    expect(store.ticket(id)!.stage, Stage.values.last);
    await t.tap(find.text('Undo'));
    await _wait(t);
    expect(store.ticket(id)!.stage, stage);
    await _stop(t, store);
  });

  testWidgets('a new ticket understands who, when and how urgent', (t) async {
    final store = await _start(t);
    await _tap(t, RegExp('^New ticket'));
    await t.enterText(find.byType(TextField), 'Print labels @Riya tomorrow urgent');
    await _wait(t);
    await t.tap(find.text('Add ticket'));
    await _wait(t);
    final made = store.tickets.last;
    expect(made.title, 'Print labels');
    expect(made.priority, Priority.urgent);
    expect(made.due, DateTime(2026, 12, 29));
    expect(made.who, hasLength(1));
    await _stop(t, store);
  });

  testWidgets('what you change is still there after a restart', (t) async {
    String? saved;
    final clock = Clock(startAt: _morning);
    final store = Store(clock, save: (json) async => saved = json);
    store
      ..signIn()
      ..setLook(Look.night)
      ..comment(1, 'Works on gate 2')
      ..send('g2', 'Checking now')
      ..moveTo(1, Stage.testing);
    final id = store.addTicket(title: 'Scan history', due: DateTime(2026, 12, 30));
    store.dispose();

    final again = Store(clock, load: () async => saved);
    await again.restore();
    expect(again.signedIn, isTrue);
    expect(again.look, Look.night);
    expect(again.ticket(1)!.stage, Stage.testing);
    expect(again.ticket(1)!.notes.first.body, 'Works on gate 2');
    expect(again.talks['g2']!.last.body, 'Checking now');
    expect(again.ticket(id)!.due, DateTime(2026, 12, 30));
    expect(again.tickets.length, store.tickets.length);
    again.dispose();
    clock.dispose();
  });
}
