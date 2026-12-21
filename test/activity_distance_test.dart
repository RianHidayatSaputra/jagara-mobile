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

  test('standing still does not add GPS jitter as distance', () {
    final track = tracker();
    track.add(
      latitude: -6.98185,
      longitude: 110.42748,
      accuracyM: 12,
      recordedAt: start,
    );
    track.add(
      latitude: -6.98190,
      longitude: 110.42752,
      accuracyM: 12,
      recordedAt: start.add(const Duration(seconds: 8)),
    );
    track.add(
      latitude: -6.98180,
      longitude: 110.42744,
      accuracyM: 11,
      recordedAt: start.add(const Duration(seconds: 16)),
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

  test('a real walk adds the moved distance', () {
    final track = tracker();
    track.add(
      latitude: -6.98185,
      longitude: 110.42748,
      accuracyM: 6,
      recordedAt: start,
    );
    track.add(
      latitude: -6.98170,
      longitude: 110.42748,
      accuracyM: 6,
      recordedAt: start.add(const Duration(seconds: 12)),
    );
    expect(track.distanceM, greaterThan(14));
    expect(track.distanceM, lessThan(20));
  });
}
