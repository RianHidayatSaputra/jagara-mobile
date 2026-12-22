import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:jagara/utils/activity_distance.dart';

double _meters(double lat1, double lon1, double lat2, double lon2) {
  final north = (lat2 - lat1) * 111320;
  final east = (lon2 - lon1) * 111320;
  return math.sqrt(north * north + east * east);
}

void main() {
  final start = DateTime.utc(2026, 12, 21, 8);

  ActivityDistanceTracker tracker() => ActivityDistanceTracker(
    maxSpeedMps: ActivityDistanceTracker.maxSpeedFor('walk'),
    distanceBetween: _meters,
  );

  test('standing still does not add a 2 meter GPS drift', () {
    final track = tracker();
    track.add(
      latitude: -6.98185,
      longitude: 110.42748,
      accuracyM: 6,
      recordedAt: start,
      speedMps: 0,
      speedAccuracyMps: 0.3,
    );
    track.add(
      latitude: -6.981868,
      longitude: 110.42748,
      accuracyM: 6,
      recordedAt: start.add(const Duration(seconds: 8)),
      speedMps: 0.1,
      speedAccuracyMps: 0.3,
    );
    expect(track.distanceM, 0);
  });

  test('a GPS offset that stays put is not counted as walking', () {
    final track = tracker();
    track.add(
      latitude: -6.98185,
      longitude: 110.42748,
      accuracyM: 5,
      recordedAt: start,
      speedMps: 0,
      speedAccuracyMps: 0.4,
    );
    track.add(
      latitude: -6.981823,
      longitude: 110.42748,
      accuracyM: 5,
      recordedAt: start.add(const Duration(seconds: 4)),
      speedMps: 0.1,
      speedAccuracyMps: 0.4,
    );
    track.add(
      latitude: -6.981823,
      longitude: 110.42748,
      accuracyM: 5,
      recordedAt: start.add(const Duration(seconds: 8)),
      speedMps: 0,
      speedAccuracyMps: 0.4,
    );
    expect(track.distanceM, 0);
  });

  test('a sudden 50 meter GPS jump is not counted', () {
    final track = tracker();
    track.add(
      latitude: -6.98185,
      longitude: 110.42748,
      accuracyM: 8,
      recordedAt: start,
    );
    track.add(
      latitude: -6.98140,
      longitude: 110.42748,
      accuracyM: 8,
      recordedAt: start.add(const Duration(seconds: 2)),
    );
    expect(track.distanceM, 0);
  });

  test('walking about 10 meters is counted close to 10 meters', () {
    final track = tracker();
    track.add(
      latitude: -6.98185,
      longitude: 110.42748,
      accuracyM: 5,
      recordedAt: start,
      speedMps: 0.2,
      speedAccuracyMps: 0.3,
    );
    track.add(
      latitude: -6.981805,
      longitude: 110.42748,
      accuracyM: 5,
      recordedAt: start.add(const Duration(seconds: 4)),
      speedMps: 1.2,
      speedAccuracyMps: 0.4,
    );
    track.add(
      latitude: -6.98176,
      longitude: 110.42748,
      accuracyM: 5,
      recordedAt: start.add(const Duration(seconds: 8)),
      speedMps: 1.2,
      speedAccuracyMps: 0.4,
    );
    expect(track.distanceM, greaterThan(8));
    expect(track.distanceM, lessThan(13));
  });

  test('a 10 meter walk still counts when GPS speed stays at zero', () {
    final track = tracker();
    const step = 0.000018;
    track.add(
      latitude: -6.98185,
      longitude: 110.42748,
      accuracyM: 5,
      recordedAt: start,
      speedMps: 0,
      speedAccuracyMps: 0.4,
    );
    for (var index = 1; index <= 5; index++) {
      track.add(
        latitude: -6.98185 + (step * index),
        longitude: 110.42748,
        accuracyM: 5,
        recordedAt: start.add(Duration(seconds: index * 2)),
        speedMps: 0,
        speedAccuracyMps: 0.4,
      );
    }
    expect(track.distanceM, greaterThan(8));
    expect(track.distanceM, lessThan(13));
  });
}
