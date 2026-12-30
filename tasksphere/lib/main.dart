import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app.dart';
import 'data/dates.dart';
import 'data/store.dart';
import 'look/feel.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Phone.real = true;
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(['Mona Sans'], await rootBundle.loadString('assets/fonts/OFL.txt'));
  });
  runApp(TaskSphere(store: await Store.open(Clock())));
}
