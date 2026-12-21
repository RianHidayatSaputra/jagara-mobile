import 'dart:math' as math;

/// Same proximity rules as the JAGARA API location matcher.
bool isEarthquakeInUserArea(
  Map<String, dynamic>? event,
  Map<String, dynamic>? location,
) {
  if (event == null || location == null) return false;
  final eventLat = _number(event['latitude'] ?? event['lat']);
  final eventLng = _number(event['longitude'] ?? event['lng'] ?? event['lon']);
  final userLat = _number(location['latitude'] ?? location['lat']);
  final userLng = _number(
    location['longitude'] ?? location['lng'] ?? location['lon'],
  );
  final magnitude = _number(event['magnitude']) ?? 0;
  if (eventLat == null ||
      eventLng == null ||
      userLat == null ||
      userLng == null) {
    return false;
  }
  return distanceKm(eventLat, eventLng, userLat, userLng) <=
      radiusForMagnitude(magnitude);
}

double radiusForMagnitude(double magnitude) {
  const base = 200.0;
  if (magnitude >= 7) return math.max(base, 500);
  if (magnitude >= 6) return math.max(base, 400);
  if (magnitude >= 5) return math.max(base, 300);
  if (magnitude >= 4) return math.max(base * 0.75, 150);
  return math.max(base * 0.5, 100);
}

double distanceKm(double lat1, double lon1, double lat2, double lon2) {
  const earthRadiusKm = 6371.0;
  final dLat = _radians(lat2 - lat1);
  final dLon = _radians(lon2 - lon1);
  final a =
      math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(_radians(lat1)) *
          math.cos(_radians(lat2)) *
          math.sin(dLon / 2) *
          math.sin(dLon / 2);
  return 2 * earthRadiusKm * math.atan2(math.sqrt(a), math.sqrt(1 - a));
}

double _radians(double degrees) => degrees * math.pi / 180;

double? _number(dynamic value) {
  if (value is num) return value.toDouble();
  return double.tryParse('$value');
}
