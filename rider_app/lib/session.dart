import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'i18n.dart';
import 'models.dart';

/// What the app remembers while it is open (and the login token between launches).
class Session {
  static AppConfig? config;
  static UserProfile? profile;

  static String get currency => config?.currency ?? '₹';

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    Api.token = prefs.getString('token');
  }

  static Future<void> saveToken(String token) async {
    Api.token = token;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('token', token);
  }

  static Future<void> clear() async {
    Api.token = null;
    profile = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('token');
  }

  static Future<UserProfile> refreshProfile() async {
    final p = UserProfile.fromJson(await Api.get('user/profile') as Map<String, dynamic>);
    profile = p;
    return p;
  }
}

/// "154" or "154.50" with the currency symbol; negative amounts as "-₹30".
String money(double v) {
  final a = v.abs();
  return '${v < 0 ? '-' : ''}${Session.currency}${a == a.roundToDouble() ? a.toStringAsFixed(0) : a.toStringAsFixed(2)}';
}

/// "2026-11-10 20:15:00" -> "10 Nov 2026, 8:15 PM"
String niceDate(String raw) {
  final d = DateTime.tryParse(raw.replaceFirst(' ', 'T'));
  if (d == null) return raw;
  final months = I18n.lang == 'ta'
      ? const ['ஜன', 'பிப்', 'மார்', 'ஏப்', 'மே', 'ஜூன்', 'ஜூலை', 'ஆக', 'செப்', 'அக்', 'நவ', 'டிச']
      : const ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  return '${d.day} ${months[d.month - 1]} ${d.year}, $h:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'AM' : 'PM'}';
}
