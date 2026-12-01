import 'package:flutter/material.dart';

import 'api.dart';
import 'screens/login.dart';
import 'screens/splash.dart';
import 'session.dart';
import 'theme.dart';
import 'tracker.dart';
import 'i18n.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  // if the server says the login is no longer valid (blocked, logged out elsewhere), go back to the login screen
  Api.onUnauthorized = () {
    Tracker.stop();
    Session.clear();
    navigatorKey.currentState?.pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  };
  runApp(const VybeDriverApp());
}

class VybeDriverApp extends StatelessWidget {
  const VybeDriverApp({super.key});

  @override
  Widget build(BuildContext context) {
    // a new language restarts the app from the splash screen, so every screen is drawn again in it
    return ValueListenableBuilder<int>(
      valueListenable: appRestart,
      builder: (context, generation, _) => MaterialApp(
        key: ValueKey<int>(generation),
      title: tr('VYBE Cabs Driver'),
      navigatorKey: navigatorKey,
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: const SplashScreen(),
      ),
    );
  }
}
