import 'package:flutter/widgets.dart';

import 'data/dates.dart';
import 'data/store.dart';
import 'look/icons.dart';
import 'shell/dock.dart';
import 'shell/hand.dart';

enum Place {
  home('Home', Glyph.home),
  board('Board', Glyph.board),
  chat('Chat', Glyph.chat),
  calendar('Calendar', Glyph.calendar);

  const Place(this.label, this.glyph);
  final String label;
  final Glyph glyph;
}

/// The free space next to whatever bar there is at the bottom right now:
/// how far it is above the bottom of the screen, how much is taken on the right, and
/// whether a running huddle may show there.
typedef Slot = ({double up, double right, bool calls});

/// Every page with a bar says where its slot is; the page on top counts.
class Slots extends ChangeNotifier {
  final _all = <Object, Slot>{};
  Slot get now => _all.values.lastOrNull ?? (up: 24, right: 0, calls: true);

  void put(Object who, Slot slot) {
    if (_all[who] == slot) return;
    _all[who] = slot;
    notifyListeners();
  }

  void remove(Object who) {
    if (!_gone && _all.remove(who) != null) notifyListeners();
  }

  bool _gone = false;
  @override
  void dispose() {
    _gone = true;
    super.dispose();
  }
}

/// Which place is open, which day the calendar shows, and what a finger holds.
class Nav {
  Nav(DateTime day) : day = ValueNotifier(day);

  final place = ValueNotifier(Place.home);

  /// Goes up each time the open place is tapped again: "take me to the top".
  final again = ValueNotifier(0);
  final ValueNotifier<DateTime> day;

  final dock = GlobalKey<DockState>();
  final hand = Hand();
  final slots = Slots();

  /// The black bars that lie on top of each other, one per page; a new one grows out of the last.
  final bars = <ValueGetter<Rect?>>[];

  /// Whether the huddle fills the screen, so that its strip can go.
  final inHuddle = ValueNotifier(false);

  /// What takes a held ticket in the place that is open.
  final zones = <Place, HandZone>{};
  HandZone? get zone => zones[place.value];

  void go(Place to) => to == place.value ? again.value++ : place.value = to;

  void dispose() {
    place.dispose();
    again.dispose();
    day.dispose();
    hand.dispose();
    slots.dispose();
    inHuddle.dispose();
  }
}

/// Hands the store, the clock and the places to every screen.
class AppScope extends InheritedNotifier<Store> {
  const AppScope({super.key, required this.store, required this.nav, required super.child}) : super(notifier: store);

  final Store store;
  final Nav nav;

  Clock get clock => store.clock;

  static AppScope of(BuildContext context) => context.getInheritedWidgetOfExactType<AppScope>()!;
}

extension AppOf on BuildContext {
  /// The store, rebuilding this widget whenever something in it changes.
  Store get store => dependOnInheritedWidgetOfExactType<AppScope>()!.store;

  /// The app's services, without rebuilding. For use in callbacks.
  AppScope get app => AppScope.of(this);
}
