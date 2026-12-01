import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../brand.dart';
import '../checkout.dart';
import '../geo.dart';
import '../map_view.dart';
import '../models.dart';
import '../session.dart';
import '../theme.dart';
import 'booking.dart';
import 'call_driver.dart';
import 'chat.dart';
import 'home.dart';
import 'splash.dart';
import '../i18n.dart';

/// The live ride: searching -> driver on the way -> trip -> pay -> rate.
/// Asks the server for the latest state every 4 seconds.
class RideScreen extends StatefulWidget {
  final Ride ride;
  const RideScreen({super.key, required this.ride});

  @override
  State<RideScreen> createState() => _RideScreenState();
}

class _RideScreenState extends State<RideScreen> {
  final MapController _map = MapController();
  final Checkout _checkout = Checkout();
  final _comment = TextEditingController();
  late Ride _ride = widget.ride;
  late List<LatLng> _route = _decodeRoute(widget.ride);
  Timer? _timer;
  bool _mapReady = false;
  bool _busy = false;
  bool _polling = false;
  int _stars = 5;
  String _lastStatus = '';

  @override
  void initState() {
    super.initState();
    _lastStatus = _ride.status;
    _timer = Timer.periodic(const Duration(seconds: 4), (_) => _poll());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _checkout.dispose();
    _comment.dispose();
    super.dispose();
  }

  List<LatLng> _decodeRoute(Ride r) {
    final poly = r.polyline;
    return poly != null ? decodePolyline(poly) : [r.pickup.point, r.drop.point];
  }

  Future<void> _poll() async {
    // keep polling while the ride is live or a payment is still expected (the bank may confirm it late)
    if (_polling || !(_ride.isLive || _ride.needsPayment || _dueSoon)) return;
    _polling = true;
    try {
      final r = Ride.fromJson(await Api.get('rides/${_ride.id}') as Map<String, dynamic>);
      if (!mounted) return;
      setState(() => _ride = r);
      if (r.status != _lastStatus) {
        _lastStatus = r.status;
        _fit();
      } else if (r.driver?.position != null && _mapReady && r.isLive) {
        _fit();
      }
    } catch (_) {
      // a missed poll is fine; the next one will catch up
    } finally {
      _polling = false;
    }
  }

