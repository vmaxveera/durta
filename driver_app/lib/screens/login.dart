import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../brand.dart';
import '../config.dart';
import '../session.dart';
import '../theme.dart';
import 'splash.dart';
import '../i18n.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _phone = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final phone = _phone.text.trim();
    if (!RegExp(r'^[6-9]\d{9}$').hasMatch(phone)) {
      toast(context, tr('Enter your 10-digit mobile number.'));
      return;
    }
    setState(() => _busy = true);
    try {
      final r = await Api.post('auth/send-otp', {'phone': phone, 'role': 'driver'}) as Map<String, dynamic>;
      if (!mounted) return;
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => OtpScreen(phone: phone, demo: r['demo'] == true)));
    } on ApiException catch (e) {
      if (mounted) toast(context, tr(e.message));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            if (Session.config != null)
              Align(
                alignment: Alignment.centerRight,
                child: LanguagePicker(languages: Session.config!.languages, versions: Session.config!.i18nVersions),
              ),
            const SizedBox(height: 24),
            Center(child: Image.asset(kLogoOnLight, width: 240, semanticLabel: kAppName)),
            const SizedBox(height: 10),
            Center(child: Text(tr('DRIVER'), style: const TextStyle(color: kInk, letterSpacing: 6, fontWeight: FontWeight.w700))),
            const SizedBox(height: 16),
            Text(tr('Enter your 10-digit mobile number.'), textAlign: TextAlign.center, style: TextStyle(color: kMute, fontSize: 16)),
            const SizedBox(height: 32),
            TextField(
              controller: _phone,
              autofocus: true,
              keyboardType: TextInputType.phone,
              maxLength: 10,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: const TextStyle(fontSize: 20, letterSpacing: 1.5),
              decoration: fieldDeco(tr('Mobile number'), prefix: '+91  '),
              onSubmitted: (_) => _send(),
            ),
            const SizedBox(height: 8),
            ElevatedButton(onPressed: _busy ? null : _send, child: Text(tr(_busy ? 'Sending OTP...' : 'Continue'))),
            const SizedBox(height: 20),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(tr('By continuing you agree to our '), style: TextStyle(color: kMute, fontSize: 13)),
                _link('Terms', 'terms'),
                Text(tr(' and '), style: TextStyle(color: kMute, fontSize: 13)),
                _link('Privacy Policy', 'privacy'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _link(String label, String slug) => InkWell(
        onTap: () => launchUrl(Uri.parse(pageUrl(slug)), mode: LaunchMode.externalApplication),
        child: Text(tr(label), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, decoration: TextDecoration.underline)),
      );
}

class OtpScreen extends StatefulWidget {
  final String phone;
  final bool demo;
  const OtpScreen({super.key, required this.phone, required this.demo});

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  final _otp = TextEditingController();
  bool _busy = false;
  int _wait = 30;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startCountdown();
  }

  void _startCountdown() {
    _timer?.cancel();
    setState(() => _wait = 30);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      setState(() => _wait--);
      if (_wait <= 0) t.cancel();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _otp.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    if (_otp.text.length != 6 || _busy) return;
    setState(() => _busy = true);
    try {
      final r = await Api.post('auth/verify-otp', {'phone': widget.phone, 'role': 'driver', 'otp': _otp.text}) as Map<String, dynamic>;
      await Session.saveToken('${r['token']}');
      final next = await screenAfterLogin();
      if (mounted) replaceAll(context, next);
    } on ApiException catch (e) {
      if (mounted) {
        toast(context, tr(e.message));
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _resend() async {
    try {
      await Api.post('auth/send-otp', {'phone': widget.phone, 'role': 'driver'});
      if (!mounted) return;
      toast(context, tr('OTP sent again.'));
      _startCountdown();
    } on ApiException catch (e) {
      if (mounted) toast(context, tr(e.message));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text(tr('Enter the OTP'), style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Text(tr('We sent a 6-digit code to +91 ${widget.phone}'), style: const TextStyle(color: kMute, fontSize: 16)),
          if (widget.demo)
            Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(tr('Test mode: use 123456'), style: TextStyle(color: kRed, fontWeight: FontWeight.w600)),
            ),
          const SizedBox(height: 28),
          TextField(
            controller: _otp,
            autofocus: true,
            keyboardType: TextInputType.number,
            maxLength: 6,
            textAlign: TextAlign.center,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: const TextStyle(fontSize: 28, letterSpacing: 10, fontWeight: FontWeight.w700),
            decoration: fieldDeco(tr('OTP')),
            onChanged: (v) {
              if (v.length == 6) _verify();
            },
          ),
          const SizedBox(height: 8),
          ElevatedButton(onPressed: _busy ? null : _verify, child: Text(tr(_busy ? 'Checking...' : 'Verify'))),
          const SizedBox(height: 12),
          TextButton(
            onPressed: _wait > 0 ? null : _resend,
            child: Text(tr(_wait > 0 ? 'Resend OTP in $_wait s' : 'Resend OTP')),
          ),
        ],
      ),
    );
  }
}
