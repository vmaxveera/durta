import 'package:flutter/material.dart';

import '../api.dart';
import '../models.dart';
import '../push.dart';
import '../session.dart';
import '../theme.dart';
import 'home.dart';
import 'login.dart';
import 'onboarding.dart';
import '../i18n.dart';

/// Decides where a logged-in driver should land: sign-up / waiting for approval, or the home map.
Future<Widget> screenAfterLogin() async {
  final profile = await Session.refreshProfile();
  if (profile.status != 'approved') {
    return const OnboardingScreen();
  }
  Push.start();
  final state = DriverState.fromJson(await Api.get('driver/state') as Map<String, dynamic>);
  return HomeScreen(initial: state);
}

void replaceAll(BuildContext context, Widget screen) {
  Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute<void>(builder: (_) => screen), (route) => false);
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  String? _error;

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    setState(() => _error = null);
    try {
      await Session.load();
      await I18n.load();
      Session.config = AppConfig.fromJson(await Api.get('config') as Map<String, dynamic>);
      final cfg = Session.config!;
      var want = I18n.chosen ? I18n.lang : cfg.defaultLanguage;
      if (!cfg.languages.any((l) => l['code'] == want)) want = 'en';
      await I18n.use(want, version: cfg.i18nVersions[want]);
      final Widget next = Api.token == null ? const LoginScreen() : await screenAfterLogin();
      if (mounted) replaceAll(context, next);
    } on ApiException catch (e) {
      if (e.status == 401) return; // already sent to the login screen
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not start the app. Please try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kInk,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text.rich(
                TextSpan(text: 'VYBE ', children: [TextSpan(text: 'Cabs', style: TextStyle(color: kYellow))]),
                style: TextStyle(color: Colors.white, fontSize: 40, fontWeight: FontWeight.w800, letterSpacing: 1),
              ),
              Text(tr('DRIVER'), style: TextStyle(color: Colors.white70, letterSpacing: 6, fontWeight: FontWeight.w600)),
              const SizedBox(height: 28),
              if (_error == null)
                const CircularProgressIndicator(color: kYellow)
              else ...[
                Text(tr(_error!), textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70)),
                const SizedBox(height: 16),
                ElevatedButton(onPressed: _boot, child: Text(tr('Try again'))),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
