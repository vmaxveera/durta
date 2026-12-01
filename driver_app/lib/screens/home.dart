import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../map_view.dart';
import '../models.dart';
import '../session.dart';
import '../theme.dart';
import '../tracker.dart';
import 'account.dart';
import 'chat.dart';
import 'earnings.dart';
import 'history.dart';
import 'passes.dart';
import '../i18n.dart';

/// The driver's main screen: go online, answer requests, run the trip.
///
/// Once a second it updates the request countdown; every 5 seconds (while online or on a trip) it sends
/// the GPS position to the server and gets back the current request / trip in the same reply.
class HomeScreen extends StatefulWidget {
  final DriverState initial;
  const HomeScreen({super.key, required this.initial});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final MapController _map = MapController();
  final GlobalKey<ScaffoldState> _scaffold = GlobalKey<ScaffoldState>();
  final _otp = TextEditingController();
  late DriverState _state = widget.initial;
  Timer? _timer;
  bool _mapReady = false;
  bool _busy = false;
  bool _beating = false;
  int _tick = 0;
  int _offerId = 0; // the request currently being shown
  int _offerLeft = 0; // seconds left to answer it
  String _rideStatus = '';
  Ride? _finished; // the trip just completed: collect payment, rate, done
  int _stars = 5;
  int _seenEarlyId = 0; // last rider-ended trip already shown

  bool get _active => _state.isOnline || _state.ride != null;

