import 'package:flutter/material.dart';

import '../i18n.dart';
import '../models.dart';
import '../session.dart';
import '../theme.dart';
import 'booking.dart';
import 'place_search.dart';

/// "Sedan · Manual · Swift Dzire · TN38AB1234" for a car (the model and number are not translated).
String carText(CarInfo c) {
  String? typeName = c.typeLabel;
  for (final t in Session.config?.callDriver.carTypes ?? const <MapEntry<String, String>>[]) {
    if (t.key == c.type) typeName = t.value;
  }
  return [
    if (typeName != null) tr(typeName),
    tr(c.transmission == 'automatic' ? 'Automatic' : 'Manual'),
    if ((c.model ?? '').isNotEmpty) c.model!,
    if ((c.number ?? '').isNotEmpty) c.number!,
  ].join(' · ');
}

/// v2.1 Call Driver: a driver for the rider's own car.
/// The rider chooses by the hour, one way or outstation, and says which car (type, manual or automatic),
/// then sees the prices on the booking screen.
class CallDriverScreen extends StatefulWidget {
  final Service service;
  final Place pickup;
  const CallDriverScreen({super.key, required this.service, required this.pickup});

  @override
  State<CallDriverScreen> createState() => _CallDriverScreenState();
}

class CallDriverKind {
  final String type, title, note;
  final IconData icon;
  const CallDriverKind(this.type, this.icon, this.title, this.note);
}

class _CallDriverScreenState extends State<CallDriverScreen> {
  final _model = TextEditingController();
  final _number = TextEditingController();
  late Place _pickup;
  late String _kind;
  String? _type, _gear;

  List<CallDriverKind> get _kinds {
    final cfg = Session.config?.callDriver;
    return [
      if (cfg?.hourly == true) const CallDriverKind('rental', Icons.timer_outlined, 'By the hour', 'The driver stays with you and your car'),
      const CallDriverKind('city', Icons.place_outlined, 'One way', 'The driver takes your car to one place'),
      if (cfg?.outstation == true) const CallDriverKind('outstation', Icons.add_road, 'Outstation', 'A trip to another town, by the day'),
    ];
  }

  @override
  void initState() {
    super.initState();
    _pickup = widget.pickup;
    _kind = _kinds.first.type;
    // the car of the rider's last Call Driver booking
    final car = Session.profile?.car;
    _type = car?.type;
    _gear = car?.transmission;
    _model.text = car?.model ?? '';
    _number.text = car?.number ?? '';
  }

  @override
  void dispose() {
    _model.dispose();
    _number.dispose();
    super.dispose();
  }

  Future<void> _changePickup() async {
    final place = await Navigator.of(context).push(MaterialPageRoute<Place>(
      builder: (_) => PlaceSearchScreen(title: 'Where is your car?', near: _pickup.point),
    ));
    if (place != null && mounted) setState(() => _pickup = place);
  }

  Future<void> _next() async {
    if (_type == null) {
      toast(context, tr('Choose your car type.'));
      return;
    }
    if (_gear == null) {
      toast(context, tr('Is your car manual or automatic?'));
      return;
    }
    final number = _number.text.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').toUpperCase();
    if (number.isNotEmpty && (number.length < 6 || number.length > 12)) {
      toast(context, tr('Enter a valid car number (for example TN38AB1234), or leave it empty.'));
      return;
    }
    final car = CarInfo(type: _type!, transmission: _gear!, model: _model.text.trim(), number: number);
    Place? drop;
    if (_kind != 'rental') {
      drop = await Navigator.of(context).push(MaterialPageRoute<Place>(
        builder: (_) => PlaceSearchScreen(title: _kind == 'outstation' ? 'Going to (another town)' : 'Where should the driver take your car?', near: _pickup.point),
      ));
      if (drop == null || !mounted) return;
    }
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => BookingScreen(pickup: _pickup, drop: drop, service: widget.service, tripType: _kind, car: car),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final carTypes = Session.config?.callDriver.carTypes ?? const <MapEntry<String, String>>[];
    return Scaffold(
      appBar: AppBar(title: Text(tr(widget.service.name))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(tr('A trusted driver comes to your car and drives it for you.'), style: const TextStyle(color: kMute)),
          const SizedBox(height: 12),
          Panel(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: InkWell(
              onTap: _changePickup,
              child: Row(
                children: [
                  const Icon(Icons.trip_origin, color: kGreen, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(tr('Your car is at'), style: const TextStyle(color: kMute, fontSize: 12)),
                        Text(_pickup.address, maxLines: 2, overflow: TextOverflow.ellipsis),
                      ],
                    ),
                  ),
                  const Icon(Icons.edit_outlined, size: 18, color: kMute),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(tr('What do you need?'), style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          for (final k in _kinds) _kindTile(k),
          const SizedBox(height: 8),
          Text(tr('Your car'), style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final t in carTypes) _chip(t.value, _type == t.key, () => setState(() => _type = t.key)),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            children: [
              _chip('Manual', _gear == 'manual', () => setState(() => _gear = 'manual')),
              _chip('Automatic', _gear == 'automatic', () => setState(() => _gear = 'automatic')),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: TextField(controller: _model, maxLength: 60, decoration: fieldDeco('Model (optional)', hint: 'Swift Dzire').copyWith(counterText: ''))),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _number,
                  maxLength: 15,
                  textCapitalization: TextCapitalization.characters,
                  decoration: fieldDeco('Car number (optional)', hint: 'TN38AB1234').copyWith(counterText: ''),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(tr('Jobs for automatic cars go only to drivers who can drive them.'), style: const TextStyle(color: kMute, fontSize: 12)),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: ElevatedButton(onPressed: _next, child: Text(tr('See prices'))),
        ),
      ),
    );
  }

  Widget _chip(String label, bool on, VoidCallback onTap) => ChoiceChip(
        label: Text(tr(label)),
        selected: on,
        selectedColor: const Color(0xFFFFE08A),
        showCheckmark: false,
        onSelected: (_) => onTap(),
      );

  Widget _kindTile(CallDriverKind k) {
    final on = k.type == _kind;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => setState(() => _kind = k.type),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: on ? const Color(0xFFFFF4D1) : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: on ? kYellow : kLine, width: on ? 2 : 1),
          ),
          child: Row(
            children: [
              Icon(k.icon, size: 28, color: kInk),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tr(k.title), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    Text(tr(k.note), style: const TextStyle(color: kMute, fontSize: 13)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
