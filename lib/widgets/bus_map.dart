import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../services/bus_service.dart';
import '../theme.dart';

/// "just now", "3 min ago", "2 h ago".
String agoText(DateTime? t) {
  if (t == null) return 'never';
  final d = DateTime.now().difference(t);
  if (d.inSeconds < 60) return 'just now';
  if (d.inMinutes < 60) return '${d.inMinutes} min ago';
  if (d.inHours < 24) return '${d.inHours} h ago';
  return '${d.inDays} days ago';
}

/// A map centred on the bus, following it as it moves. OpenStreetMap tiles.
class BusMap extends StatefulWidget {
  const BusMap({super.key, required this.location, this.height = 320});
  final BusLocation location;
  final double height;

  @override
  State<BusMap> createState() => _BusMapState();
}

class _BusMapState extends State<BusMap> {
  final _map = MapController();
  bool _ready = false;

  LatLng get _at => LatLng(widget.location.lat, widget.location.lng);

  @override
  void didUpdateWidget(BusMap old) {
    super.didUpdateWidget(old);
    if (_ready && (old.location.lat != widget.location.lat || old.location.lng != widget.location.lng)) {
      _map.move(_at, _map.camera.zoom);
    }
  }

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: SizedBox(
          height: widget.height,
          child: FlutterMap(
            mapController: _map,
            options: MapOptions(initialCenter: _at, initialZoom: 15, onMapReady: () => _ready = true),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'school_app',
              ),
              MarkerLayer(markers: [
                Marker(
                  point: _at,
                  width: 44,
                  height: 44,
                  child: Container(
                    decoration: BoxDecoration(
                      color: widget.location.active ? AppColors.teal : Colors.grey,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 3),
                      boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 6)],
                    ),
                    child: const Icon(Icons.directions_bus_rounded, color: Colors.white, size: 22),
                  ),
                ),
              ]),
              SimpleAttributionLayer(builder: (_) => const Text('© OpenStreetMap contributors', style: TextStyle(fontSize: 11))),
            ],
          ),
        ),
      );
}
