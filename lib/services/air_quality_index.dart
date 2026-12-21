import 'dart:convert';

import 'package:http/http.dart' as http;

/// AccuWeather memakai skala yang dekat dengan indeks Eropa, bukan AQI AS.
Future<int?> fetchEuropeanAqi(double latitude, double longitude) async {
  final uri = Uri.https('air-quality-api.open-meteo.com', '/v1/air-quality', {
    'latitude': latitude.toString(),
    'longitude': longitude.toString(),
    'current': 'european_aqi',
    'timezone': 'Asia/Jakarta',
  });
  try {
    final response = await http.get(uri).timeout(const Duration(seconds: 12));
    if (response.statusCode != 200) return null;
    final decoded = jsonDecode(response.body);
    if (decoded is! Map) return null;
    final current = decoded['current'];
    if (current is! Map) return null;
    final value = current['european_aqi'];
    if (value is num) return value.round();
    return int.tryParse('$value');
  } catch (_) {
    return null;
  }
}

String formatCoordinate(dynamic value) {
  final number = value is num ? value.toDouble() : double.tryParse('$value');
  if (number == null) return '—';
  return number.toStringAsFixed(5);
}
