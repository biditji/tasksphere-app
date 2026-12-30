import 'dart:async';

import 'package:flutter/services.dart';

/// What the phone itself does: small knocks under the finger, and which way it is held.
abstract final class Phone {
  static const _calls = MethodChannel('tasksphere/phone');
  static const _tilt = EventChannel('tasksphere/tilt');

  /// Set when the app starts on a phone. Tests run without one.
  static bool real = false;

  /// The start screen of the next launch has the look the app has now.
  static void looks({required bool night}) {
    if (real) unawaited(_calls.invokeMethod<void>('night', night));
  }

  /// Which way is down on the screen, in m/s²: (0, 9.8) when held upright.
  static Stream<Offset> get down => !real
      ? const Stream.empty()
      : _tilt.receiveBroadcastStream().map((v) {
          final [x as double, y as double] = v as List<Object?>;
          return Offset(x, y);
        });
}

/// Knocks you feel. Each one always means the same thing.
enum Feel {
  /// Passed one step: a tab, a quarter of an hour, a stage.
  tick,

  /// Picked something up.
  grab,

  /// Far enough: letting go now does something.
  ready,

  /// Not far enough any more.
  unready,

  /// It is done.
  done,

  /// Switched on, switched off.
  on,
  off,

  /// That does not work.
  no;

  void call() {
    if (Phone.real) unawaited(Phone._calls.invokeMethod<void>('feel', name));
  }
}
