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
    return Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
    );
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
}

class LocationServiceException implements Exception {
  const LocationServiceException(this.message);
  final String message;
  @override
  String toString() => message;
}
