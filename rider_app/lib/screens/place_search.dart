import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../api.dart';
import '../geo.dart';
import '../map_view.dart';
import '../models.dart';
import '../theme.dart';
import '../i18n.dart';

/// Type an address or choose a point on the map. Pops with the chosen [Place].
class PlaceSearchScreen extends StatefulWidget {
  final String title;
  final LatLng near;
  const PlaceSearchScreen({super.key, required this.title, required this.near});

  @override
  State<PlaceSearchScreen> createState() => _PlaceSearchScreenState();
}

class _PlaceSearchScreenState extends State<PlaceSearchScreen> {
  final _query = TextEditingController();
  Timer? _debounce;
  List<Place> _results = [];
  bool _busy = false;
  bool _searched = false;
  List<Place> _popular = []; // areas the admin marked for one-tap choice

  @override
  void initState() {
    super.initState();
    _loadPopular();
  }

  Future<void> _loadPopular() async {
    try {
      final r = await Api.get('areas') as Map<String, dynamic>;
      final list = ((r['areas'] as List?) ?? [])
          .map((e) => e as Map<String, dynamic>)
          .map((a) => Place(name: '${a['name']}', address: '${a['name']}, ${a['city']}', point: LatLng(double.parse('${a['lat']}'), double.parse('${a['lng']}'))))
          .toList();
      if (mounted) setState(() => _popular = list);
    } catch (_) {
      // the list is only a shortcut; search still works without it
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  // the free address-search server allows about one request a second, so wait until the rider pauses typing
  void _onChanged(String text) {
    _debounce?.cancel();
    if (text.trim().length < 3) {
      setState(() {
        _results = [];
        _searched = false;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 1100), _search);
  }

  Future<void> _search() async {
    _debounce?.cancel();
    final text = _query.text.trim();
    if (text.length < 3) return;
    setState(() => _busy = true);
    try {
      final r = await Api.get('geo/search?q=${Uri.encodeQueryComponent(text)}') as Map<String, dynamic>;
      final list = ((r['results'] as List?) ?? []).map((e) => Place.fromJson(e as Map<String, dynamic>)).toList();
      if (mounted) {
        setState(() {
          _results = list;
          _searched = true;
        });
      }
    } on ApiException catch (e) {
      if (mounted) toast(context, tr(e.message));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickOnMap() async {
    final place = await Navigator.of(context).push(MaterialPageRoute<Place>(builder: (_) => MapPickScreen(start: widget.near)));
    if (place != null && mounted) Navigator.of(context).pop(place);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr(widget.title))),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              controller: _query,
              autofocus: true,
              textInputAction: TextInputAction.search,
              decoration: fieldDeco(tr('Search area, street or landmark')),
              onChanged: _onChanged,
              onSubmitted: (_) => _search(),
            ),
          ),
          if (_busy) const LinearProgressIndicator(color: kYellow, backgroundColor: kLine),
          ListTile(
            leading: const Icon(Icons.map_outlined, color: kInk),
            title: Text(tr('Choose on map'), style: TextStyle(fontWeight: FontWeight.w600)),
            onTap: _pickOnMap,
          ),
          const Divider(height: 1),
          Expanded(
            child: _results.isEmpty && _popular.isNotEmpty && _query.text.trim().length < 3
                ? ListView(
                    children: [
                      Padding(
                        padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
                        child: Text(tr('Popular areas'), style: TextStyle(fontWeight: FontWeight.w700, color: kMute)),
                      ),
                      for (final a in _popular)
                        ListTile(
                          leading: const Icon(Icons.star_outline, color: kInk),
                          title: Text(tr(a.title), style: const TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: Text(tr(a.address.substring(a.title.length).replaceFirst(', ', ''))),
                          onTap: () => Navigator.of(context).pop(a),
                        ),
                    ],
                  )
                : _results.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        tr(_searched ? 'No places found. Try another name, or choose on the map.' : 'Type at least 3 letters to search.'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: kMute),
                      ),
                    ),
                  )
                : ListView.separated(
                    itemCount: _results.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (_, i) {
                      final p = _results[i];
                      return ListTile(
                        leading: const Icon(Icons.location_on_outlined),
                        title: Text(tr(p.title), style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text(tr(p.address), maxLines: 2, overflow: TextOverflow.ellipsis),
                        onTap: () => Navigator.of(context).pop(p),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

/// Drag the map under a fixed pin, then confirm.
class MapPickScreen extends StatefulWidget {
  final LatLng start;
  const MapPickScreen({super.key, required this.start});

  @override
  State<MapPickScreen> createState() => _MapPickScreenState();
}

class _MapPickScreenState extends State<MapPickScreen> {
  final MapController _map = MapController();
  bool _ready = false;
  bool _busy = false;

  Future<void> _confirm() async {
    if (!_ready) return;
    setState(() => _busy = true);
    final place = await placeFromPoint(_map.camera.center);
    if (mounted) Navigator.of(context).pop(place);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr('Move the map to the spot'))),
      body: Stack(
        children: [
          AppMap(controller: _map, center: widget.start, zoom: 16, onReady: () => _ready = true),
          // the pin's tip sits exactly on the centre of the map
          const Center(
            child: Padding(
              padding: EdgeInsets.only(bottom: 44),
              child: Icon(Icons.location_on, size: 44, color: kRed),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: ElevatedButton(onPressed: _busy ? null : _confirm, child: Text(tr(_busy ? 'Getting address...' : 'Confirm location'))),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
