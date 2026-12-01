import 'package:flutter/material.dart';

import '../api.dart';
import '../models.dart';
import '../session.dart';
import '../theme.dart';
import 'splash.dart';
import '../i18n.dart';

/// Name + email form. Shown once after the first login, and from the Account screen.
class ProfileEditScreen extends StatefulWidget {
  final bool firstTime;
  const ProfileEditScreen({super.key, this.firstTime = false});

  @override
  State<ProfileEditScreen> createState() => _ProfileEditScreenState();
}

class _ProfileEditScreenState extends State<ProfileEditScreen> {
  late final TextEditingController _name = TextEditingController(text: Session.profile?.name ?? '');
  late final TextEditingController _email = TextEditingController(text: Session.profile?.email ?? '');
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().length < 2) {
      toast(context, tr('Please enter your name.'));
      return;
    }
    setState(() => _busy = true);
    try {
      final r = await Api.put('user/profile', {'name': _name.text.trim(), 'email': _email.text.trim()});
      Session.profile = UserProfile.fromJson(r as Map<String, dynamic>);
      if (!mounted) return;
      if (widget.firstTime) {
        final next = await screenAfterLogin();
        if (mounted) replaceAll(context, next);
      } else {
        Navigator.of(context).pop(true);
      }
    } on ApiException catch (e) {
      if (mounted) {
        toast(context, tr(e.message));
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr(widget.firstTime ? 'Welcome!' : 'Edit profile')), automaticallyImplyLeading: !widget.firstTime),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          if (widget.firstTime)
            Padding(
              padding: EdgeInsets.only(bottom: 20),
              child: Text(tr('Tell us your name so your driver knows who to pick up.'), style: TextStyle(color: kMute, fontSize: 16)),
            ),
          TextField(controller: _name, textCapitalization: TextCapitalization.words, decoration: fieldDeco(tr('Your name'))),
          const SizedBox(height: 16),
          TextField(controller: _email, keyboardType: TextInputType.emailAddress, decoration: fieldDeco(tr('Email (optional)'))),
          const SizedBox(height: 24),
          ElevatedButton(onPressed: _busy ? null : _save, child: Text(tr(_busy ? 'Saving...' : 'Save'))),
        ],
      ),
    );
  }
}
