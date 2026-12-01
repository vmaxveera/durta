import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../api.dart';
import '../models.dart';
import '../session.dart';
import '../theme.dart';
import 'login.dart';
import 'splash.dart';
import '../i18n.dart';
import 'invite.dart';

/// Driver sign-up: details, vehicle, document photos, then "send for approval".
/// The same screen shows "under review" while the admin checks, and the reason if it was rejected.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _number = TextEditingController();
  final _model = TextEditingController();
  final _color = TextEditingController();
  int? _vehicleTypeId;
  bool _automatic = false; // v2.1 call drivers: can drive automatic (gearless) cars
  bool _busy = false;
  String? _uploading;

  DriverProfile get _p => Session.profile!;

  /// v2.1: the chosen type is Call Driver (drives customers' cars, has no vehicle)
  bool get _callDriver {
    for (final t in Session.config?.vehicleTypes ?? const <VehicleType>[]) {
      if (t.id == _vehicleTypeId) return t.isCallDriver;
    }
    return _p.isCallDriver;
  }

  @override
  void initState() {
    super.initState();
    _name.text = _p.name ?? '';
    _email.text = _p.email ?? '';
    _number.text = _p.vehicleNumber ?? '';
    _model.text = _p.vehicleModel ?? '';
    _color.text = _p.vehicleColor ?? '';
    _vehicleTypeId = _p.vehicleTypeId;
    _automatic = _p.drivesAutomatic;
  }

  @override
  void dispose() {
    for (final c in [_name, _email, _number, _model, _color]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<bool> _saveDetails() async {
    if (_name.text.trim().length < 2) {
      toast(context, tr('Please enter your name.'));
      return false;
    }
    if (_vehicleTypeId == null) {
      toast(context, tr('Please choose your vehicle type.'));
      return false;
    }
    if (!_callDriver && _number.text.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').length < 6) {
      toast(context, tr('Please enter your vehicle number (for example TN38AB1234).'));
      return false;
    }
    final r = await Api.put('driver/profile', {
      'name': _name.text.trim(),
      'email': _email.text.trim(),
      'vehicle_type_id': _vehicleTypeId,
      'vehicle_number': _number.text.trim(),
      'vehicle_model': _model.text.trim(),
      'vehicle_color': _color.text.trim(),
      if (_callDriver) 'drives_automatic': _automatic,
    });
    Session.profile = DriverProfile.fromJson(r as Map<String, dynamic>);
    return true;
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } on ApiException catch (e) {
      if (mounted) toast(context, tr(e.message));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickDocument(DocType doc) async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(leading: const Icon(Icons.photo_camera_outlined), title: Text(tr('Take a photo')), onTap: () => Navigator.of(c).pop(ImageSource.camera)),
            ListTile(leading: const Icon(Icons.photo_library_outlined), title: Text(tr('Choose from gallery')), onTap: () => Navigator.of(c).pop(ImageSource.gallery)),
          ],
        ),
      ),
    );
    if (source == null) return;
    XFile? file;
    try {
      // shrink the photo so it uploads quickly on mobile data and stays under the 5 MB limit
      file = await ImagePicker().pickImage(source: source, maxWidth: 1800, maxHeight: 1800, imageQuality: 75);
    } catch (_) {
      if (mounted) toast(context, tr('Could not open the camera or gallery. Check the app permissions.'));
      return;
    }
    if (file == null || !mounted) return;
    setState(() => _uploading = doc.key);
    try {
      final r = await Api.upload('driver/documents', {'doc_type': doc.key}, file.path);
      Session.profile = DriverProfile.fromJson(r as Map<String, dynamic>);
      if (mounted) toast(context, tr('${doc.label} uploaded.'));
    } on ApiException catch (e) {
      if (mounted) toast(context, tr(e.message));
    } finally {
      if (mounted) setState(() => _uploading = null);
    }
  }

  Future<void> _submit() => _run(() async {
        if (!await _saveDetails()) return;
        final r = await Api.post('driver/submit');
        Session.profile = DriverProfile.fromJson(r as Map<String, dynamic>);
        if (mounted) toast(context, tr('Sent for approval.'));
      });

  Future<void> _refresh() => _run(() async {
        final next = await screenAfterLogin();
        if (!mounted) return;
        if (next is OnboardingScreen) {
          setState(() {});
          toast(context, tr(_p.status == 'pending' ? 'Still under review.' : 'Updated.'));
        } else {
          replaceAll(context, next);
        }
      });

  Future<void> _logout() async {
    try {
      await Api.post('driver/logout');
    } catch (_) {
      // log out on this phone anyway
    }
    await Session.clear();
    if (mounted) replaceAll(context, const LoginScreen());
  }

  @override
  Widget build(BuildContext context) {
    final pending = _p.status == 'pending';
    return Scaffold(
      appBar: AppBar(
        title: Text(tr(pending ? 'Application sent' : 'Become a driver')),
        actions: [TextButton(onPressed: _logout, child: Text(tr('Log out')))],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: pending ? _pendingView() : _formView(),
      ),
    );
  }

  List<Widget> _pendingView() => [
        // a new driver can enter the code of the driver who invited them
        if (Session.config?.referralEnabled == true) const InvitePanel(endpoint: 'driver/referral', title: 'Invite drivers'),
        Panel(
          child: Column(
            children: [
              const Icon(Icons.hourglass_top, size: 48, color: kYellow),
              const SizedBox(height: 12),
              Text(tr('Your application is under review'), style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800), textAlign: TextAlign.center),
              const SizedBox(height: 8),
              Text(tr('We are checking your details and documents. You will be able to go online as soon as you are approved.'),
                  textAlign: TextAlign.center, style: TextStyle(color: kMute)),
              const SizedBox(height: 16),
              ElevatedButton(onPressed: _busy ? null : _refresh, child: Text(tr(_busy ? 'Checking...' : 'Check status'))),
            ],
          ),
        ),
        const SizedBox(height: 16),
        ..._documentTiles(readOnly: true),
      ];

  List<Widget> _formView() {
    final types = (Session.config?.vehicleTypes ?? const <VehicleType>[]).where((t) => t.driverSelectable).toList();
    return [
      if (_p.status == 'rejected')
        Container(
          margin: const EdgeInsets.only(bottom: 16),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: const Color(0xFFFBE3E0), borderRadius: BorderRadius.circular(12)),
          child: Text(tr('Your application needs changes: ${_p.statusNote ?? 'please re-check your details and documents.'}'),
              style: const TextStyle(color: Color(0xFF8C231B), fontWeight: FontWeight.w600)),
        ),
      if (Session.config?.referralEnabled == true) const InvitePanel(endpoint: 'driver/referral', title: 'Invite drivers'),
      Text(tr('1. Your details'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
      const SizedBox(height: 10),
      TextField(controller: _name, textCapitalization: TextCapitalization.words, decoration: fieldDeco(tr('Full name'))),
      const SizedBox(height: 12),
      TextField(controller: _email, keyboardType: TextInputType.emailAddress, decoration: fieldDeco(tr('Email (optional)'))),
      const SizedBox(height: 20),
      Text(tr('2. Your vehicle'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
      const SizedBox(height: 10),
      Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final t in types)
            ChoiceChip(
              avatar: Icon(vehicleIcon(t.icon), size: 18, color: kInk),
              label: Text(tr(t.name)),
              selected: _vehicleTypeId == t.id,
              selectedColor: const Color(0xFFFFE08A),
              showCheckmark: false,
              onSelected: (_) => setState(() => _vehicleTypeId = t.id),
            ),
        ],
      ),
      const SizedBox(height: 12),
      if (_callDriver) ...[
        // v2.1 Call Driver: no vehicle of their own
        Text(tr("Call Driver: you drive the customer's own car. No vehicle needed."), style: const TextStyle(color: kMute)),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _automatic,
          onChanged: (v) => setState(() => _automatic = v),
          title: Text(tr('I can drive automatic (gearless) cars'), style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(tr('Jobs for automatic cars go only to drivers who can drive them.')),
        ),
      ] else ...[
        TextField(controller: _number, textCapitalization: TextCapitalization.characters, decoration: fieldDeco(tr('Vehicle number'), hint: 'TN38AB1234')),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: TextField(controller: _model, decoration: fieldDeco(tr('Model'), hint: 'Swift Dzire'))),
            const SizedBox(width: 12),
            Expanded(child: TextField(controller: _color, decoration: fieldDeco(tr('Colour'), hint: 'White'))),
          ],
        ),
      ],
      const SizedBox(height: 20),
      Text(tr('3. Documents'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
      const SizedBox(height: 4),
      Text(tr('Take clear photos. All four corners should be visible.'), style: TextStyle(color: kMute)),
      const SizedBox(height: 10),
      ..._documentTiles(readOnly: false),
      const SizedBox(height: 16),
      ElevatedButton(onPressed: _busy ? null : _submit, child: Text(tr(_busy ? 'Please wait...' : 'Send for approval'))),
      const SizedBox(height: 24),
    ];
  }

  List<Widget> _documentTiles({required bool readOnly}) {
    // a call driver has no vehicle papers to upload
    final call = _callDriver;
    final docs = (Session.config?.docTypes ?? const <DocType>[]).where((d) => !call || d.callDriver).toList();
    return [
      for (final d in docs)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Panel(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                Icon(_docIcon(_p.documents[d.key]?.status), color: _docColor(_p.documents[d.key]?.status)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(tr('${d.label}${(call ? d.requiredCallDriver : d.required) ? ' *' : ''}'), style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text(tr(_docText(_p.documents[d.key])), style: TextStyle(fontSize: 13, color: _docColor(_p.documents[d.key]?.status))),
                    ],
                  ),
                ),
                if (!readOnly)
                  _uploading == d.key
                      ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2, color: kYellow))
                      : TextButton(
                          onPressed: _uploading != null ? null : () => _pickDocument(d),
                          child: Text(tr(_p.documents.containsKey(d.key) ? 'Replace' : 'Upload')),
                        ),
              ],
            ),
          ),
        ),
    ];
  }

  String _docText(DocStatus? s) {
    if (s == null) return 'Not uploaded';
    if (s.status == 'approved') return 'Approved';
    if (s.status == 'rejected') return 'Rejected: ${s.note ?? 'please upload again'}';
    return 'Uploaded, waiting for check';
  }

  IconData _docIcon(String? status) =>
      status == 'approved' ? Icons.check_circle : (status == 'rejected' ? Icons.error : (status == null ? Icons.upload_file : Icons.schedule));

  Color _docColor(String? status) => status == 'approved' ? kGreen : (status == 'rejected' ? kRed : kMute);
}
