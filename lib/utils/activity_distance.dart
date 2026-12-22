import 'dart:math' as math;

typedef GeoDistance =
    double Function(
      double startLatitude,
      double startLongitude,
      double endLatitude,
      double endLongitude,
    );

/// Accumulates walked or run distance while ignoring GPS jitter and jumps.
class ActivityDistanceTracker {
  ActivityDistanceTracker({
    required this.maxSpeedMps,
    required this.distanceBetween,
  });

  final double maxSpeedMps;
  final GeoDistance distanceBetween;

  double distanceM = 0;
  double? _latitude;
  double? _longitude;
  double? _originLatitude;
  double? _originLongitude;
  double? _pendingLatitude;
  double? _pendingLongitude;
  DateTime? _recordedAt;
  bool _moving = false;

  static double maxSpeedFor(String activityType) =>
      activityType == 'run' ? 6.5 : 3.2;

  void add({
    required double latitude,
    required double longitude,
    required double accuracyM,
    required DateTime recordedAt,
    double speedMps = -1,
    double speedAccuracyMps = -1,
  }) {
    if (accuracyM > 40) return;
    final usableAccuracy = accuracyM <= 0 ? 8.0 : accuracyM;
    final noiseM = math.max(2.5, math.min(6.0, usableAccuracy * 0.45));
    final walkingBySpeed =
        speedMps >= 0.6 && (speedAccuracyMps <= 0 || speedAccuracyMps <= 2.5);

    if (_latitude == null || _recordedAt == null) {
      _originLatitude = latitude;
      _originLongitude = longitude;
      _remember(latitude, longitude, recordedAt);
      return;
    }

    final previousAt = _recordedAt!;
    final seconds = recordedAt.difference(previousAt).inMilliseconds / 1000.0;
    final delta = distanceBetween(
      _latitude!,
      _longitude!,
      latitude,
      longitude,
    );
    if (seconds <= 0) return;
    if (delta / seconds > maxSpeedMps) return;

    if (!_moving) {
      final fromOrigin = distanceBetween(
        _originLatitude!,
        _originLongitude!,
        latitude,
        longitude,
      );
      if (fromOrigin <= noiseM) {
        _pendingLatitude = null;
        _pendingLongitude = null;
        _remember(latitude, longitude, recordedAt);
        return;
      }

      final pendingLatitude = _pendingLatitude;
      final pendingLongitude = _pendingLongitude;
      if (pendingLatitude == null || pendingLongitude == null) {
        if (!walkingBySpeed) {
          _pendingLatitude = latitude;
          _pendingLongitude = longitude;
          _remember(latitude, longitude, recordedAt);
          return;
        }
      } else {
        final pendingFromOrigin = distanceBetween(
          _originLatitude!,
          _originLongitude!,
          pendingLatitude,
          pendingLongitude,
        );
        final continued = fromOrigin >= pendingFromOrigin + 1;
        if (!continued && !walkingBySpeed) {
          _remember(latitude, longitude, recordedAt);
          return;
        }
      }

      _moving = true;
      _pendingLatitude = null;
      _pendingLongitude = null;
      distanceM += fromOrigin;
      _remember(latitude, longitude, recordedAt);
      return;
    }

    final minStep = walkingBySpeed
        ? 1.0
        : math.max(1.2, math.min(2.5, usableAccuracy * 0.2));
    if (delta < minStep) return;

    distanceM += delta;
    _remember(latitude, longitude, recordedAt);
  }

  void _remember(double latitude, double longitude, DateTime recordedAt) {
    _latitude = latitude;
    _longitude = longitude;
    _recordedAt = recordedAt;
  }
}
