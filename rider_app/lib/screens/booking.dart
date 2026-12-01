import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../api.dart';
import '../geo.dart';
import '../map_view.dart';
import '../models.dart';
import '../session.dart';
import '../theme.dart';
import 'call_driver.dart';
import 'ride.dart';
import 'splash.dart';
import '../i18n.dart';

/// Shows the route and prices, lets the rider pick vehicle + payment, then books.
class BookingScreen extends StatefulWidget {
  final Place pickup;

  /// Where to; null for a rental (it starts and ends at the pickup point).
  final Place? drop;
  final Service? service;

  /// Receiver details when this is a parcel booking, otherwise null.
  final Map<String, dynamic>? parcel;

  /// v2.0: 'city' (normal ride), 'rental' or 'outstation'.
  final String tripType;

  /// v2.1 Call Driver: the rider's own car (with a Call Driver service), otherwise null.
  final CarInfo? car;
  const BookingScreen({super.key, required this.pickup, this.drop, this.service, this.parcel, this.tripType = 'city', this.car});

  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends State<BookingScreen> {
  final MapController _map = MapController();
  final _promo = TextEditingController();
  bool _mapReady = false;
  bool _loading = true;
  bool _booking = false;
  String? _error;
  Estimate? _estimate;
  int? _vehicleId;
  String _payment = 'cash';
  String _appliedPromo = '';
  DateTime? _when; // null = ride now; otherwise the pickup time for a ride booked in advance
  List<LatLng> _route = [];
  RentalSlot? _slot; // rental package (hours and km)
  bool _roundTrip = false; // outstation
  int _days = 1;

  bool get _isParcel => widget.parcel != null;
  bool get _rental => widget.tripType == 'rental';
  bool get _outstation => widget.tripType == 'outstation';
  bool get _cd => widget.service?.isCallDriver == true;

  Map<String, dynamic> get _trip => {
        'pickup': widget.pickup.toJson(),
        if (widget.drop != null) 'drop': widget.drop!.toJson(),
        if (widget.service != null) 'service_id': widget.service!.id,
        'trip_type': widget.tripType,
        if (_rental && _slot != null) 'package_hours': _slot!.hours,
        if (_rental && _slot != null) 'package_km': _slot!.km,
        if (_outstation) 'round_trip': _roundTrip,
        if (_outstation) 'days': _roundTrip ? _days : 1,
      };

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _promo.dispose();
    super.dispose();
  }