  /// Keeps the useful points in view: driver + pickup before the trip, driver + drop during it.
  void _fit() {
    if (!_mapReady) return;
    final car = _ride.driver?.position;
    if (_ride.status == 'accepted' || _ride.status == 'arrived') {
      fitPoints(_map, [_ride.pickup.point, if (car != null) car], padding: const EdgeInsets.all(70));
    } else if (_ride.trip.isRental) {
      _map.move(car ?? _ride.pickup.point, 15); // a rental has no destination
    } else if (_ride.status == 'started') {
      fitPoints(_map, [_ride.drop.point, if (car != null) car], padding: const EdgeInsets.all(70));
    } else {
      fitPoints(_map, _route);
    }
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

  /// A ride booked in advance: start checking 20 minutes before pickup, when the driver search begins.
  bool get _dueSoon {
    final at = DateTime.tryParse((_ride.scheduledAt ?? '').replaceFirst(' ', 'T'));
    return _ride.isScheduled && at != null && at.difference(DateTime.now()).inMinutes < 20;
  }

  String get _cancelLabel => _ride.cancelFeeNow > 0 ? 'Cancel ride (${money(_ride.cancelFeeNow)} fee)' : 'Cancel ride';

  /// Lines explaining anything added on top of the upfront fare.
  List<Widget> _extras() => [
        // v2.1 Call Driver: hours with a driver, extra time only; outstation without tolls note
        if (_ride.trip.isRental && _ride.isCallDriver)
          Text(tr('${_ride.trip.label ?? ''} with a driver · extra ${money(_ride.trip.extraHourRate)}/hour'), style: const TextStyle(color: kMute, fontSize: 13)),
        if (_ride.trip.isRental && _ride.isCallDriver && _ride.trip.extra > 0)
          Text(tr('Includes ${money(_ride.trip.extra)} for extra time'), style: const TextStyle(color: kMute, fontSize: 13)),
        if (_ride.trip.isRental && !_ride.isCallDriver)
          Text(tr('${_ride.trip.label ?? ''} rental · extra ${money(_ride.trip.extraKmRate)}/km, ${money(_ride.trip.extraHourRate)}/hour'),
              style: const TextStyle(color: kMute, fontSize: 13)),
        if (_ride.trip.isRental && !_ride.isCallDriver && _ride.trip.extra > 0)
          Text(tr('Includes ${money(_ride.trip.extra)} for extra time and kilometres (${_ride.trip.actualKm.toStringAsFixed(1)} km driven)'),
              style: const TextStyle(color: kMute, fontSize: 13)),
        if (_ride.trip.isOutstation && _ride.isCallDriver)
          Text(tr('${_ride.trip.label ?? ''} · fuel, tolls and parking are yours'), style: const TextStyle(color: kMute, fontSize: 13)),
        if (_ride.trip.isOutstation && !_ride.isCallDriver)
          Text(tr('${_ride.trip.label ?? ''} · tolls and parking are paid on the way'), style: const TextStyle(color: kMute, fontSize: 13)),
        if (_ride.waitingCharge > 0)
          Text(tr('Includes waiting charge of ${money(_ride.waitingCharge)}'), style: const TextStyle(color: kMute, fontSize: 13)),
        if (_ride.previousDues > 0)
          Text(tr('Includes ${money(_ride.previousDues)} cancellation fee from an earlier ride'), style: const TextStyle(color: kMute, fontSize: 13)),
      ];

  Future<void> _cancel() async {
    final fee = _ride.cancelFeeNow;
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr(_ride.isScheduled ? 'Cancel this booking?' : 'Cancel this ride?')),
        content: fee > 0
            ? Text(tr('Your driver is already on the way. Cancelling now costs ${money(fee)}, which is added to your next ride.'))
            : null,
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: Text(tr('Keep ride'))),
          TextButton(onPressed: () => Navigator.of(c).pop(true), child: Text(tr('Cancel ride'), style: TextStyle(color: kRed))),
        ],
      ),
    );
    if (yes != true) return;
    await _run(() async {
      final r = await Api.post('rides/${_ride.id}/cancel', {'reason': 'Cancelled by rider'});
      if (mounted) setState(() => _ride = Ride.fromJson(r as Map<String, dynamic>));
    });
  }

  Future<void> _pay() => _run(() async {
        final options = await Api.post('rides/${_ride.id}/pay') as Map<String, dynamic>;
        await _checkout.pay(options);
        final r = await Api.get('rides/${_ride.id}') as Map<String, dynamic>;
        if (mounted) {
          setState(() => _ride = Ride.fromJson(r));
          toast(context, tr('Payment received. Thank you!'));
        }
      });

  Future<void> _rate() => _run(() async {
        await Api.post('rides/${_ride.id}/rate', {'stars': _stars, 'comment': _comment.text.trim()});
        _goHome();
      });

  /// Tells the server the rider was asked, so the rating screen does not come back on the next launch.
  Future<void> _skipRating() => _run(() async {
        try {
          await Api.post('rides/${_ride.id}/rate', {'skip': true});
        } catch (_) {
          // not important enough to keep the rider here
        }
        _goHome();
      });

  Future<void> _sos() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('Emergency SOS')),
        content: Text(tr('This alerts our support team, texts your trusted contacts your live trip, and calls ${Session.config?.sosPhone ?? '112'}.')),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: Text(tr('Back'))),
          TextButton(onPressed: () => Navigator.of(c).pop(true), child: Text(tr('Call now'), style: TextStyle(color: kRed))),
        ],
      ),
    );
    if (yes != true) return;
    final car = _ride.driver?.position;
    // tell the server but never wait for it before dialling
    Api.post('sos', {if (car != null) 'lat': car.latitude, if (car != null) 'lng': car.longitude}).catchError((_) => null);
    launchUrl(Uri.parse('tel:${Session.config?.sosPhone ?? '112'}'));
  }

  void _goHome() {
    Session.refreshProfile().then((_) {}, onError: (_) {}); // wallet balance may have changed
    if (mounted) replaceAll(context, const HomeScreen());
  }

  @override
  Widget build(BuildContext context) {
    final car = _ride.isLive ? _ride.driver?.position : null;
    return Scaffold(
      body: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                AppMap(
                  controller: _map,
                  center: _ride.pickup.point,
                  zoom: 14,
                  route: _route,
                  onReady: () {
                    _mapReady = true;
                    _fit();
                  },
                  markers: [
                    pinMarker(_ride.pickup.point, color: kGreen),
                    if (!_ride.trip.isRental) pinMarker(_ride.drop.point, color: kRed),
                    if (car != null)
                      carMarker(car,
                          icon: _ride.isCallDriver ? (_ride.status == 'started' ? Icons.directions_car : Icons.person) : (_ride.isParcel ? Icons.two_wheeler : Icons.local_taxi)),
                  ],
                ),
                if (const ['accepted', 'arrived', 'started'].contains(_ride.status))
                  SafeArea(
                    child: Align(
                      alignment: Alignment.topRight,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: kRed,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(96, 44),
                          ),
                          onPressed: _sos,
                          icon: const Icon(Icons.sos),
                          label: Text(tr('SOS')),
                        ),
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
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(18),
                child: _panel(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _panel() {
    switch (_ride.status) {
      case 'scheduled':
        return _column([
          Text(tr('${_ride.isParcel ? 'Parcel pickup' : 'Ride'} booked for ${niceDate(_ride.scheduledAt ?? '')}'),
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Text(tr('We start finding a driver shortly before the pickup time. Open the app then to see your driver. You can find this booking under My rides.'),
              style: TextStyle(color: kMute)),
          const SizedBox(height: 8),
          Text(tr('${_ride.vehicleType}  ·  ${money(_ride.fare)}  ·  ${_payLabel()}'), style: const TextStyle(fontWeight: FontWeight.w600)),
          ..._extras(),
          const SizedBox(height: 14),
          ElevatedButton(onPressed: _goHome, child: Text(tr('Back to home'))),
          TextButton(onPressed: _busy ? null : _cancel, child: Text(tr('Cancel this booking (free)'), style: TextStyle(color: kRed))),
        ]);
      case 'searching':
        return _column([
          Text(tr(_ride.isParcel ? 'Finding a delivery partner...' : (_ride.isCallDriver ? 'Finding a driver for your car...' : 'Finding a driver near you...')),
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          const LinearProgressIndicator(color: kYellow, backgroundColor: kLine),
          const SizedBox(height: 12),
          Text(tr('${_ride.vehicleType}  ·  ${money(_ride.fare)}  ·  ${_payLabel()}'), style: const TextStyle(color: kMute)),
          const SizedBox(height: 14),
          OutlinedButton(onPressed: _busy ? null : _cancel, child: Text(tr(_cancelLabel))),
        ]);
      case 'accepted':
      case 'arrived':
        return _column([
          Text(
              tr(_ride.status == 'arrived'
                  ? (_ride.isParcel ? 'Delivery partner is at the pickup' : 'Your driver has arrived')
                  : (_ride.isParcel ? 'Delivery partner is on the way' : 'Driver is on the way')),
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          _driverCard(),
          const SizedBox(height: 12),
          _otpBox(
            _ride.isParcel
                ? '${_ride.otpIsPin ? 'Your ride PIN' : 'Pickup OTP'}: tell it to the delivery partner when you hand over the parcel'
                : (_ride.otpIsPin ? 'Your ride PIN: tell it to your driver to start the trip' : 'Tell this OTP to your driver to start the trip'),
            _ride.startOtp,
          ),
          const SizedBox(height: 12),
          if (_ride.status == 'arrived' && _ride.waitPerMinute > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(tr('Free waiting for ${_ride.waitFreeMinutes} min, then ${money(_ride.waitPerMinute)} a minute is added to the fare.'),
                  textAlign: TextAlign.center, style: const TextStyle(color: kMute, fontSize: 13)),
            ),
          OutlinedButton.icon(onPressed: _busy ? null : _shareTrip, icon: const Icon(Icons.share_location), label: Text(tr('Share trip'))),
          OutlinedButton(onPressed: _busy ? null : _cancel, child: Text(tr(_cancelLabel))),
        ]);
      case 'started':
        final parcel = _ride.parcel;
        return _column([
          Text(tr(_ride.isParcel ? 'Your parcel is on the way' : (_ride.isCallDriver ? 'Your driver is driving your car' : 'On the way to your destination')),
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(tr(_ride.drop.address), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kMute)),
          const SizedBox(height: 12),
          _driverCard(),
          if (parcel != null) ...[
            const SizedBox(height: 12),
            _otpBox('Delivery OTP: ${parcel.receiverName} must tell it to the delivery partner to receive the parcel', parcel.deliveryOtp),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => _shareDeliveryOtp(parcel),
              icon: const Icon(Icons.sms_outlined),
              label: Text(tr('Send OTP to ${parcel.receiverName}')),
            ),
          ],
          const SizedBox(height: 10),
          Text(tr('Fare ${money(_ride.fare)}  ·  ${_payLabel()}'), style: const TextStyle(fontWeight: FontWeight.w600)),
          ..._extras(),
          const SizedBox(height: 8),
          OutlinedButton.icon(onPressed: _busy ? null : _shareTrip, icon: const Icon(Icons.share_location), label: Text(tr('Share trip'))),
          if (!_ride.isParcel && !_ride.isCallDriver && _ride.trip.type == 'city') ...[
            const SizedBox(height: 10),
            OutlinedButton(onPressed: _busy ? null : _endEarly, child: Text(tr('End ride here'))),
          ],
        ]);
      case 'completed':
        return _completed();
      case 'no_drivers':
        return _ended('No drivers available', 'Sorry, all nearby drivers are busy. Please try again in a few minutes.');
      default:
        final why = _ride.cancelledBy == 'user'
            ? 'You cancelled this ride.'
            : (_ride.cancelFee > 0 ? 'Your driver waited at the pickup point and could not find you.' : 'This ride was cancelled.');
        return _ended('Ride cancelled',
            _ride.cancelFee > 0 ? '$why A cancellation fee of ${money(_ride.cancelFee)} will be added to your next ride.' : why);
    }
  }

  /// Gets the public live-trip link and offers WhatsApp, a text to each trusted contact, or copying the link.
  Future<void> _shareTrip() => _run(() async {
        final r = await Api.post('rides/${_ride.id}/share') as Map<String, dynamic>;
        final text = '${r['text']}';
        final url = '${r['url']}';
        final contacts = ((r['contacts'] as List?) ?? []).cast<Map<String, dynamic>>();
        if (!mounted) return;
        await showModalBottomSheet<void>(
          context: context,
          builder: (c) => SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  title: Text(tr('Share your trip'), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
                  subtitle: Text(tr('Anyone with the link can follow this trip live until it ends.')),
                ),
                ListTile(
                  leading: const Icon(Icons.chat_outlined),
                  title: Text(tr('WhatsApp')),
                  onTap: () {
                    Navigator.of(c).pop();
                    launchUrl(Uri.parse('https://wa.me/?text=${Uri.encodeComponent(text)}'), mode: LaunchMode.externalApplication);
                  },
                ),
                for (final ct in contacts)
                  ListTile(
                    leading: const Icon(Icons.sms_outlined),
                    title: Text(tr('Text ${ct['name']}')),
                    onTap: () {
                      Navigator.of(c).pop();
                      launchUrl(Uri.parse('sms:${ct['phone']}?body=${Uri.encodeComponent(text)}'));
                    },
                  ),
                ListTile(
                  leading: const Icon(Icons.link),
                  title: Text(tr('Copy link')),
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: url));
                    Navigator.of(c).pop();
                    toast(context, tr('Link copied.'));
                  },
                ),
              ],
            ),
          ),
        );
      });

  /// Rider ends the trip before the destination and picks a reason. The fare is worked out for the distance covered.
  Future<void> _endEarly() async {
    const labels = {
      'breakdown': 'The vehicle broke down',
      'issue': 'Another problem (driver, safety, route, AC...)',
      'stop': 'I want to get off here',
    };
    String? reason;
    final note = TextEditingController();
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (c) => StatefulBuilder(
        builder: (c, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(18, 18, 18, 18 + MediaQuery.of(c).viewInsets.bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(tr('End the ride here?'), style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text(tr('You pay only for the distance covered so far, never more than the price at booking.'), style: TextStyle(color: kMute)),
              const SizedBox(height: 8),
              for (final e in labels.entries)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    reason == e.key ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                    color: reason == e.key ? Theme.of(c).colorScheme.primary : kMute,
                  ),
                  title: Text(tr(e.value)),
                  onTap: () => setSheet(() => reason = e.key),
                ),
              if (reason == 'issue') TextField(controller: note, maxLength: 250, decoration: fieldDeco(tr('What went wrong?'))),
              const SizedBox(height: 8),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: kRed, foregroundColor: Colors.white),
                onPressed: reason == null ? null : () => Navigator.of(c).pop(true),
                child: Text(tr('End ride')),
              ),
              TextButton(onPressed: () => Navigator.of(c).pop(false), child: Text(tr('Go back to the ride'))),
            ],
          ),
        ),
      ),
    );
    if (ok != true || reason == null) return;
    if (reason == 'issue' && note.text.trim().length < 3) {
      if (mounted) toast(context, tr('Please tell us briefly what went wrong.'));
      return;
    }
    await _run(() async {
      final here = await currentLocation();
      final r = await Api.post('rides/${_ride.id}/end-early', {
        'reason': reason,
        'note': note.text.trim(),
        if (here != null) 'lat': here.latitude,
        if (here != null) 'lng': here.longitude,
      });
      if (mounted) setState(() => _ride = Ride.fromJson(r as Map<String, dynamic>));
    });
  }

  /// After a breakdown: book again from where the vehicle stopped to the same destination.
  Future<void> _rebook() => _run(() async {
        if (!_ride.rated) {
          try {
            await Api.post('rides/${_ride.id}/rate', {'skip': true});
          } catch (_) {
            // not important
          }
        }
        final pickup = await placeFromPoint(_ride.endPoint ?? _ride.pickup.point);
        Service? service;
        for (final s in Session.config?.services ?? const <Service>[]) {
          if (s.name == _ride.service) service = s;
        }
        if (!mounted) return;
        final nav = Navigator.of(context); // keep the navigator: this screen is removed by the next line
        nav.pushAndRemoveUntil(MaterialPageRoute<void>(builder: (_) => const HomeScreen()), (route) => false);
        nav.push(MaterialPageRoute<void>(builder: (_) => BookingScreen(pickup: pickup, drop: _ride.drop, service: service)));
      });

  Widget _completed() {
    return _column([
      Text(tr(_ride.endedEarly ? 'Trip ended early' : (_ride.isParcel ? 'Parcel delivered' : (_ride.isCallDriver ? 'Trip completed' : 'You have arrived'))),
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
      if (_ride.endedEarly) ...[
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: const Color(0xFFFFF4D1), borderRadius: BorderRadius.circular(12), border: Border.all(color: kYellow)),
          child: Text(
            tr('${_ride.endReasonLabel ?? ''}${_ride.endedBy == 'driver' ? ' (reported by the driver)' : ''}\n'
            '${(_ride.kmCovered ?? 0).toStringAsFixed(1)} of ${_ride.km.toStringAsFixed(1)} km covered. '
            'Price at booking ${money(_ride.originalFare ?? _ride.fare)}, charged for the distance covered.'
            '${_ride.endReason == 'issue' ? '\nOur team will look into what happened.' : ''}'),
          ),
        ),
        if (_ride.endReason == 'breakdown') ...[
          const SizedBox(height: 8),
          ElevatedButton(onPressed: _busy ? null : _rebook, child: Text(tr('Book another ride to the same place'))),
        ],
      ],
      const SizedBox(height: 10),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(tr('Total fare'), style: TextStyle(color: kMute, fontSize: 16)),
          Text(tr(money(_ride.fare)), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
        ],
      ),
      if (_ride.surgeLabel != null && _ride.surgeAmount > 0)
        Text(tr('Includes ${_ride.surgeLabel}: ${money(_ride.surgeAmount)}'), style: const TextStyle(color: kMute, fontSize: 13)),
      if (_ride.discount > 0) Text(tr('Includes promo discount of ${money(_ride.discount)}'), style: const TextStyle(color: kGreen)),
      ..._extras(),
      const SizedBox(height: 10),
      if (_ride.needsPayment) ...[
        ElevatedButton(onPressed: _busy ? null : _pay, child: Text(tr(_busy ? 'Please wait...' : 'Pay ${money(_ride.fare)} now'))),
        const SizedBox(height: 6),
        Text(tr('Pay by UPI or card. If it does not work, you can pay the driver in cash.'),
            textAlign: TextAlign.center, style: TextStyle(color: kMute, fontSize: 13)),
      ] else if (!_ride.rated) ...[
        Text(tr(_ride.paymentMethod == 'cash' ? 'Please pay the driver in cash.' : 'Paid. Thank you!'), style: const TextStyle(color: kMute)),
        const SizedBox(height: 10),
        Text(tr(_ride.isParcel ? 'How was the delivery?' : (_ride.isCallDriver ? 'How was your driver?' : 'How was your ride?')), style: const TextStyle(fontWeight: FontWeight.w700)),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 1; i <= 5; i++)
              IconButton(
                iconSize: 36,
                onPressed: () => setState(() => _stars = i),
                icon: Icon(i <= _stars ? Icons.star : Icons.star_border, color: kYellow),
              ),
          ],
        ),
        TextField(controller: _comment, maxLength: 300, decoration: fieldDeco(tr('Comment (optional)'))),
        ElevatedButton(onPressed: _busy ? null : _rate, child: Text(tr('Submit rating'))),
        TextButton(onPressed: _busy ? null : _skipRating, child: Text(tr('Skip'))),
      ] else
        ElevatedButton(onPressed: _goHome, child: Text(tr('Done'))),
    ]);
  }

  Widget _ended(String title, String message) => _column([
        Text(tr(title), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Text(tr(message), style: const TextStyle(color: kMute, fontSize: 15)),
        const SizedBox(height: 16),
        ElevatedButton(onPressed: _goHome, child: Text(tr('Back to home'))),
      ]);

  Widget _otpBox(String label, String? otp) => Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
        decoration: BoxDecoration(color: kInk, borderRadius: BorderRadius.circular(12)),
        child: Column(
          children: [
            Text(tr(label), textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, fontSize: 13)),
            const SizedBox(height: 4),
            Text(tr(otp ?? '----'), style: const TextStyle(color: kYellow, fontSize: 32, fontWeight: FontWeight.w800, letterSpacing: 10)),
          ],
        ),
      );

  /// Opens the phone's SMS app with the delivery OTP typed in, addressed to the receiver.
  void _shareDeliveryOtp(ParcelInfo parcel) {
    final phone = parcel.receiverPhone;
    final otp = parcel.deliveryOtp;
    if (phone == null || otp == null) return;
    final text = 'Your ${Session.config?.appName ?? kBrandName} parcel is on the way. Give OTP $otp to the delivery partner to receive it.';
    launchUrl(Uri.parse('sms:$phone?body=${Uri.encodeComponent(text)}'));
  }

  Widget _column(List<Widget> children) =>
      Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: children);

  String _payLabel() {
    switch (_ride.paymentMethod) {
      case 'online':
        return 'UPI / Card';
      case 'wallet':
        return 'Wallet';
      default:
        return 'Cash';
    }
  }

  Widget _driverCard() {
    final d = _ride.driver;
    if (d == null) return const SizedBox.shrink();
    final phone = d.phone;
    final car = [d.vehicleColor, d.vehicleModel].where((s) => s != null).join(' ');
    return Row(
      children: [
        const CircleAvatar(radius: 24, backgroundColor: kPaper, child: Icon(Icons.person, color: kInk)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tr('${d.name}  ★ ${d.rating.toStringAsFixed(1)}'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              // a call driver has no vehicle: show the rider's own car that they drive
              if (_ride.isCallDriver && _ride.car != null) ...[
                Text(tr('Driving your car'), style: const TextStyle(color: kMute, fontSize: 13)),
                Text(carText(_ride.car!), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
              ] else ...[
                Text(tr(d.vehicleNumber ?? ''), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, letterSpacing: 1)),
                if (car.isNotEmpty) Text(tr(car), style: const TextStyle(color: kMute, fontSize: 13)),
              ],
            ],
          ),
        ),
        if (_ride.chatOpen)
          IconButton.filled(
            tooltip: tr('Chat with driver'),
            style: IconButton.styleFrom(backgroundColor: kYellow, foregroundColor: kInk),
            onPressed: _openChat,
            icon: Badge(
              isLabelVisible: _ride.chatUnread > 0,
              label: Text('${_ride.chatUnread}'),
              child: const Icon(Icons.chat_bubble_outline),
            ),
          ),
        if (phone != null)
          IconButton.filled(
            style: IconButton.styleFrom(backgroundColor: kGreen, foregroundColor: Colors.white),
            onPressed: () => launchUrl(Uri.parse('tel:$phone')),
            icon: const Icon(Icons.call),
          ),
      ],
    );
  }

  Future<void> _openChat() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => ChatScreen(path: 'rides/${_ride.id}/messages', title: _ride.driver?.name ?? 'Driver'),
    ));
    if (mounted) _poll(); // the messages are read now
  }
}
