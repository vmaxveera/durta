import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../brand.dart';
import '../config.dart';
import '../models.dart';
import '../session.dart';
import '../theme.dart';
import 'login.dart';
import 'invite.dart';
import 'profile_edit.dart';
import 'splash.dart';
import '../i18n.dart';

class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  bool _busy = false;

  Future<void> _logout() async {
    setState(() => _busy = true);
    try {
      await Api.post('user/logout');
    } catch (_) {
      // log out on this phone even if the server could not be reached
    }
    await Session.clear();
    if (mounted) replaceAll(context, const LoginScreen());
  }

  Future<void> _delete() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('Delete your account?')),
        content: Text(
            tr('Your name, phone number and email will be removed for good, and any wallet balance will be lost. This cannot be undone.')),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: Text(tr('Keep account'))),
          TextButton(onPressed: () => Navigator.of(c).pop(true), child: Text(tr('Delete'), style: TextStyle(color: kRed))),
        ],
      ),
    );
    if (yes != true) return;
    setState(() => _busy = true);
    try {
      await Api.delete('user/account');
      await Session.clear();
      if (mounted) replaceAll(context, const LoginScreen());
    } on ApiException catch (e) {
      if (mounted) {
        toast(context, tr(e.message));
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _savePin(Map<String, dynamic> body) async {
    setState(() => _busy = true);
    try {
      Session.profile = UserProfile.fromJson(await Api.post('user/ride-pin', body) as Map<String, dynamic>);
      if (mounted) toast(context, tr('Ride PIN updated.'));
    } on ApiException catch (e) {
      if (mounted) toast(context, tr(e.message));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _changePin() async {
    final input = TextEditingController();
    final pin = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('New ride PIN')),
        content: TextField(controller: input, autofocus: true, keyboardType: TextInputType.number, maxLength: 4, decoration: fieldDeco(tr('4 digits'))),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(), child: Text(tr('Cancel'))),
          TextButton(onPressed: () => Navigator.of(c).pop(input.text.trim()), child: Text(tr('Save'))),
        ],
      ),
    );
    if (pin != null && pin.isNotEmpty) await _savePin({'pin': pin});
  }

  Widget _pinPanel() {
    final p = Session.profile;
    if (p == null) return const SizedBox.shrink();
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tr('Ride PIN'), style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          if (p.usePin && p.ridePin != null) ...[
            Text(tr('Tell this to your driver to start every ride. Keep it to yourself.'), style: TextStyle(color: kMute, fontSize: 13)),
            const SizedBox(height: 6),
            Text(tr(p.ridePin!), style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800, letterSpacing: 10)),
            Row(
              children: [
                TextButton(onPressed: _changePin, child: Text(tr('Change'))),
                TextButton(onPressed: () => _savePin({'regenerate': true}), child: Text(tr('New random PIN'))),
              ],
            ),
          ] else
            Text(tr('You get a new 4-digit OTP for every ride.'), style: TextStyle(color: kMute, fontSize: 13)),
          if (p.pinChoice)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: p.usePin,
              onChanged: (v) => _savePin({'use_pin': v}),
              title: Text(tr('Use the same PIN for every ride')),
            ),
        ],
      ),
    );
  }

  void _page(String slug) => launchUrl(Uri.parse(pageUrl(slug)), mode: LaunchMode.externalApplication);

  @override
  Widget build(BuildContext context) {
    final p = Session.profile;
    final email = Session.config?.supportEmail ?? '';
    return Scaffold(
      appBar: AppBar(title: Text(tr('Account'))),
      body: AbsorbPointer(
        absorbing: _busy,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if ((Session.config?.languages.length ?? 0) > 1) ...[
              Panel(
                child: Row(
                  children: [
                    Expanded(child: Text(tr('Language'), style: const TextStyle(fontWeight: FontWeight.w700))),
                    LanguagePicker(languages: Session.config!.languages, versions: Session.config!.i18nVersions),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            Panel(
              child: Row(
                children: [
                  const CircleAvatar(radius: 26, backgroundColor: kPaper, child: Icon(Icons.person, color: kInk, size: 30)),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(tr(p?.name ?? 'Rider'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                        Text(tr(p?.phone ?? ''), style: const TextStyle(color: kMute)),
                        if (p?.email != null) Text(tr(p!.email!), style: const TextStyle(color: kMute)),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () async {
                      await Navigator.of(context).push(MaterialPageRoute<bool>(builder: (_) => const ProfileEditScreen()));
                      if (mounted) setState(() {});
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (Session.config?.referralEnabled == true) const InvitePanel(endpoint: 'user/referral', title: 'Invite friends'),
            _pinPanel(),
            const SizedBox(height: 16),
            const TrustedContactsPanel(),
            const SizedBox(height: 16),
            Panel(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  ListTile(title: Text(tr('Terms & Conditions')), trailing: const Icon(Icons.open_in_new, size: 18), onTap: () => _page('terms')),
                  ListTile(title: Text(tr('Privacy Policy')), trailing: const Icon(Icons.open_in_new, size: 18), onTap: () => _page('privacy')),
                  ListTile(title: Text(tr('FAQ')), trailing: const Icon(Icons.open_in_new, size: 18), onTap: () => _page('faq')),
                  ListTile(title: Text(tr('About')), trailing: const Icon(Icons.open_in_new, size: 18), onTap: () => _page('about')),
                  if (email.isNotEmpty)
                    ListTile(
                      title: Text(tr('Email support')),
                      subtitle: Text(tr(email)),
                      onTap: () => launchUrl(Uri.parse('mailto:$email')),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton(onPressed: _logout, child: Text(tr('Log out'))),
            const SizedBox(height: 8),
            TextButton(onPressed: _delete, child: Text(tr('Delete my account'), style: TextStyle(color: kRed))),
            const SizedBox(height: 16),
            Center(child: Text(tr('$kAppName v2.1.1 · $kCompany'), style: TextStyle(color: kMute, fontSize: 12))),
          ],
        ),
      ),
    );
  }
}

/// Up to 3 people who get a text with the live trip if the rider presses SOS.
class TrustedContactsPanel extends StatefulWidget {
  const TrustedContactsPanel({super.key});

  @override
  State<TrustedContactsPanel> createState() => _TrustedContactsPanelState();
}

class _TrustedContactsPanelState extends State<TrustedContactsPanel> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  List<Map<String, dynamic>> _list = [];
  int _max = 3;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _run(() => Api.get('user/contacts'));
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _run(Future<dynamic> Function() call) async {
    setState(() => _busy = true);
    try {
      final r = await call() as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _list = ((r['contacts'] as List?) ?? []).cast<Map<String, dynamic>>();
        _max = (r['max'] as num?)?.toInt() ?? 3;
      });
    } on ApiException catch (e) {
      if (mounted) toast(context, tr(e.message));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _add() async {
    await _run(() => Api.post('user/contacts', {'name': _name.text.trim(), 'phone': _phone.text.trim()}));
    _name.clear();
    _phone.clear();
  }

  @override
  Widget build(BuildContext context) {
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tr('Trusted contacts'), style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(tr('If you press SOS during a ride, they get a text with your live trip. Up to $_max.'), style: const TextStyle(color: kMute, fontSize: 13)),
          for (final c in _list)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(tr('${c['name']}')),
              subtitle: Text(tr('${c['phone']}')),
              trailing: TextButton(
                onPressed: _busy ? null : () => _run(() => Api.delete('user/contacts/${c['id']}')),
                child: Text(tr('Remove'), style: TextStyle(color: kRed)),
              ),
            ),
          if (_list.length < _max) ...[
            const SizedBox(height: 8),
            TextField(controller: _name, textCapitalization: TextCapitalization.words, decoration: fieldDeco(tr('Name'))),
            const SizedBox(height: 8),
            TextField(controller: _phone, keyboardType: TextInputType.phone, maxLength: 10, decoration: fieldDeco(tr('Mobile number'), prefix: '+91  ')),
            OutlinedButton(onPressed: _busy ? null : _add, child: Text(tr('Add contact'))),
          ],
        ],
      ),
    );
  }
}

