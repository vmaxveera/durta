import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';

/// English and Tamil.
///
/// Every screen is written in English and each visible text passes through [tr]. [tr] looks the finished
/// text up in the dictionary the server sends (Admin > Translations). Dictionary entries may contain
/// {placeholders}: "Pay {amount} now" also translates "Pay ₹120 now". Text with no entry stays in English.
class I18n {
  static String lang = '';
  static Map<String, String> _dict = {};
  static List<_Pattern> _patterns = [];

  /// Has the person (or the server default) chosen a language yet?
  static bool get chosen => lang.isNotEmpty;

  /// Restores the saved language and dictionary. Call before the first screen.
  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    lang = prefs.getString('lang') ?? '';
    final raw = prefs.getString('dict_ta');
    if (raw != null) {
      try {
        _set(Map<String, dynamic>.from((jsonDecode(raw) as Map)['strings'] as Map));
      } catch (_) {
        // a damaged copy is downloaded again in use()
      }
    }
  }

  /// Switches language. Downloads the Tamil dictionary when the server's copy ([version]) is newer.
  static Future<void> use(String code, {String? version}) async {
    final prefs = await SharedPreferences.getInstance();
    if (code == 'ta') {
      String? have;
      final raw = prefs.getString('dict_ta');
      if (raw != null) {
        try {
          have = (jsonDecode(raw) as Map)['version'] as String?;
        } catch (_) {}
      }
      if (have == null || (version != null && version != have)) {
        try {
          final r = await Api.get('i18n?lang=ta') as Map<String, dynamic>;
          await prefs.setString('dict_ta', jsonEncode({'version': r['version'], 'strings': r['strings']}));
          _set(Map<String, dynamic>.from(r['strings'] as Map));
        } catch (_) {
          if (have == null) code = 'en'; // no copy at all: stay in English
        }
      }
    }
    lang = code;
    await prefs.setString('lang', code);
  }

  static void _set(Map<String, dynamic> m) {
    _dict = m.map((k, v) => MapEntry(k, '$v'));
    final keys = _dict.keys.where((k) => k.contains('{')).toList()..sort((a, b) => b.length.compareTo(a.length));
    _patterns = keys.map((k) {
      final names = <String>[];
      final rx = RegExp.escape(k).replaceAllMapped(RegExp(r'\\\{(\w+)\\\}|\{(\w+)\}'), (m) {
        final name = m.group(1) ?? m.group(2)!;
        names.add(name);
        // {n} is always a number, so "{n} day" cannot swallow a whole sentence that ends in "day"
        return name == 'n' ? r'(\d[\d,.]*)' : r'([\s\S]+?)';
      });
      return _Pattern(RegExp('^$rx\$'), names, _dict[k]!);
    }).toList();
  }

  static String _piece(String v) {
    final t = v.trim();
    if (_dict.containsKey(t)) return _dict[t]!;
    for (final sep in [', ', ' + ']) {
      if (t.contains(sep)) return t.split(sep).map(tr).join(sep);
    }
    return v;
  }
}

class _Pattern {
  final RegExp rx;
  final List<String> names;
  final String dst;
  _Pattern(this.rx, this.names, this.dst);
}

/// Translates a finished English text into the chosen language (unchanged in English).
String tr(String text) {
  if (I18n.lang != 'ta' || text.isEmpty) return text;
  final exact = I18n._dict[text] ?? I18n._dict[text.trim()];
  if (exact != null) return exact;
  final t = text.trim();
  for (final p in I18n._patterns) {
    final m = p.rx.firstMatch(t);
    if (m != null) {
      var out = p.dst;
      for (var i = 0; i < p.names.length; i++) {
        out = out.replaceAll('{${p.names[i]}}', I18n._piece(m.group(i + 1)!));
      }
      return out;
    }
  }
  return text;
}

/// Restarts the app from the splash screen (used after changing language).
final ValueNotifier<int> appRestart = ValueNotifier<int>(0);

/// English / தமிழ் buttons. [languages] comes from the server config.
class LanguagePicker extends StatelessWidget {
  final List<Map<String, String>> languages;
  final Map<String, String> versions;
  const LanguagePicker({super.key, required this.languages, this.versions = const {}});

  @override
  Widget build(BuildContext context) {
    if (languages.length < 2) return const SizedBox.shrink();
    return Wrap(
      spacing: 8,
      children: [
        for (final l in languages)
          ChoiceChip(
            label: Text(l['name'] ?? ''),
            selected: I18n.lang == l['code'],
            showCheckmark: false,
            selectedColor: const Color(0xFFFFE08A),
            onSelected: (_) async {
              if (I18n.lang == l['code']) return;
              await I18n.use(l['code']!, version: versions[l['code']]);
              appRestart.value++;
            },
          ),
      ],
    );
  }
}
