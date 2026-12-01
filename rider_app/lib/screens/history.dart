import 'package:flutter/material.dart';

import '../api.dart';
import '../models.dart';
import '../session.dart';
import '../theme.dart';
import 'ride.dart';
import '../i18n.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final List<Ride> _rides = [];
  int _page = 1;
  bool _loading = false;
  bool _hasMore = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_loading || !_hasMore) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await Api.get('rides?page=$_page') as Map<String, dynamic>;
      final list = ((r['rides'] as List?) ?? []).map((e) => Ride.fromJson(e as Map<String, dynamic>)).toList();
      if (!mounted) return;
      setState(() {
        _rides.addAll(list);
        _hasMore = r['has_more'] == true;
        _page++;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Color _statusColor(String s) => s == 'completed' ? kGreen : (s == 'cancelled' || s == 'no_drivers' ? kRed : kMute);

  @override
  Widget build(BuildContext context) {
    Widget body;
    if (_rides.isEmpty && _loading) {
      body = const Center(child: CircularProgressIndicator(color: kYellow));
    } else if (_rides.isEmpty) {
      body = Center(child: Text(tr(_error ?? 'No rides yet.'), style: const TextStyle(color: kMute, fontSize: 16)));
    } else {
      body = ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _rides.length + (_hasMore ? 1 : 0),
        itemBuilder: (_, i) {
          if (i >= _rides.length) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: OutlinedButton(onPressed: _loading ? null : _load, child: Text(tr(_loading ? 'Loading...' : 'Show more'))),
            );
          }
          final r = _rides[i];
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(tr(niceDate(r.createdAt)), style: const TextStyle(color: kMute, fontSize: 13)),
                      Text(tr(r.status.replaceAll('_', ' ').toUpperCase()),
                          style: TextStyle(color: _statusColor(r.status), fontSize: 12, fontWeight: FontWeight.w800)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (r.isScheduled)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: InkWell(
                        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => RideScreen(ride: r))),
                        child: Text(tr('Pickup ${niceDate(r.scheduledAt ?? '')}  ·  view or cancel'),
                            style: const TextStyle(fontWeight: FontWeight.w700, decoration: TextDecoration.underline)),
                      ),
                    ),
                  _line(Icons.trip_origin, kGreen, r.pickup.address),
                  const SizedBox(height: 4),
                  _line(Icons.location_on, kRed, r.drop.address),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(tr('${r.isParcel ? 'Parcel · ' : ''}${r.vehicleType}  ·  ${r.trip.isRental ? (r.trip.label ?? '') : '${r.km.toStringAsFixed(1)} km'}  ·  ${r.code}'),
                          style: const TextStyle(color: kMute, fontSize: 13)),
                      Text(tr(money(r.fare)), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      );
    }
    return Scaffold(appBar: AppBar(title: Text(tr('My rides'))), body: body);
  }

  Widget _line(IconData icon, Color color, String text) => Row(
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 8),
          Expanded(child: Text(tr(text), maxLines: 1, overflow: TextOverflow.ellipsis)),
        ],
      );
}
