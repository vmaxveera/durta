import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../geo.dart';
import '../map_view.dart';
import '../models.dart';
import '../session.dart';
import '../theme.dart';
import 'account.dart';
import 'booking.dart';
import 'call_driver.dart';
import 'history.dart';
import 'parcel_details.dart';
import 'place_search.dart';
import 'wallet.dart';
import '../i18n.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final MapController _map = MapController();
  final GlobalKey<ScaffoldState> _scaffold = GlobalKey<ScaffoldState>();
  bool _mapReady = false;
  bool _locating = true;
  Place? _pickup;
  List<LatLng> _cars = [];
  Timer? _carsTimer;

  LatLng get _fallback => Session.config?.defaultCenter ?? const LatLng(11.0168, 76.9558);

  @override
  void initState() {
    super.initState();
    _locate();
    _carsTimer = Timer.periodic(const Duration(seconds: 12), (_) => _loadCars());
  }

  @override
  void dispose() {
    _carsTimer?.cancel();
    super.dispose();
  }

  Future<void> _locate() async {
    setState(() => _locating = true);
    final here = await currentLocation();
    if (!mounted) return;
    if (here == null) {
      setState(() => _locating = false);
      toast(context, tr('Turn on location, or set your pickup point by hand.'));
      return;
    }
    if (_mapReady) _map.move(here, 16);
    final place = await placeFromPoint(here);
    if (!mounted) return;
    setState(() {
      _pickup = place;
      _locating = false;
    });
    _loadCars();
  }

  Future<void> _loadCars() async {
    final p = _pickup?.point;
    if (p == null) return;
    try {
      final r = await Api.get('drivers/nearby?lat=${p.latitude}&lng=${p.longitude}') as Map<String, dynamic>;
      final list = ((r['drivers'] as List?) ?? [])
          .map((d) => LatLng((d['lat'] as num).toDouble(), (d['lng'] as num).toDouble()))
          .toList();
      if (mounted) setState(() => _cars = list);
    } catch (_) {
      // not important enough to bother the rider
    }
  }

  Future<void> _changePickup() async {
    final place = await Navigator.of(context).push(MaterialPageRoute<Place>(
      builder: (_) => PlaceSearchScreen(title: tr('Pickup point'), near: _pickup?.point ?? _fallback),
    ));
    if (place == null || !mounted) return;
    setState(() => _pickup = place);
    if (_mapReady) _map.move(place.point, 16);
    _loadCars();
  }

  Future<void> _whereTo([Service? service]) async {
    final pickup = _pickup;
    if (pickup == null) {
      toast(context, tr('Set your pickup point first.'));
      _changePickup();
      return;
    }
    final drop = await Navigator.of(context).push(MaterialPageRoute<Place>(
      builder: (_) => PlaceSearchScreen(title: service?.isParcel == true ? 'Deliver to' : 'Where to?', near: pickup.point),
    ));
    if (drop == null || !mounted) return;
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => service != null && service.isParcel
          ? ParcelDetailsScreen(pickup: pickup, drop: drop, service: service)
          : BookingScreen(pickup: pickup, drop: drop, service: service),
    ));
  }

  /// v2.0: a rental starts and ends at the pickup point; an outstation trip asks where to first.
  Future<void> _trip(String type) async {
    final pickup = _pickup;
    if (pickup == null) {
      toast(context, tr('Set your pickup point first.'));
      _changePickup();
      return;
    }
    Place? drop;
    if (type == 'outstation') {
      drop = await Navigator.of(context).push(MaterialPageRoute<Place>(
        builder: (_) => PlaceSearchScreen(title: 'Going to (another town)', near: pickup.point),
      ));
      if (drop == null || !mounted) return;
    }
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => BookingScreen(pickup: pickup, drop: drop, tripType: type)));
  }

  /// v2.1 Call Driver: choose hourly / one way / outstation and the car first.
  void _callDriver(Service s) {
    final pickup = _pickup;
    if (pickup == null) {
      toast(context, tr('Set your pickup point first.'));
      _changePickup();
      return;
    }
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => CallDriverScreen(service: s, pickup: pickup)));
  }

  void _open(Widget screen) {
    Navigator.of(context).pop(); // close the drawer
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen)).then((_) {
      if (mounted) setState(() {}); // name / wallet may have changed
    });
  }

  @override
  Widget build(BuildContext context) {
    final pickup = _pickup;
    final supportPhone = Session.config?.supportPhone ?? '';
    final services = Session.config?.services ?? const <Service>[];
    // rides and parcels in the first row; Call Driver, Rental and Outstation in the second
    final mainServices = services.where((s) => !s.isCallDriver).toList();
    final driverServices = services.where((s) => s.isCallDriver).toList();
    final rentals = Session.config?.rentals == true, outstation = Session.config?.outstation == true;
    final second = <Widget>[
      for (final s in driverServices) _tripTile(s.slug, vehicleIcon(s.icon), s.name, onTap: () => _callDriver(s)),
      if (rentals) _tripTile('rental', Icons.timer_outlined, 'Rental'),
      if (outstation) _tripTile('outstation', Icons.add_road, 'Outstation'),
    ];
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
                    Text(tr(Session.profile?.name ?? 'Rider'), style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text(tr(Session.profile?.phone ?? ''), style: const TextStyle(color: Colors.white70)),
                  ],
                ),
              ),
              ListTile(leading: const Icon(Icons.history), title: Text(tr('My rides')), onTap: () => _open(const HistoryScreen())),
              ListTile(leading: const Icon(Icons.account_balance_wallet_outlined), title: Text(tr('Wallet')), onTap: () => _open(const WalletScreen())),
              ListTile(leading: const Icon(Icons.person_outline), title: Text(tr('Account')), onTap: () => _open(const AccountScreen())),
              if (supportPhone.isNotEmpty)
                ListTile(
                  leading: const Icon(Icons.support_agent),
                  title: Text(tr('Call support')),
                  onTap: () => launchUrl(Uri.parse('tel:$supportPhone')),
                ),
            ],
          ),
        ),
      ),
      body: Stack(
        children: [
          AppMap(
            controller: _map,
            center: pickup?.point ?? _fallback,
            onReady: () {
              _mapReady = true;
              final p = _pickup?.point;
              if (p != null) _map.move(p, 16);
            },
            markers: [
              for (final c in _cars) carMarker(c, size: 28),
              if (pickup != null) pinMarker(pickup.point, color: kGreen),
            ],
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _roundButton(Icons.menu, () => _scaffold.currentState?.openDrawer()),
                  _roundButton(Icons.my_location, _locate),
                ],
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Panel(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      InkWell(
                        onTap: _changePickup,
                        child: Row(
                          children: [
                            const Icon(Icons.trip_origin, color: kGreen, size: 20),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                tr(_locating ? 'Finding your location...' : (pickup?.address ?? 'Tap to set pickup point')),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 14),
                              ),
                            ),
                            const Icon(Icons.edit_outlined, size: 18, color: kMute),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      if (services.isEmpty)
                        ElevatedButton.icon(
                          onPressed: () => _whereTo(),
                          icon: const Icon(Icons.search),
                          label: Text(tr('Where to?')),
                        )
                      else ...[
                        Text(tr('What do you need?'), style: TextStyle(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 8),
                        if (mainServices.isNotEmpty)
                          Row(
                            children: [
                              for (var i = 0; i < mainServices.length; i++) ...[
                                if (i > 0) const SizedBox(width: 8),
                                Expanded(child: _serviceTile(mainServices[i])),
                              ],
                            ],
                          ),
                        if (second.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              for (var i = 0; i < second.length; i++) ...[
                                if (i > 0) const SizedBox(width: 8),
                                Expanded(child: second[i]),
                              ],
                            ],
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// One tile per module that is switched on in the admin panel.
  Widget _serviceTile(Service s) => Material(
        color: s.isParcel ? const Color(0xFFFFF4D1) : kPaper,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => _whereTo(s),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(vehicleIcon(s.icon), size: 30, color: kInk),
                const SizedBox(height: 6),
                Text(tr(s.name), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
              ],
            ),
          ),
        ),
      );

  Widget _tripTile(String type, IconData icon, String label, {VoidCallback? onTap}) => Material(
        color: kPaper,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap ?? () => _trip(type),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 22, color: kInk),
                const SizedBox(width: 6),
                Flexible(child: Text(tr(label), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13))),
              ],
            ),
          ),
        ),
      );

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
