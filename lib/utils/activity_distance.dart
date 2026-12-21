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
  double? _accuracyM;
  DateTime? _recordedAt;

  static double maxSpeedFor(String activityType) =>
      activityType == 'run' ? 6.5 : 3.2;

  void add({
    required double latitude,
    required double longitude,
    required double accuracyM,
    required DateTime recordedAt,
  }) {
    if (accuracyM > 25) return;
    final usableAccuracy = accuracyM <= 0 ? 12.0 : accuracyM;

    final previousLatitude = _latitude;
    final previousLongitude = _longitude;
    final previousAt = _recordedAt;
    if (previousLatitude == null ||
        previousLongitude == null ||
        previousAt == null) {
      _remember(latitude, longitude, usableAccuracy, recordedAt);
      return;
    }

    final delta = distanceBetween(
      previousLatitude,
      previousLongitude,
      latitude,
      longitude,
    );
    final seconds = recordedAt.difference(previousAt).inMilliseconds / 1000.0;
    final minStep = math.max(4.0, usableAccuracy * 0.8);

    if (delta < minStep) return;
    if (seconds <= 0 || delta / seconds > maxSpeedMps) {
      if (usableAccuracy <= (_accuracyM ?? usableAccuracy)) {
        _remember(latitude, longitude, usableAccuracy, recordedAt);
      }
      return;
    }

    distanceM += delta;
    _remember(latitude, longitude, usableAccuracy, recordedAt);
  }

  void _remember(
    double latitude,
    double longitude,
    double accuracyM,
    DateTime recordedAt,
  ) {
    _latitude = latitude;
    _longitude = longitude;
    _accuracyM = accuracyM;
    _recordedAt = recordedAt;
  }
}
