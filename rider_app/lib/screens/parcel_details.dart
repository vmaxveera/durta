import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models.dart';
import '../theme.dart';
import 'booking.dart';
import '../i18n.dart';

/// Parcel module: who receives it and what is inside. Then continues to the price screen.
class ParcelDetailsScreen extends StatefulWidget {
  final Place pickup, drop;
  final Service service;
  const ParcelDetailsScreen({super.key, required this.pickup, required this.drop, required this.service});

  @override
  State<ParcelDetailsScreen> createState() => _ParcelDetailsScreenState();
}

class _ParcelDetailsScreenState extends State<ParcelDetailsScreen> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _what = TextEditingController();
  bool _agreed = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _what.dispose();
    super.dispose();
  }

  void _continue() {
    if (_name.text.trim().length < 2) {
      toast(context, tr('Enter the receiver\'s name.'));
      return;
    }
    if (!RegExp(r'^[6-9]\d{9}$').hasMatch(_phone.text.trim())) {
      toast(context, tr('Enter the receiver\'s 10-digit mobile number.'));
      return;
    }
    if (_what.text.trim().length < 3) {
      toast(context, tr('Tell us what you are sending.'));
      return;
    }
    if (!_agreed) {
      toast(context, tr('Please confirm the parcel has no banned items.'));
      return;
    }
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => BookingScreen(
        pickup: widget.pickup,
        drop: widget.drop,
        service: widget.service,
        parcel: {
          'receiver_name': _name.text.trim(),
          'receiver_phone': _phone.text.trim(),
          'parcel_desc': _what.text.trim(),
        },
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr('Parcel details'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _line(Icons.trip_origin, kGreen, 'Pick up from', widget.pickup.address),
                const SizedBox(height: 10),
                _line(Icons.location_on, kRed, 'Deliver to', widget.drop.address),
              ],
            ),
          ),
          const SizedBox(height: 16),
          TextField(controller: _name, textCapitalization: TextCapitalization.words, decoration: fieldDeco(tr('Receiver\'s name'))),
          const SizedBox(height: 12),
          TextField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            maxLength: 10,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: fieldDeco(tr('Receiver\'s mobile number'), prefix: '+91  '),
          ),
          TextField(controller: _what, maxLength: 200, decoration: fieldDeco(tr('What are you sending?'), hint: 'Documents, food box, clothes...')),
          CheckboxListTile(
            value: _agreed,
            onChanged: (v) => setState(() => _agreed = v ?? false),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(
              tr('No cash, jewellery, alcohol, or illegal or dangerous items. The parcel is packed and ready.'),
              style: TextStyle(fontSize: 13),
            ),
          ),
          const SizedBox(height: 8),
          ElevatedButton(onPressed: _continue, child: Text(tr('See prices'))),
        ],
      ),
    );
  }

  Widget _line(IconData icon, Color color, String label, String text) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr(label), style: const TextStyle(color: kMute, fontSize: 12)),
                Text(tr(text), maxLines: 2, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
        ],
      );
}
