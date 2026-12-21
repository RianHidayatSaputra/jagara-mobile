import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import 'api_client.dart';

class LocationService {
  LocationService._();
  static final instance = LocationService._();
  final _api = ApiClient();

  Future<Position> currentPosition() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const LocationServiceException(
        'Aktifkan layanan lokasi perangkat.',
      );
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw const LocationServiceException(
        'Izin lokasi diperlukan untuk fitur ini.',
      );
    }

    Position? current;
    try {
      current = await Geolocator.getCurrentPosition(
        locationSettings: defaultTargetPlatform == TargetPlatform.android
            ? AndroidSettings(
                accuracy: LocationAccuracy.best,
                timeLimit: const Duration(seconds: 20),
              )
            : const LocationSettings(
                accuracy: LocationAccuracy.best,
                timeLimit: Duration(seconds: 20),
              ),
      );
    } on TimeoutException {
      current = null;
    }

    final last = await Geolocator.getLastKnownPosition();
    final chosen = _bestFix(current, last);
    if (chosen == null) {
      throw const LocationServiceException(
        'Lokasi akurat belum didapat. Coba lagi di tempat terbuka.',
      );
    }
    return chosen;
  }

  Future<Position> updateServer() async {
    final position = await currentPosition();
    await _api.post('/locations', {
      'latitude': position.latitude,
      'longitude': position.longitude,
      'accuracy_m': position.accuracy,
      'recorded_at': position.timestamp.toUtc().toIso8601String(),
    }, authenticated: true);
    return position;
  }

  Future<Map<String, dynamic>?> latest() async {
    final result = await _api.get('/locations/latest');
    return ApiClient.dataOf(result);
  }

  Position? _bestFix(Position? current, Position? last) {
    final candidates = <Position>[
      ?current,
      if (last != null && _isFresh(last)) last,
    ];
    if (candidates.isEmpty) return current ?? last;
    candidates.sort((a, b) => a.accuracy.compareTo(b.accuracy));
    return candidates.first;
  }

  bool _isFresh(Position position) {
    final age = DateTime.now().toUtc().difference(position.timestamp.toUtc());
    return age <= const Duration(minutes: 2);
  }
}

class LocationServiceException implements Exception {
  const LocationServiceException(this.message);
  final String message;
  @override
  String toString() => message;
}