  @override
  void initState() {
    super.initState();
    _apply(_state, first: true);
    if (_active) {
      Tracker.start();
    }
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _onTick());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _otp.dispose();
    super.dispose();
  }

  void _onTick() {
    _tick++;
    if (_state.offer != null && _offerLeft > 0) {
      setState(() => _offerLeft--);
      // keep nudging the driver until they answer
      SystemSound.play(SystemSoundType.alert);
      HapticFeedback.heavyImpact();
    }
    // every 5 s while working, every 20 s while offline (to notice admin changes)
    if (_tick % (_active ? 5 : 20) == 0) {
      _beat();
    }
  }

  Future<void> _beat() async {
    if (_beating) return;
    _beating = true;
    try {
      final here = Tracker.last;
      final dynamic r = (_active && here != null)
          ? await Api.post('driver/location', {'lat': here.latitude, 'lng': here.longitude, 'heading': Tracker.heading})
          : await Api.get('driver/state');
      if (mounted) _apply(DriverState.fromJson(r as Map<String, dynamic>));
    } catch (_) {
      // a missed heartbeat is fine; the next one will catch up
    } finally {
      _beating = false;
    }
  }

  void _apply(DriverState s, {bool first = false}) {
    // the rider ended the trip before the destination: show what to collect, once
    final early = s.endedEarly;
    if (early != null && early.id != _seenEarlyId) {
      _seenEarlyId = early.id;
      if (!first && _finished == null) {
        _finished = early;
        _stars = 5;
        SystemSound.play(SystemSoundType.alert);
      }
    }
    final offer = s.offer;
    if (offer != null && offer.id != _offerId) {
      _offerId = offer.id;
      _offerLeft = offer.expiresIn;
    } else if (offer == null) {
      _offerId = 0;
    }
    final status = s.ride?.status ?? '';
    final changed = status != _rideStatus;
    _rideStatus = status;
    if (!first) {
      setState(() => _state = s);
    }
    if (changed) {
      _otp.clear();
      _focus();
    } else if (s.ride == null && _mapReady && Tracker.last != null && _tick % 15 == 0) {
      _map.move(Tracker.last!, _map.camera.zoom);
    }
  }

  /// Shows the driver and where they need to go next.
  void _focus() {
    if (!_mapReady) return;
    final here = Tracker.last;
    final ride = _state.ride;
    if (ride == null) {
      if (here != null) _map.move(here, 15);
      return;
    }
    final target = ride.status == 'started' ? ride.drop.point : ride.pickup.point;
    fitPoints(_map, [target, if (here != null) here], padding: const EdgeInsets.all(70));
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

  Future<void> _setOnline(bool online) => _run(() async {
        if (online && !await Tracker.start()) {
          if (mounted) toast(context, tr('Turn on location and allow location access to go online.'));
          return;
        }
        final here = Tracker.last;
        final r = await Api.post('driver/online', {
          'online': online,
          if (online && here != null) 'lat': here.latitude,
          if (online && here != null) 'lng': here.longitude,
        });
        if (!mounted) return;
        _apply(DriverState.fromJson(r as Map<String, dynamic>));
        if (!_active) Tracker.stop();
        _focus();
      });

  Future<void> _answer(bool accept) => _run(() async {
        final id = _offerId;
        if (id == 0) return;
        try {
          await Api.post('driver/offers/$id/${accept ? 'accept' : 'reject'}');
        } finally {
          await _beat(); // show the trip, or clear a request that is no longer available
        }
      });

  Future<void> _step(String action, {Map<String, dynamic>? body}) => _run(() async {
        final ride = _state.ride;
        if (ride == null) return;
        final r = await Api.post('driver/rides/${ride.id}/$action', body);
        if (!mounted) return;
        if (action == 'complete' || action == 'end-early') {
          setState(() {
            _finished = Ride.fromJson(r as Map<String, dynamic>);
            _stars = 5;
          });
        }
        await _beat();
      });

  Future<void> _cancelRide() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('Cancel this trip?')),
        content: Text(tr('It will be given to another driver. Cancelling often can affect your account.')),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: Text(tr('Keep trip'))),
          TextButton(onPressed: () => Navigator.of(c).pop(true), child: Text(tr('Cancel trip'), style: TextStyle(color: kRed))),
        ],
      ),
    );
    if (yes == true) await _step('cancel', body: {'reason': 'Cancelled by driver'});
  }

  /// The rider never came to the pickup point. The server only accepts this after the waiting time.
  Future<void> _noShow() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('Rider did not come?')),
        content: Text(tr('Call the rider first. If they still do not come, the trip ends and you are paid the cancellation fee.')),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: Text(tr('Keep waiting'))),
          TextButton(onPressed: () => Navigator.of(c).pop(true), child: Text(tr('Report no-show'), style: TextStyle(color: kRed))),
        ],
      ),
    );
    if (yes == true) await _step('cancel', body: {'no_show': true});
  }

  Future<void> _cashCollected() => _run(() async {
        final f = _finished;
        if (f == null) return;
        final r = await Api.post('driver/rides/${f.id}/cash-collected');
        if (mounted) setState(() => _finished = Ride.fromJson(r as Map<String, dynamic>));
      });

  Future<void> _refreshFinished() => _run(() async {
        final f = _finished;
        if (f == null) return;
        // the finished trip is no longer in driver/state, so look it up in the latest history page
        final r = await Api.get('driver/rides?page=1') as Map<String, dynamic>;
        for (final e in (r['rides'] as List? ?? [])) {
          final ride = Ride.fromJson(e as Map<String, dynamic>);
          if (ride.id == f.id && mounted) setState(() => _finished = ride);
        }
      });

  Future<void> _finish({required bool rate}) => _run(() async {
        final f = _finished;
        if (f == null) return;
        if (rate) {
          await Api.post('driver/rides/${f.id}/rate', {'stars': _stars});
        }
        if (mounted) setState(() => _finished = null);
        _focus();
      });

  void _navigate(LatLng to) {
    // hands over to Google Maps (or the phone's default maps app) for turn-by-turn directions
    launchUrl(
      Uri.parse('https://www.google.com/maps/dir/?api=1&destination=${to.latitude},${to.longitude}&travelmode=driving'),
      mode: LaunchMode.externalApplication,
    );
  }

  Future<void> _sos() async {
    final here = Tracker.last;
    Api.post('driver/sos', {if (here != null) 'lat': here.latitude, if (here != null) 'lng': here.longitude}).catchError((_) => null);
    launchUrl(Uri.parse('tel:${Session.config?.sosPhone ?? '112'}'));
  }

  void _open(Widget screen) {
    Navigator.of(context).pop(); // close the drawer
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen)).then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final here = Tracker.last;
    final ride = _state.ride;
    final supportPhone = Session.config?.supportPhone ?? '';
    return Scaffold(
      key: _scaffold,
      drawer: Drawer(
        child: SafeArea(
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              Container(
                color: kInk,
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tr(Session.profile?.name ?? 'Driver'), style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text(tr('${Session.profile?.vehicleNumber ?? ''}  ★ ${(Session.profile?.rating ?? 5).toStringAsFixed(1)}'), style: const TextStyle(color: Colors.white70)),
                  ],
                ),
              ),
              ListTile(leading: const Icon(Icons.payments_outlined), title: Text(tr('Earnings & wallet')), onTap: () => _open(const EarningsScreen())),
              ListTile(leading: const Icon(Icons.confirmation_number_outlined), title: Text(tr('Passes')), onTap: () => _open(const PassesScreen())),
              ListTile(leading: const Icon(Icons.history), title: Text(tr('My trips')), onTap: () => _open(const HistoryScreen())),
              ListTile(leading: const Icon(Icons.person_outline), title: Text(tr('Account')), onTap: () => _open(const AccountScreen())),
              if (supportPhone.isNotEmpty)
                ListTile(leading: const Icon(Icons.support_agent), title: Text(tr('Call support')), onTap: () => launchUrl(Uri.parse('tel:$supportPhone'))),
            ],
          ),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                AppMap(
                  controller: _map,
                  center: here ?? Session.config?.defaultCenter ?? const LatLng(11.0168, 76.9558),
                  onReady: () {
                    _mapReady = true;
                    _focus();
                  },
                  markers: [
                    if (ride != null && ride.status != 'started') pinMarker(ride.pickup.point, color: kGreen),
                    if (ride != null) pinMarker(ride.drop.point, color: kRed),
                    if (here != null) carMarker(here),
                  ],
                ),
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        _roundButton(Icons.menu, () => _scaffold.currentState?.openDrawer()),
                        const Spacer(),
                        _onlinePill(),
                        const Spacer(),
                        if (ride != null)
                          Material(
                            color: kRed,
                            shape: const CircleBorder(),
                            child: InkWell(
                              customBorder: const CircleBorder(),
                              onTap: _sos,
                              child: const Padding(padding: EdgeInsets.all(12), child: Icon(Icons.sos, color: Colors.white)),
                            ),
                          )
                        else
                          _roundButton(Icons.my_location, _focus),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: double.infinity,
            decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: kLine))),
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(padding: const EdgeInsets.all(18), child: _panel()),
            ),
          ),
        ],
      ),
    );
  }

  Widget _onlinePill() {
    final online = _state.isOnline;
    return Material(
      color: online ? kGreen : kInk,
      borderRadius: BorderRadius.circular(30),
      child: InkWell(
        borderRadius: BorderRadius.circular(30),
        onTap: _busy || _state.ride != null ? null : () => _setOnline(!online),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(online ? Icons.toggle_on : Icons.toggle_off, color: Colors.white, size: 28),
              const SizedBox(width: 8),
              Text(tr(online ? 'ONLINE' : 'OFFLINE'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, letterSpacing: 1)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _panel() {
    final finished = _finished;
    if (finished != null) return _finishedPanel(finished);
    final ride = _state.ride;
    if (ride != null) return _ridePanel(ride);
    final offer = _state.offer;
    if (offer != null) return _offerPanel(offer);
    return _col([
      Text(tr(_state.isOnline ? 'You are online' : 'You are offline'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
      const SizedBox(height: 6),
      Text(
        tr(_state.isOnline ? 'Waiting for requests near you. Keep the app open.' : 'Go online to start getting rides.'),
        style: const TextStyle(color: kMute),
      ),
      const SizedBox(height: 10),
      Text(tr('Wallet: ${money(_state.wallet)}${_state.wallet < 0 ? '  (commission due)' : ''}'),
          style: TextStyle(fontWeight: FontWeight.w600, color: _state.wallet < 0 ? kRed : kInk)),
      if (_state.pass?.offered == true) ...[
        const SizedBox(height: 6),
        Text(
          tr(_state.pass?.active != null
              ? 'Pass active: no commission until ${niceDate(_state.pass?.coveredUntil ?? '')}'
              : (_state.pass?.required == true ? 'You need a pass to go online.' : 'No pass: commission is taken on each trip.')),
          style: TextStyle(fontWeight: FontWeight.w600, color: _state.pass?.active != null ? kGreen : kRed),
        ),
        if (_state.pass?.active == null)
          TextButton(onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const PassesScreen())).then((_) => _beat()), child: Text(tr('Buy a pass'))),
      ],
      if (!_state.isOnline) ...[
        const SizedBox(height: 14),
        ElevatedButton(onPressed: _busy ? null : () => _setOnline(true), child: Text(tr(_busy ? 'Please wait...' : 'Go online'))),
      ],
    ]);
  }

  Widget _offerPanel(Offer o) => _col([
        Row(
          children: [
            Expanded(
              child: Text(
                  tr(o.isCallDriver
                      ? 'New call driver job'
                      : o.trip.isRental
                          ? 'New rental'
                          : o.trip.isOutstation
                              ? 'New outstation trip'
                              : (o.isParcel ? 'New parcel delivery' : 'New ${o.service} ride')),
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(color: kInk, borderRadius: BorderRadius.circular(20)),
              child: Text(tr('${_offerLeft}s'), style: const TextStyle(color: kYellow, fontWeight: FontWeight.w800, fontSize: 16)),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _place(Icons.trip_origin, kGreen, o.pickup.address, o.pickupDistanceKm != null ? '${o.pickupDistanceKm!.toStringAsFixed(1)} km away' : null),
        const SizedBox(height: 8),
        _place(Icons.location_on, kRed, o.drop.address, o.km > 0 ? '${o.km.toStringAsFixed(1)} km trip' : null),
        if (o.parcelDescription != null) ...[
          const SizedBox(height: 8),
          Text(tr('Parcel: ${o.parcelDescription}'), style: const TextStyle(color: kMute)),
        ],
        if (o.car != null) ...[
          const SizedBox(height: 8),
          _carLine(o.car!),
        ],
        if (!o.trip.isCity || o.isCallDriver) ...[
          const SizedBox(height: 8),
          _tripNote(o.trip, callDriver: o.isCallDriver),
        ],
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(tr('You earn ${money(o.earning)}'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            Text(tr('Fare ${money(o.fare)} · ${_payLabel(o.paymentMethod)}'), style: const TextStyle(color: kMute)),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(child: OutlinedButton(onPressed: _busy ? null : () => _answer(false), child: Text(tr('Reject')))),
            const SizedBox(width: 12),
            Expanded(flex: 2, child: ElevatedButton(onPressed: _busy ? null : () => _answer(true), child: Text(tr('Accept')))),
          ],
        ),
      ]);

  Widget _ridePanel(Ride r) {
    final who = r.riderName ?? 'Rider';
    switch (r.status) {
      case 'accepted':
        return _col([
          Text(tr(r.isParcel ? 'Go to the parcel pickup' : 'Go to the pickup point'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          _place(Icons.trip_origin, kGreen, r.pickup.address, null),
          const SizedBox(height: 10),
          _person(r.isParcel ? 'Sender: $who' : who, r.riderPhone, '★ ${r.riderRating.toStringAsFixed(1)}', r),
          if (r.car != null) ...[
            const SizedBox(height: 8),
            _carLine(r.car!),
          ],
          if (!r.trip.isCity || r.isCallDriver) ...[
            const SizedBox(height: 8),
            _tripNote(r.trip, callDriver: r.isCallDriver),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: OutlinedButton.icon(onPressed: () => _navigate(r.pickup.point), icon: const Icon(Icons.navigation_outlined), label: Text(tr('Navigate')))),
              const SizedBox(width: 12),
              Expanded(child: ElevatedButton(onPressed: _busy ? null : () => _step('arrived'), child: Text(tr('I have arrived')))),
            ],
          ),
          TextButton(onPressed: _busy ? null : _cancelRide, child: Text(tr('Cancel trip'), style: TextStyle(color: kRed))),
        ]);
      case 'arrived':
        return _col([
          Text(tr(r.isParcel ? 'Collect the parcel' : (r.isCallDriver ? 'Meet the customer at the car' : 'Rider is coming')),
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(tr(r.isParcel ? 'Ask the sender for the 4-digit pickup OTP.' : 'Ask the rider for the 4-digit OTP shown in their app.'), style: const TextStyle(color: kMute)),
          if (r.parcelDescription != null) Text(tr('Parcel: ${r.parcelDescription}'), style: const TextStyle(color: kMute)),
          if (r.waitPerMinute > 0)
            Text(tr('Waiting: first ${r.waitFreeMinutes} min free, then ${money(r.waitPerMinute)} a minute is added to the fare.'),
                style: const TextStyle(color: kMute, fontSize: 13)),
          const SizedBox(height: 10),
          _person(r.isParcel ? 'Sender: $who' : who, r.riderPhone, null, r),
          if (r.car != null) ...[
            const SizedBox(height: 8),
            _carLine(r.car!),
          ],
          const SizedBox(height: 10),
          _otpField(r.isParcel ? 'Pickup OTP' : 'Trip OTP'),
          ElevatedButton(
            onPressed: _busy || _otp.text.length != 4 ? null : () => _step('start', body: {'otp': _otp.text}),
            child: Text(tr(r.isParcel ? 'Parcel collected' : 'Start trip')),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextButton(onPressed: _busy ? null : _cancelRide, child: Text(tr('Cancel trip'), style: TextStyle(color: kRed))),
              TextButton(
                onPressed: _busy ? null : _noShow,
                child: Text(tr('${r.isParcel ? 'Sender' : 'Rider'} did not come (after ${r.noShowWaitMinutes} min)')),
              ),
            ],
          ),
        ]);
      default: // started
        return _col([
          Text(tr(r.isParcel ? 'Deliver the parcel' : (r.isCallDriver ? "Driving the customer's car" : 'Trip in progress')),
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          _place(Icons.location_on, kRed, r.drop.address,
              r.km > 0 ? '${r.km.toStringAsFixed(1)} km · ${money(r.fare)} · ${_payLabel(r.paymentMethod)}' : '${money(r.fare)} · ${tr(_payLabel(r.paymentMethod))}'),
          const SizedBox(height: 10),
          if (r.car != null) ...[
            _carLine(r.car!),
            const SizedBox(height: 8),
          ],
          if (r.trip.isRental) ...[
            Text(tr('${r.trip.actualKm.toStringAsFixed(1)} km driven'), style: const TextStyle(fontWeight: FontWeight.w700)),
            _tripNote(r.trip, callDriver: r.isCallDriver),
            const SizedBox(height: 10),
          ],
          if (r.chatOpen) ...[
            OutlinedButton.icon(
              onPressed: () => _openChat(r),
              icon: Badge(isLabelVisible: r.chatUnread > 0, label: Text('${r.chatUnread}'), child: const Icon(Icons.chat_bubble_outline)),
              label: Text(tr('Chat with rider')),
            ),
            const SizedBox(height: 10),
          ],
          if (r.isParcel) ...[
            _person('Receiver: ${r.receiverName ?? ''}', r.receiverPhone, null),
            const SizedBox(height: 10),
            _otpField('Delivery OTP from the receiver'),
          ],
          Row(
            children: [
              Expanded(child: OutlinedButton.icon(onPressed: () => _navigate(r.drop.point), icon: const Icon(Icons.navigation_outlined), label: Text(tr('Navigate')))),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: _busy || (r.isParcel && _otp.text.length != 4)
                      ? null
                      : () => _step('complete', body: r.isParcel ? {'otp': _otp.text} : null),
                  child: Text(tr(r.isParcel ? 'Delivered' : 'End trip')),
                ),
              ),
            ],
          ),
          // the customer's own car is not the driver's breakdown to report
          if (!r.isParcel && !r.isCallDriver && r.trip.isCity)
            TextButton(onPressed: _busy ? null : _breakdown, child: Text(tr('Vehicle broke down? End trip here'), style: TextStyle(color: kRed))),
        ]);
    }
  }

  /// The vehicle broke down mid-trip: end here, the rider pays only for the distance covered.
  Future<void> _breakdown() async {
    final note = TextEditingController();
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('End the trip: vehicle breakdown')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(tr('The rider pays only for the distance covered and can book another ride from here.')),
            const SizedBox(height: 12),
            TextField(controller: note, maxLength: 250, decoration: fieldDeco(tr('What happened? (optional)'))),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: Text(tr('Continue trip'))),
          TextButton(onPressed: () => Navigator.of(c).pop(true), child: Text(tr('End trip'), style: TextStyle(color: kRed))),
        ],
      ),
    );
    if (yes == true) await _step('end-early', body: {'reason': 'breakdown', 'note': note.text.trim()});
  }

  Widget _finishedPanel(Ride f) => _col([
        Text(tr(f.endedEarly ? 'Trip ended early' : (f.isParcel ? 'Parcel delivered' : 'Trip completed')), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        if (f.endedEarly)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              tr('${f.endReasonLabel ?? ''}${f.endedBy == 'user' ? ' (the rider ended it)' : ''} · ${(f.kmCovered ?? 0).toStringAsFixed(1)} of ${f.km.toStringAsFixed(1)} km · '
              'fare at booking ${money(f.originalFare ?? f.fare)}'),
              style: const TextStyle(color: kMute),
            ),
          ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: kInk, borderRadius: BorderRadius.circular(12)),
          child: Column(
            children: [
              Text(
                tr(f.cashToCollect
                    ? 'Collect cash'
                    : (f.awaitingOnlinePayment ? 'Rider is paying in the app' : 'Paid in the app. Do not collect cash')),
                style: const TextStyle(color: Colors.white70),
              ),
              const SizedBox(height: 4),
              Text(tr(money(f.fare)), style: const TextStyle(color: kYellow, fontSize: 34, fontWeight: FontWeight.w800)),
              Text(tr('Your earning ${money(f.earning)}${f.waitingCharge > 0 ? '  ·  includes waiting ${money(f.waitingCharge)}' : ''}'),
                  style: const TextStyle(color: Colors.white70, fontSize: 13)),
              if (f.commission > 0)
                Text(tr('Commission ${money(f.commission)}${f.commissionGst > 0 ? ' + GST ${money(f.commissionGst)}' : ''}'),
                    style: const TextStyle(color: Colors.white54, fontSize: 12)),
            ],
          ),
        ),
        if (f.awaitingOnlinePayment) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: OutlinedButton(onPressed: _busy ? null : _refreshFinished, child: Text(tr('Check payment')))),
              const SizedBox(width: 12),
              Expanded(child: OutlinedButton(onPressed: _busy ? null : _cashCollected, child: Text(tr('Took cash instead')))),
            ],
          ),
        ],
        const SizedBox(height: 10),
        Text(tr(f.isParcel ? 'Rate the sender' : 'Rate the rider'), style: const TextStyle(fontWeight: FontWeight.w700)),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 1; i <= 5; i++)
              IconButton(
                iconSize: 34,
                onPressed: () => setState(() => _stars = i),
                icon: Icon(i <= _stars ? Icons.star : Icons.star_border, color: kYellow),
              ),
          ],
        ),
        ElevatedButton(onPressed: _busy ? null : () => _finish(rate: true), child: Text(tr('Done'))),
        TextButton(onPressed: _busy ? null : () => _finish(rate: false), child: Text(tr('Skip rating'))),
      ]);

  Widget _otpField(String label) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(
          controller: _otp,
          keyboardType: TextInputType.number,
          maxLength: 4,
          textAlign: TextAlign.center,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          style: const TextStyle(fontSize: 26, letterSpacing: 12, fontWeight: FontWeight.w800),
          decoration: fieldDeco(tr(label)),
          onChanged: (_) => setState(() {}),
        ),
      );

  Widget _place(IconData icon, Color color, String address, String? note) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr(address), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                if (note != null) Text(tr(note), style: const TextStyle(color: kMute, fontSize: 13)),
              ],
            ),
          ),
        ],
      );

  /// v2.0: what a rental or outstation trip means for the driver. v2.1: the same for a call driver job.
  Widget _tripNote(TripInfo t, {bool callDriver = false}) => Text(
        callDriver ? _callDriverNote(t) : tr(t.isRental
            ? '${t.label ?? ''} rental · extra ${money(t.extraKmRate)}/km, ${money(t.extraHourRate)}/hour'
            : 'Driver allowance ${money(t.driverAllowance)} included. The rider pays tolls and parking.'),
        style: const TextStyle(color: kMute, fontSize: 13),
      );

  String _callDriverNote(TripInfo t) {
    if (t.isRental) return tr('${t.label ?? ''} with the customer · extra ${money(t.extraHourRate)}/hour');
    if (t.isOutstation) {
      return [
        tr(t.label ?? 'Outstation'),
        if (t.driverAllowance > 0) tr('Food and stay ${money(t.driverAllowance)} included.'),
        if (t.returnFare > 0) tr('Your way back ${money(t.returnFare)} included.'),
        tr('The customer pays fuel, tolls and parking.'),
      ].join(' ');
    }
    return tr('Take the car to the drop point. The fare includes your way back.');
  }

  /// v2.1 Call Driver: the customer's car ("Sedan · Automatic · Swift Dzire · TN38AB1234").
  Widget _carLine(CarInfo c) => Row(
        children: [
          const Icon(Icons.directions_car_outlined, size: 20, color: kInk),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              [
                if (c.typeLabel != null) tr(c.typeLabel!),
                tr(c.isAutomatic ? 'Automatic' : 'Manual'),
                if (c.model != null) c.model!,
                if (c.number != null) c.number!,
              ].join(' · '),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      );

  Future<void> _openChat(Ride r) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => ChatScreen(path: 'driver/rides/${r.id}/messages', title: r.riderName ?? 'Rider'),
    ));
  }

  Widget _person(String name, String? phone, String? note, [Ride? ride]) => Row(
        children: [
          const CircleAvatar(radius: 20, backgroundColor: kPaper, child: Icon(Icons.person, color: kInk)),
          const SizedBox(width: 12),
          Expanded(child: Text(tr(note != null ? '$name  $note' : name), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
          if (ride != null && ride.chatOpen)
            IconButton.filled(
              tooltip: tr('Chat with rider'),
              style: IconButton.styleFrom(backgroundColor: kYellow, foregroundColor: kInk),
              onPressed: () => _openChat(ride),
              icon: Badge(isLabelVisible: ride.chatUnread > 0, label: Text('${ride.chatUnread}'), child: const Icon(Icons.chat_bubble_outline)),
            ),
          if (phone != null)
            IconButton.filled(
              style: IconButton.styleFrom(backgroundColor: kGreen, foregroundColor: Colors.white),
              onPressed: () => launchUrl(Uri.parse('tel:$phone')),
              icon: const Icon(Icons.call),
            ),
        ],
      );

  String _payLabel(String method) => method == 'online' ? 'UPI / Card' : (method == 'wallet' ? 'Wallet' : 'Cash');

  Widget _col(List<Widget> children) =>
      Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: children);

  Widget _roundButton(IconData icon, VoidCallback onTap) => Material(
        color: Colors.white,
        shape: const CircleBorder(side: BorderSide(color: kLine)),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Padding(padding: const EdgeInsets.all(12), child: Icon(icon, color: kInk)),
        ),
      );
}
