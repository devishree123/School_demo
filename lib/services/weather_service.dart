import 'dart:convert';

import 'package:http/http.dart' as http;

import 'auth_service.dart';

/// Current weather at a school, from Open-Meteo (no key needed). Only the school's city name and its
/// map position are sent; nothing about the user.
class Weather {
  const Weather({required this.city, required this.tempC, required this.code, required this.isDay});
  final String city;
  final double tempC;

  /// WMO weather code.
  final int code;
  final bool isDay;

  String get text => switch (code) {
        0 => isDay ? 'Sunny' : 'Clear',
        1 || 2 => 'Partly cloudy',
        3 => 'Cloudy',
        45 || 48 => 'Foggy',
        51 || 53 || 55 || 56 || 57 => 'Drizzle',
        61 || 63 || 66 || 80 || 81 => 'Rain',
        65 || 67 || 82 => 'Heavy rain',
        71 || 73 || 75 || 77 || 85 || 86 => 'Snow',
        95 || 96 || 99 => 'Thunderstorm',
        _ => 'Weather',
      };
}

class WeatherService {
  static final _cache = <String, (DateTime, Weather)>{};
  static final _places = <String, (double, double)?>{};

  /// The city saved on schools/{schoolId} (set by the owner), or '' if none.
  static Future<String> schoolCity(String schoolId) async {
    final d = (await AuthService.db.collection('schools').doc(schoolId).get()).data();
    return '${d?['city'] ?? ''}'.trim();
  }

  static Future<(double, double)?> _place(String city) async {
    if (_places.containsKey(city)) return _places[city];
    final uri = Uri.https('geocoding-api.open-meteo.com', '/v1/search', {'name': city, 'count': '10', 'countryCode': 'IN'});
    final res = await http.get(uri).timeout(const Duration(seconds: 10));
    if (res.statusCode != 200) throw Exception('Weather place lookup failed (${res.statusCode})');
    final results = ((jsonDecode(res.body) as Map<String, dynamic>)['results'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    // Prefer a town or city over other places with the same name.
    final best = results.where((r) => '${r['feature_code'] ?? ''}'.startsWith('PPL')).firstOrNull ?? results.firstOrNull;
    final place = best == null ? null : ((best['latitude'] as num).toDouble(), (best['longitude'] as num).toDouble());
    return _places[city] = place;
  }

  /// Current weather for [city]; null if the city cannot be found. Kept for 30 minutes.
  static Future<Weather?> current(String city) async {
    if (city.isEmpty) return null;
    final hit = _cache[city];
    if (hit != null && DateTime.now().difference(hit.$1).inMinutes < 30) return hit.$2;
    final place = await _place(city);
    if (place == null) return null;
    final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {
      'latitude': '${place.$1}',
      'longitude': '${place.$2}',
      'current': 'temperature_2m,weather_code,is_day',
    });
    final res = await http.get(uri).timeout(const Duration(seconds: 10));
    if (res.statusCode != 200) throw Exception('Weather lookup failed (${res.statusCode})');
    final c = (jsonDecode(res.body) as Map<String, dynamic>)['current'] as Map<String, dynamic>;
    final w = Weather(
      city: city,
      tempC: (c['temperature_2m'] as num).toDouble(),
      code: (c['weather_code'] as num).toInt(),
      isDay: c['is_day'] == 1,
    );
    _cache[city] = (DateTime.now(), w);
    return w;
  }
}
