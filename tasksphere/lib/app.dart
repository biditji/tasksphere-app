import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'data/dates.dart';
import 'data/store.dart';
import 'look/feel.dart';
import 'look/reveal.dart';
import 'look/spring.dart';
import 'pages/huddle.dart';
import 'pages/login.dart';
import 'scope.dart';
import 'shell/shell.dart';
import 'shell/slot.dart';
import 'theme.dart';

class TaskSphere extends StatefulWidget {
  const TaskSphere({super.key, required this.store});
  final Store store;

  @override
  State<TaskSphere> createState() => _TaskSphereState();
}

class _TaskSphereState extends State<TaskSphere> with WidgetsBindingObserver {
  static final _themes = [themeFor(Palette.day), themeFor(Palette.dark)];

  Store get _store => widget.store;
  final _navigator = GlobalKey<NavigatorState>();
  late final _nav = Nav(focusDay(_store.clock.now));
  late bool _night = _wantsNight, _inside = _store.signedIn;

  /// Where the logo was last seen: in the middle on the start screen, or where the login left it.
  Rect? _logo;

  bool get _wantsNight => switch (_store.look) {
    Look.day => false,
    Look.night => true,
    Look.auto => WidgetsBinding.instance.platformDispatcher.platformBrightness == Brightness.dark,
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _store.addListener(_check);
    Phone.looks(night: _night);
  }

  /// Only the look and being signed in change the app as a whole.
  void _check() {
    if (_wantsNight == _night && _store.signedIn == _inside) return;
    final turned = _wantsNight != _night;
    setState(() {
      _night = _wantsNight;
      _inside = _store.signedIn;
    });
    if (turned) Phone.looks(night: _night);
  }

  @override
  void didChangePlatformBrightness() => _check();

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.hidden || state == AppLifecycleState.paused) _store.flush();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _store.removeListener(_check);
    _nav.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppScope(
    store: _store,
    nav: _nav,
    child: MaterialApp(
      title: 'TaskSphere',
      debugShowCheckedModeBanner: false,
      navigatorKey: _navigator,
      theme: _themes[_night ? 1 : 0],
      themeAnimationStyle: AnimationStyle.noAnimation,
      home: LayoutBuilder(
        builder: (context, room) => _inside
            ? Shell(from: _logo ?? Rect.fromCircle(center: room.biggest.center(Offset.zero), radius: 48))
            : Login(onOpen: (logo) => _logo = logo),
      ),
      builder: (context, child) {
        Springs.still = MediaQuery.disableAnimationsOf(context);
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: barsOn(dark: _night),
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.35,
            child: LookReveal(
              child: Material(
                type: MaterialType.transparency,
                child: SlotLayer(
                  onHuddle: (from) => openHuddle(_navigator.currentContext!, from: from),
                  child: child!,
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}
