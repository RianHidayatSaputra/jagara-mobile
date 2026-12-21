import 'package:flutter_test/flutter_test.dart';
import 'package:jagara/utils/earthquake_area.dart';

void main() {
  test('quake near the saved location is in the user area', () {
    final event = {'latitude': -6.20, 'longitude': 106.82, 'magnitude': 5.0};
    final location = {'latitude': -6.21, 'longitude': 106.83};
    expect(isEarthquakeInUserArea(event, location), isTrue);
  });

  test('national quake far from the user is outside the area', () {
    final event = {'latitude': 2.0, 'longitude': 128.0, 'magnitude': 5.2};
    final location = {'latitude': -6.21, 'longitude': 106.83};
    expect(isEarthquakeInUserArea(event, location), isFalse);
  });

  test('missing location keeps confirmation hidden', () {
    final event = {'latitude': -6.20, 'longitude': 106.82, 'magnitude': 6.1};
    expect(isEarthquakeInUserArea(event, null), isFalse);
  });
}
