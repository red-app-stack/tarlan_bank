import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tarlan_bank/app/app.dart';
import 'package:tarlan_bank/app/providers/app_services.dart';
import 'package:tarlan_bank/core/theme/glass_settings.dart' show initGlass;
import 'package:tarlan_bank/core/theme/theme_settings.dart';
import 'package:tarlan_bank/features/notifications/data/background_handler.dart';

/// Boot is intentionally tiny: [AppServices.init] owns every service, this
/// widget only wires Riverpod state (auth/router/theme/locale) into the app.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  await AppServices.init();
  // liquid_glass_easy needs no root wrapper: engine switches, blur policy and
  // shader warm-up live in initGlass (utils/themes/glass_settings.dart).
  await initGlass();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(
    ProviderScope(
      overrides: [
        themeSettingsProvider.overrideWithValue(AppServices.themeSettings),
      ],
      child: const TarlanBankApp(),
    ),
  );
}
