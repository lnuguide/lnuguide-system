import 'package:flutter/material.dart';

import 'app.dart';
import 'core/live/live_backend.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LiveBackend.init();
  runApp(const LnuGuideApp());
}
