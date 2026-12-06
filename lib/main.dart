import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'app.dart';
import 'core/utils/issue_reporter.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  AppErrorLog.installGlobalHandlers();
  if (!kIsWeb) {
    await SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
  }
  await initializeDateFormatting('id_ID', null);

  runApp(
    const ProviderScope(
      child: SeporsiApp(),
    ),
  );
}
