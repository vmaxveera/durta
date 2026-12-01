import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../brand.dart';
import '../config.dart';
import '../models.dart';
import '../session.dart';
import '../theme.dart';
import '../tracker.dart';
import 'login.dart';
import 'splash.dart';
import '../i18n.dart';
import 'invite.dart';

class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  bool _busy = false;

  DriverProfile get _p => Session.profile!;

  Future<void> _update(Map<String, dynamic> change) async {
    setState(() => _busy = true);
    try {
      final r = await Api.put('driver/profile', {'name': _p.name ?? '', 'email': _p.email ?? '', ...change});
      Session.profile = DriverProfile.fromJson(r as Map<String, dynamic>);
    } on ApiException catch (e) {
      if (mounted) toast(context, tr(e.message));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _editName() async {
    final name = TextEditingController(text: _p.name ?? '');
    final email = TextEditingController(text: _p.email ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('Edit profile')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: name, textCapitalization: TextCapitalization.words, decoration: fieldDeco(tr('Full name'))),
            const SizedBox(height: 12),
            TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: fieldDeco(tr('Email (optional)'))),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: Text(tr('Cancel'))),
          TextButton(onPressed: () => Navigator.of(c).pop(true), child: Text(tr('Save'))),
        ],
      ),
    );
    if (ok == true) await _update({'name': name.text.trim(), 'email': email.text.trim()});
  }

  Future<void> _logout() async {
    setState(() => _busy = true);
    try {
      await Api.post('driver/logout');
    } catch (_) {
      // log out on this phone even if the server could not be reached
    }
    Tracker.stop();
    await Session.clear();
    if (mounted) replaceAll(context, const LoginScreen());
  }

  Future<void> _delete() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('Delete your account?')),
        content: Text(tr('Your name, phone number, vehicle details and documents will be removed for good. Settle your wallet with the office first. This cannot be undone.')),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: Text(tr('Keep account'))),
          TextButton(onPressed: () => Navigator.of(c).pop(true), child: Text(tr('Delete'), style: TextStyle(color: kRed))),
        ],
      ),
    );
    if (yes != true) return;
    setState(() => _busy = true);
    try {
      await Api.delete('driver/account');
      Tracker.stop();
      await Session.clear();
      if (mounted) replaceAll(context, const LoginScreen());
    } on ApiException catch (e) {
      if (mounted) {
        toast(context, tr(e.message));
        setState(() => _busy = false);
      }
    }
  }

  void _page(String slug) => launchUrl(Uri.parse(pageUrl(slug)), mode: LaunchMode.externalApplication);

  @override
  Widget build(BuildContext context) {
    String vehicle = '';
    for (final t in Session.config?.vehicleTypes ?? const <VehicleType>[]) {
      if (t.id == _p.vehicleTypeId) vehicle = t.name;
    }
    final car = [vehicle, _p.vehicleColor, _p.vehicleModel].where((s) => s != null && s.isNotEmpty).join(' · ');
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
            if (Session.config?.referralEnabled == true) const InvitePanel(endpoint: 'driver/referral', title: 'Invite drivers'),
            Panel(
              child: Row(
                children: [
                  const CircleAvatar(radius: 26, backgroundColor: kPaper, child: Icon(Icons.person, color: kInk, size: 30)),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(tr('${_p.name ?? 'Driver'}  ★ ${_p.rating.toStringAsFixed(1)}'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                        Text(tr(_p.phone), style: const TextStyle(color: kMute)),
                        if (_p.email != null) Text(tr(_p.email!), style: const TextStyle(color: kMute)),
                      ],
                    ),
                  ),
                  IconButton(icon: const Icon(Icons.edit_outlined), onPressed: _editName),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (_p.isCallDriver)
              // v2.1 Call Driver: no vehicle; jobs for automatic cars only if they can drive one
              Panel(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                      child: Text(tr("Call Driver: you drive the customer's own car."), style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                    SwitchListTile(
                      value: _p.drivesAutomatic,
                      onChanged: (v) => _update({'drives_automatic': v}),
                      title: Text(tr('I can drive automatic (gearless) cars'), style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(tr('Jobs for automatic cars go only to drivers who can drive them.')),
                    ),
                  ],
                ),
              )
            else ...[
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tr('Vehicle'), style: TextStyle(color: kMute, fontSize: 12)),
                    Text(tr(_p.vehicleNumber ?? '-'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: 1)),
                    if (car.isNotEmpty) Text(tr(car)),
                    const SizedBox(height: 4),
                    Text(tr('To change your vehicle, contact support.'), style: TextStyle(color: kMute, fontSize: 13)),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Panel(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: SwitchListTile(
                  value: _p.acceptsParcel,
                  onChanged: (v) => _update({'accepts_parcel': v}),
                  title: Text(tr('Parcel deliveries'), style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(tr('Get parcel jobs as well as rides, when parcels are offered for your vehicle.')),
                ),
              ),
            ],
            const SizedBox(height: 16),
            Panel(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  ListTile(title: Text(tr('Terms & Conditions')), trailing: const Icon(Icons.open_in_new, size: 18), onTap: () => _page('terms')),
                  ListTile(title: Text(tr('Privacy Policy')), trailing: const Icon(Icons.open_in_new, size: 18), onTap: () => _page('privacy')),
                  ListTile(title: Text(tr('FAQ')), trailing: const Icon(Icons.open_in_new, size: 18), onTap: () => _page('faq')),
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
