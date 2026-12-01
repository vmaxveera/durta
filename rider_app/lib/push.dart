import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import 'api.dart';
import 'config.dart';

/// Push notifications. Does nothing until enablePush is true in config.dart.
class Push {
  static bool _started = false;

  static Future<void> start() async {
    if (!enablePush || _started) return;
    try {
      await Firebase.initializeApp();
      final fm = FirebaseMessaging.instance;
      await fm.requestPermission();
      await fm.subscribeToTopic('riders');
      final token = await fm.getToken();
      if (token != null) {
        await Api.post('user/fcm-token', {'token': token});
      }
      fm.onTokenRefresh.listen((t) {
        Api.post('user/fcm-token', {'token': t}).catchError((_) => null);
      });
      _started = true;
    } catch (_) {
      // push is optional - the app keeps working by polling
    }
  }
}
