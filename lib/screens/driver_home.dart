import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../services/activity_log.dart';
import '../services/auth_service.dart';
import '../services/bus_service.dart';
import '../theme.dart';
import '../widgets/school_brand_widgets.dart';
import '../widgets/bus_map.dart';

/// The bus driver's app: pick the bus, start the trip, and parents see the bus live. End the trip when done.
/// On the web the page must stay open while the trip runs.
class DriverHome extends StatefulWidget {
  const DriverHome({super.key});

  @override
  State<DriverHome> createState() => _DriverHomeState();
}

class _DriverHomeState extends State<DriverHome> {
  String get _schoolId => AuthService.profile?.schoolId ?? '';
  late final _buses = BusService.watchMine(_schoolId);
  StreamSubscription<Position>? _trip;
  String? _tripBus;
  final _locs = <String, Stream<BusLocation?>>{};
  String? _error;

  Future<void> _start(Bus b) async {
    setState(() => _error = null);
    final problem = await BusService.askPermission();
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    await _trip?.cancel();
    setState(() {
      _tripBus = b.id;
      _trip = BusService.startTrip(_schoolId, b.id, onError: (e) {
        if (mounted) setState(() => _error = 'Location could not be sent: $e');
      });
    });
    ActivityLog.log('Started bus trip', detail: b.number);
  }

  Future<void> _stop() async {
    final id = _tripBus;
    await _trip?.cancel();
    setState(() {
      _trip = null;
      _tripBus = null;
    });
    if (id != null) {
      try {
        await BusService.stopTrip(_schoolId, id);
      } catch (e) {
        if (mounted) setState(() => _error = 'Could not stop: $e');
      }
    }
  }

  @override
  void dispose() {
    final id = _tripBus;
    _trip?.cancel();
    if (id != null) BusService.stopTrip(_schoolId, id).catchError((_) {});
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final name = AuthService.profile?.name ?? '';
    return Scaffold(
      backgroundColor: AppColors.cream,
      body: SafeArea(
        child: StreamBuilder<List<Bus>>(
          stream: _buses,
          builder: (context, snap) => ListView(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 80),
            children: [
              Row(children: [
                const SizedBox(width: 44, height: 44, child: Center(child: SchoolLogoBox())),
                const SizedBox(width: 10),
                const Expanded(child: SchoolNameText(style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.teal))),
              ]),
              const SizedBox(height: 12),
              Text(name.isEmpty ? 'Bus driver' : 'Hello, $name',
                  style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: AppColors.navy)),
              const SizedBox(height: 4),
              const Text('Start the trip to share the bus location with parents. Keep this page open during the trip.',
                  style: TextStyle(color: AppColors.muted)),
              const SizedBox(height: 16),
              if (snap.hasError) Text('Could not load: ${AuthService.friendly(snap.error!)}'),
              if (!snap.hasData && !snap.hasError) const LinearProgressIndicator(minHeight: 2),
              if (snap.hasData && snap.data!.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('No bus is assigned to you yet. The school admin sets this under Buses.'),
                  ),
                ),
              if (_error != null)
                Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(_error!, style: const TextStyle(color: Colors.red))),
              for (final b in snap.data ?? const <Bus>[])
                Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          const Icon(Icons.directions_bus_rounded, color: AppColors.teal, size: 28),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text('${b.number}${b.route.isEmpty ? '' : ' · ${b.route}'}',
                                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.navy)),
                          ),
                          if (_tripBus == b.id)
                            FilledButton.icon(
                              style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
                              onPressed: _stop,
                              icon: const Icon(Icons.stop_rounded),
                              label: const Text('End trip'),
                            )
                          else
                            FilledButton.icon(
                              onPressed: _tripBus == null ? () => _start(b) : null,
                              icon: const Icon(Icons.play_arrow_rounded),
                              label: const Text('Start trip'),
                            ),
                        ]),
                        Text('${b.studentUids.length} students', style: const TextStyle(color: AppColors.muted)),
                        const SizedBox(height: 10),
                        StreamBuilder<BusLocation?>(
                          stream: _locs[b.id] ??= BusService.watchLocation(_schoolId, b.id),
                          builder: (context, l) {
                            final loc = l.data;
                            if (loc == null || !loc.lat.isFinite || (loc.lat == 0 && loc.lng == 0)) {
                              return Text(_tripBus == b.id ? 'Waiting for the first location…' : 'No location shared yet.',
                                  style: const TextStyle(color: AppColors.muted));
                            }
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${loc.active ? 'Sharing live' : 'Trip ended'} · last update ${agoText(loc.updatedAt)}',
                                    style: TextStyle(color: loc.active ? AppColors.teal : AppColors.muted, fontWeight: FontWeight.w600)),
                                const SizedBox(height: 8),
                                BusMap(location: loc, height: 260),
                              ],
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