  Future<void> _load({String promo = '', bool quiet = false}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      // an advance booking is priced for its pickup time (peak and night rates)
      final r = await Api.post('rides/estimate', {..._trip, if (promo.isNotEmpty) 'promo_code': promo, if (_when != null) 'scheduled_at': _stamp(_when!)});
      final est = Estimate.fromJson(r as Map<String, dynamic>);
      if (!mounted) return;
      final poly = est.polyline;
      setState(() {
        _estimate = est;
        _route = poly != null ? decodePolyline(poly) : (widget.drop != null ? [widget.pickup.point, widget.drop!.point] : <LatLng>[]);
        if (est.package != null) _slot = est.package;
        _vehicleId ??= est.options.isNotEmpty ? est.options.first.vehicleTypeId : null;
        _appliedPromo = (promo.isNotEmpty && est.promoError == null) ? promo : '';
        _loading = false;
      });
      if (promo.isNotEmpty && !quiet) {
        toast(context, tr(est.promoError ?? 'Promo code applied.'));
      }
      _fit();
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _loading = false;
        });
      }
    }
  }

  void _fit() {
    if (!_mapReady) return;
    final drop = widget.drop;
    if (drop == null) {
      _map.move(widget.pickup.point, 15);
      return;
    }
    fitPoints(_map, _route.length > 1 ? _route : [widget.pickup.point, drop.point]);
  }

  Future<void> _book() async {
    final vehicleId = _vehicleId;
    if (vehicleId == null || _booking) return;
    setState(() => _booking = true);
    try {
      final r = await Api.post('rides', {
        ..._trip,
        'vehicle_type_id': vehicleId,
        if (_rental) 'package_id': _estimate?.options.firstWhere((o) => o.vehicleTypeId == vehicleId).packageId,
        'payment_method': _payment,
        ...?widget.parcel,
        if (_cd) ...?widget.car?.toBooking(),
        if (_appliedPromo.isNotEmpty) 'promo_code': _appliedPromo,
        if (_when != null) 'scheduled_at': _stamp(_when!),
      });
      if (_cd) {
        // the car is kept on the rider's profile, to fill in the next booking
        try {
          Session.profile = UserProfile.fromJson(await Api.get('user/profile') as Map<String, dynamic>);
        } catch (_) {
          // not important
        }
      }
      if (mounted) replaceAll(context, RideScreen(ride: Ride.fromJson(r as Map<String, dynamic>)));
    } on ApiException catch (e) {
      if (mounted) {
        toast(context, tr(e.message));
        setState(() => _booking = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final est = _estimate;
    FareOption? chosen;
    if (est != null) {
      for (final o in est.options) {
        if (o.vehicleTypeId == _vehicleId) chosen = o;
      }
    }
    return Scaffold(
      appBar: AppBar(title: Text(tr(_cd ? widget.service!.name : _rental ? 'Rental' : _outstation ? 'Outstation' : _isParcel ? 'Send a parcel' : 'Choose your ${widget.service?.name ?? 'ride'}'))),
      body: Column(
        children: [
          SizedBox(
            height: MediaQuery.of(context).size.height * 0.28,
            child: AppMap(
              controller: _map,
              center: widget.pickup.point,
              zoom: 13,
              route: _route,
              onReady: () {
                _mapReady = true;
                _fit();
              },
              markers: [pinMarker(widget.pickup.point, color: kGreen), if (widget.drop != null) pinMarker(widget.drop!.point, color: kRed)],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: kYellow))
                : _error != null || est == null
                    ? _errorView()
                    : ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          _addressRow(Icons.trip_origin, kGreen, widget.pickup.address),
                          const SizedBox(height: 6),
                          if (widget.drop != null) ...[
                            _addressRow(Icons.location_on, kRed, widget.drop!.address),
                            const SizedBox(height: 6),
                          ],
                          Text(tr(_distanceText(est)), style: const TextStyle(color: kMute)),
                          if (_cd && widget.car != null) ...[
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                const Icon(Icons.directions_car_outlined, size: 18, color: kInk),
                                const SizedBox(width: 8),
                                Expanded(child: Text(carText(widget.car!), style: const TextStyle(fontWeight: FontWeight.w600))),
                              ],
                            ),
                          ],
                          const SizedBox(height: 12),
                          if (_rental) ..._rentalChoices(est),
                          if (_outstation) ..._outstationChoices(est),
                          if (_cd && !_rental && !_outstation) ...[
                            Text(
                                [
                                  tr('The driver takes your car to the drop point.'),
                                  tr("The fare includes the driver's way back."),
                                  tr('Fuel, tolls and parking are yours.'),
                                ].join(' '),
                                style: const TextStyle(color: kMute, fontSize: 13)),
                            const SizedBox(height: 12),
                          ],
                          for (final o in est.options) _optionTile(o),
                          const SizedBox(height: 12),
                          if (est.areaCharges.isNotEmpty)
                            Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(color: const Color(0xFFFFF4D1), borderRadius: BorderRadius.circular(10), border: Border.all(color: kYellow)),
                              child: Text(tr('Fares include ${est.areaCharges.entries.map((e) => '${e.key} ${money(e.value)}').join(' + ')}.'), style: const TextStyle(fontSize: 13)),
                            ),
                          if (est.previousDues > 0)
                            Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(color: const Color(0xFFFFF4D1), borderRadius: BorderRadius.circular(10), border: Border.all(color: kYellow)),
                              child: Text(tr('${money(est.previousDues)} cancellation fee from an earlier ride will be added to this one.'), style: const TextStyle(fontSize: 13)),
                            ),
                          if (est.scheduleEnabled) ...[
                            Text(tr('When'), style: TextStyle(fontWeight: FontWeight.w700)),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 8,
                              children: [
                                ChoiceChip(
                                  label: Text(tr('Now')),
                                  selected: _when == null,
                                  selectedColor: const Color(0xFFFFE08A),
                                  showCheckmark: false,
                                  onSelected: (_) {
                                    setState(() => _when = null);
                                    _load(promo: _appliedPromo, quiet: true);
                                  },
                                ),
                                ChoiceChip(
                                  avatar: const Icon(Icons.event, size: 18, color: kInk),
                                  label: Text(tr(_when == null ? 'Later' : niceDate(_stamp(_when!)))),
                                  selected: _when != null,
                                  selectedColor: const Color(0xFFFFE08A),
                                  showCheckmark: false,
                                  onSelected: (_) => _pickWhen(est),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                          ],
                          Text(tr('Pay by'), style: TextStyle(fontWeight: FontWeight.w700)),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 8,
                            children: [
                              _payChip('cash', 'Cash', Icons.payments_outlined),
                              if (Session.config?.onlinePayment == true) _payChip('online', 'UPI / Card', Icons.qr_code_2),
                              _payChip('wallet', 'Wallet ${money(Session.profile?.wallet ?? 0)}', Icons.account_balance_wallet_outlined),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _promo,
                                  textCapitalization: TextCapitalization.characters,
                                  decoration: fieldDeco(tr('Promo code')),
                                ),
                              ),
                              const SizedBox(width: 8),
                              SizedBox(
                                width: 96,
                                child: OutlinedButton(
                                  onPressed: () {
                                    FocusScope.of(context).unfocus();
                                    final code = _promo.text.trim();
                                    if (code.isNotEmpty) _load(promo: code);
                                  },
                                  child: Text(tr('Apply')),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
          ),
          if (!_loading && _error == null && chosen != null)
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: ElevatedButton(
                  onPressed: _booking ? null : _book,
                  child: Text(tr(_booking
                      ? 'Booking...'
                      : '${_when != null ? 'Schedule' : (_isParcel ? 'Send' : 'Book')} ${chosen.name}  ·  ${money(chosen.fare + (est?.previousDues ?? 0))}')),
                ),
              ),
            ),
        ],
      ),
    );
  }

  String _stamp(DateTime d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${d.year}-${two(d.month)}-${two(d.day)} ${two(d.hour)}:${two(d.minute)}:00';
  }

  /// Date picker, then time picker, for a ride booked in advance.
  Future<void> _pickWhen(Estimate est) async {
    final now = DateTime.now();
    final earliest = now.add(Duration(minutes: est.scheduleMinMinutes));
    final suggested = now.add(const Duration(hours: 1));
    final date = await showDatePicker(
      context: context,
      initialDate: suggested,
      firstDate: DateTime(earliest.year, earliest.month, earliest.day),
      lastDate: now.add(Duration(days: est.scheduleMaxDays)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(suggested));
    if (time == null || !mounted) return;
    final chosen = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    if (chosen.isBefore(earliest)) {
      toast(context, tr('Choose a pickup time at least ${est.scheduleMinMinutes} minutes from now.'));
      return;
    }
    setState(() => _when = chosen);
    _load(promo: _appliedPromo, quiet: true); // the price can differ at another time of day
  }

  Widget _errorView() => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(tr(_error ?? 'Could not get prices.'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 16)),
              const SizedBox(height: 16),
              OutlinedButton(onPressed: _load, child: Text(tr('Try again'))),
            ],
          ),
        ),
      );

  String _distanceText(Estimate est) {
    if (_rental) return _cd ? 'The driver comes to your car at the pickup point' : 'Starts and ends at the pickup point';
    final km = est.km.toStringAsFixed(1);
    if (_outstation && _cd) {
      return '$km km${_roundTrip ? ' each way' : ''} · charged for ${est.daysBilled == 1 ? '1 day' : '${est.daysBilled} days'}';
    }
    if (_outstation && _roundTrip) return '$km km each way · charged for ${est.kmBilled ?? est.km} km';
    return '$km km  ·  about ${est.minutes.round()} min';
  }

  /// Rental packages: 1 hr · 10 km, 2 hr · 20 km ... (for a call driver, hours only)
  List<Widget> _rentalChoices(Estimate est) => [
        Text(tr(_cd ? 'Hours' : 'Package'), style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final p in est.packages)
              ChoiceChip(
                label: Text(tr(p.label)),
                selected: p.same(_slot),
                selectedColor: const Color(0xFFFFE08A),
                showCheckmark: false,
                onSelected: (_) {
                  setState(() => _slot = p);
                  _load(promo: _appliedPromo, quiet: true);
                },
              ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
            tr(_cd
                ? 'The driver stays with you and your car for these hours. More time is charged at the end. Fuel and parking are yours.'
                : 'Keep the car and driver for the package, with stops anywhere. More time or kilometres are charged at the end.'),
            style: const TextStyle(color: kMute, fontSize: 13)),
        const SizedBox(height: 12),
      ];

  /// Outstation: one way or round trip, and days.
  List<Widget> _outstationChoices(Estimate est) => [
        Text(tr('Trip'), style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ChoiceChip(
              label: Text(tr('One way')),
              selected: !_roundTrip,
              selectedColor: const Color(0xFFFFE08A),
              showCheckmark: false,
              onSelected: (_) {
                setState(() => _roundTrip = false);
                _load(promo: _appliedPromo, quiet: true);
              },
            ),
            ChoiceChip(
              label: Text(tr('Round trip')),
              selected: _roundTrip,
              selectedColor: const Color(0xFFFFE08A),
              showCheckmark: false,
              onSelected: (_) {
                setState(() => _roundTrip = true);
                _load(promo: _appliedPromo, quiet: true);
              },
            ),
            if (_roundTrip)
              DropdownButton<int>(
                value: _days,
                items: [
                  for (var d = 1; d <= est.maxDays; d++) DropdownMenuItem<int>(value: d, child: Text(tr(d == 1 ? '1 day' : '$d days'))),
                ],
                onChanged: (v) {
                  if (v == null) return;
                  setState(() => _days = v);
                  _load(promo: _appliedPromo, quiet: true);
                },
              ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
            _cd
                ? [
                    if (est.nights > 0) tr("Includes ${money(est.driverAllowance)} for the driver's food and stay (${money(est.nightAllowance)} a night)."),
                    if (est.returnFare > 0) tr("Includes ${money(est.returnFare)} for the driver's way back."),
                    tr('Fuel, tolls and parking are yours.'),
                  ].join(' ')
                : tr("Includes the driver's allowance (${money(est.driverAllowance)}). Tolls, parking and state permits are paid on the way."),
            style: const TextStyle(color: kMute, fontSize: 13)),
        const SizedBox(height: 12),
      ];

  Widget _addressRow(IconData icon, Color color, String text) => Row(
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 8),
          Expanded(child: Text(tr(text), maxLines: 1, overflow: TextOverflow.ellipsis)),
        ],
      );

  Widget _optionTile(FareOption o) {
    final selected = o.vehicleTypeId == _vehicleId;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => setState(() => _vehicleId = o.vehicleTypeId),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFFFFF4D1) : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: selected ? kYellow : kLine, width: selected ? 2 : 1),
          ),
          child: Row(
            children: [
              Icon(vehicleIcon(o.icon), size: 32, color: kInk),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tr(o.name), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    Text(
                      tr(o.kind == 'driver'
                          ? 'Drives your car'
                          : o.kind == 'parcel'
                              ? (o.maxWeightKg != null ? 'Up to ${o.maxWeightKg!.toStringAsFixed(0)} kg' : 'Parcel delivery')
                              : '${o.capacity} seat${o.capacity == 1 ? '' : 's'}'),
                      style: const TextStyle(color: kMute, fontSize: 13),
                    ),
                    if (o.extraKmRate != null)
                      Text(
                          tr((o.extraKmRate ?? 0) > 0
                              ? 'Extra ${money(o.extraKmRate!)}/km · ${money(o.extraHourRate ?? 0)}/hour'
                              : 'Extra ${money(o.extraHourRate ?? 0)}/hour'),
                          style: const TextStyle(color: kMute, fontSize: 12)),
                    if (o.surgeLabel != null)
                      Container(
                        margin: const EdgeInsets.only(top: 3),
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                        decoration: BoxDecoration(color: const Color(0xFFFFF1C7), borderRadius: BorderRadius.circular(6)),
                        child: Text('⚡ ${tr(o.surgeLabel!)}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF8A5A00))),
                      ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(tr(money(o.fare)), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                  if (o.discount > 0)
                    Text(tr(money(o.fareBefore)), style: const TextStyle(color: kMute, fontSize: 13, decoration: TextDecoration.lineThrough)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _payChip(String value, String label, IconData icon) => ChoiceChip(
        avatar: Icon(icon, size: 18, color: kInk),
        label: Text(tr(label)),
        selected: _payment == value,
        selectedColor: const Color(0xFFFFE08A),
        showCheckmark: false,
        onSelected: (_) => setState(() => _payment = value),
      );
}
