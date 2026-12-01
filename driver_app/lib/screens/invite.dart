import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../i18n.dart';
import '../session.dart';
import '../theme.dart';

/// v2.0: the account's invite code, sharing it, and entering a friend's code (new accounts only).
class InvitePanel extends StatefulWidget {
  /// user/referral (rider app) or driver/referral (driver app)
  final String endpoint;
  final String title;
  const InvitePanel({super.key, required this.endpoint, required this.title});

  @override
  State<InvitePanel> createState() => _InvitePanelState();
}

class _InvitePanelState extends State<InvitePanel> {
  final _code = TextEditingController();
  Map<String, dynamic>? _info;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await Api.get(widget.endpoint);
      if (mounted) setState(() => _info = Map<String, dynamic>.from(r as Map));
    } on ApiException {
      // the card just stays hidden
    }
  }

  Future<void> _apply() async {
    final code = _code.text.trim();
    if (code.isEmpty || _busy) return;
    setState(() => _busy = true);
    try {
      final r = await Api.post(widget.endpoint, {'code': code});
      if (!mounted) return;
      setState(() => _info = Map<String, dynamic>.from(r as Map));
      toast(context, tr(widget.endpoint.startsWith('driver') ? 'Invite code added.' : 'Invite code added. Your reward comes after your first ride.'));
    } on ApiException catch (e) {
      if (mounted) toast(context, tr(e.message));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _copy(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) toast(context, tr('Invite copied. Paste it in WhatsApp or a text message.'));
  }

  @override
  Widget build(BuildContext context) {
    final x = _info;
    if (x == null || x['enabled'] != true) return const SizedBox.shrink();
    final code = '${x['code'] ?? ''}';
    final text = '${x['share_text'] ?? code}';
    final reward = (x['reward'] as num?)?.toDouble() ?? 0;
    final friend = (x['friend_reward'] as num?)?.toDouble() ?? 0;
    final invited = (x['invited'] as num?)?.toInt() ?? 0;
    final joined = (x['joined'] as num?)?.toInt() ?? 0;
    final earned = (x['earned'] as num?)?.toDouble() ?? 0;
    final rides = (x['rides_needed'] as num?)?.toInt() ?? 1;
    final driver = widget.endpoint.startsWith('driver');
    final how = driver
        ? 'Invite a driver: you get ${money(reward)} when they complete $rides rides.'
        : friend > 0
            ? (reward > 0 ? 'Your friend gets ${money(friend)} after their first ride, and you get ${money(reward)}.' : 'Your friend gets ${money(friend)} after their first ride.')
            : (reward > 0 ? 'Share your code with friends, and you get ${money(reward)}.' : 'Share your code with friends.');
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: kLine)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tr(widget.title), style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(tr(how), style: const TextStyle(color: kMute, fontSize: 13)),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: SelectableText(code, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: 3))),
              IconButton(tooltip: tr('Copy your invite'), onPressed: () => _copy(text), icon: const Icon(Icons.copy)),
              IconButton.filled(
                tooltip: 'WhatsApp',
                style: IconButton.styleFrom(backgroundColor: kGreen, foregroundColor: Colors.white),
                onPressed: () => launchUrl(Uri.parse('https://wa.me/?text=${Uri.encodeComponent(text)}'), mode: LaunchMode.externalApplication),
                icon: const Icon(Icons.share),
              ),
            ],
          ),
          if (invited > 0)
            Text(tr('$joined of $invited invited friends have ridden. You earned ${money(earned)}.'), style: const TextStyle(color: kMute, fontSize: 13)),
          if (x['can_apply'] == true) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _code,
                    textCapitalization: TextCapitalization.characters,
                    maxLength: 12,
                    decoration: fieldDeco(tr('Have an invite code?')).copyWith(counterText: ''),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(width: 96, child: OutlinedButton(onPressed: _busy ? null : _apply, child: Text(tr('Apply')))),
              ],
            ),
          ] else if (x['applied_code'] != null)
            Text(tr('You joined with invite code ${x['applied_code']}.'), style: const TextStyle(color: kMute, fontSize: 13)),
        ],
      ),
    );
  }
}
