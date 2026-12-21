import 'dart:convert';

import 'package:http/http.dart' as http;

final _placeCache = <String, String>{};

/// Nama kelurahan/desa dan kecamatan untuk koordinat tersimpan.
Future<String?> reversePlaceName(double latitude, double longitude) async {
  final key = '${latitude.toStringAsFixed(4)},${longitude.toStringAsFixed(4)}';
  final cached = _placeCache[key];
  if (cached != null) return cached;

  final uri = Uri.https('nominatim.openstreetmap.org', '/reverse', {
    'lat': latitude.toString(),
    'lon': longitude.toString(),
    'format': 'json',
    'addressdetails': '1',
    'accept-language': 'id',
  });
  try {
    final response = await http
        .get(
          uri,
          headers: const {
            'User-Agent': 'JAGARA/1.0 (com.example.jagara)',
            'Accept': 'application/json',
          },
        )
        .timeout(const Duration(seconds: 12));
    if (response.statusCode != 200) return null;
    final decoded = jsonDecode(response.body);
    if (decoded is! Map) return null;
    final address = decoded['address'];
    if (address is! Map) return null;
    final village = _first(address, const [
      'village',
      'suburb',
      'hamlet',
      'neighbourhood',
      'quarter',
    ]);
    final district = _first(address, const [
      'city_district',
      'district',
      'municipality',
      'county',
    ]);
    final parts = <String>[
      ?village,
      if (district != null && district != village) district,
    ];
    if (parts.isEmpty) return null;
    final label = parts.join(', ');
    _placeCache[key] = label;
    return label;
  } catch (_) {
    return null;
  }
}

String? _first(Map address, List<String> keys) {
  for (final key in keys) {
    final value = address[key]?.toString().trim();
    if (value != null && value.isNotEmpty) return value;
  }
  return null;
}
