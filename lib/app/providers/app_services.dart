import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tarlan_bank/core/network/dio_manager.dart';
import 'package:tarlan_bank/core/network/server_service.dart';
import 'package:tarlan_bank/core/network/service_url_resolver.dart';
import 'package:tarlan_bank/core/platform/screen_protect_service.dart';
import 'package:tarlan_bank/core/storage/secure_store.dart';
import 'package:tarlan_bank/core/theme/theme_settings.dart';
import 'package:tarlan_bank/core/widgets/overlay_helper.dart';
import 'package:tarlan_bank/features/auth/data/auth_state_service.dart';
import 'package:tarlan_bank/features/auth/data/user_repository.dart';
import 'package:tarlan_bank/features/auth/data/verification_service.dart';
import 'package:tarlan_bank/features/notifications/data/notification_service.dart';
import 'package:tarlan_bank/firebase_options.dart';

/// Bootstrap owner for long-lived services.
class AppServices {
  AppServices._();

  static final FlutterSecureStorage secureStorage = FlutterSecureStorage();
  static late final Server server;
  static late final DioManager dioManager;
  static late final SecureStore secureStore;
  static late final AuthStateService authStateService;
  static late final UserRepository userRepository;
  static late final VerificationService verificationService;
  static late final ThemeSettings themeSettings;
  static late final NotificationService notificationService;

  static Future<void> init() async {
    WidgetsFlutterBinding.ensureInitialized();
    await dotenv.load();
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );

    server = Server(resolver: ServiceUrlResolver());
    dioManager = DioManager(server: server, secureStorage: secureStorage);
    notificationService = NotificationService(
      messaging: FirebaseMessaging.instance,
      dio: dioManager,
    );
    try {
      await notificationService.initialize();
    } catch (error) {
      debugPrint('FCM setup skipped: $error');
    }
    secureStore = SecureStore(secureStorage);
    authStateService = AuthStateService();
    userRepository = UserRepository(secureStore: secureStore);
    verificationService = VerificationService(
      dio: dioManager,
      secureStore: secureStore,
    );
    themeSettings = ThemeSettings(secureStore);
    await themeSettings.load();

    await _setupScreenProtection();
    OverlayHelper();
  }

  static Future<void> _setupScreenProtection() async {
    final settings = await secureStore.loadSettings();
    if (settings?.screenProtection == true) {
      await ScreenProtect.enable();
    } else {
      await ScreenProtect.disable();
    }
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
      ),
    );
  }
}
