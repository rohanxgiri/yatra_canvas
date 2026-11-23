import 'package:flutter_test/flutter_test.dart';
import 'package:yatra_canvas/services/local_itinerary_planner.dart';

Map<String, dynamic> day(int number, String start) => {
  'id': 'day-$number',
  'day_number': number,
  'date': '2026-11-22',
  'start_time': start,
  'end_time': '18:00',
};

Map<String, dynamic> selection(
  double longitude, {
  bool tentativeHours = false,
}) => {
  'place_id': 'venue',
  'custom_order': 0,
  'place': {
    'id': 'venue',
    'name': 'Fixture',
    'latitude': 0.0,
    'longitude': longitude,
    'recommended_visit_minutes': 45,
    'hours_verification': 'UNVERIFIED',
    if (tentativeHours)
      'opening_hours': {
        'sunday': [
          {'open': '16:00', 'close': '17:00'},
        ],
      },
  },
};

Map<String, dynamic> fixture({
  required List<Map<String, dynamic>> days,
  List<Map<String, dynamic>> saved = const [],
  Map<String, dynamic>? route,
}) => {
  'trip': {
    'trip_id': 'fixture',
    'city': {'latitude': 0.0, 'longitude': 0.0},
  },
  'days': days,
  'saved': saved,
  'route': route,
};

void main() {
  test('offline travel does not overlap the reserved midday break', () {
    final plan = LocalItineraryPlanner.plan(
      fixture(days: [day(1, '12:20')], saved: [selection(.15), selection(.15)]),
    );
    final stop = (plan['optimized_places'] as List).single as Map;
    final arrival = LocalItineraryPlanner.minute(
      stop['planned_arrival_time'] as String,
      0,
    );
    expect(plan['breaks'], hasLength(1));
    expect(
      arrival,
      greaterThanOrEqualTo(810 + (stop['travel_time_minutes'] as int)),
    );
  });

  test('unverified opening hints do not delay offline visits', () {
    final plan = LocalItineraryPlanner.plan(
      fixture(
        days: [day(1, '09:00')],
        saved: [selection(0, tentativeHours: true)],
      ),
    );
    final stop = (plan['optimized_places'] as List).single as Map;
    expect(stop['planned_arrival_time'], '09:00');
    expect(stop['is_opening_hours_known'], isFalse);
  });

  test('partial replan preserves other breaks and omits missed pins', () {
    final originalBreak = {
      'day_number': 1,
      'start_time': '12:30',
      'end_time': '13:30',
    };
    final plan = LocalItineraryPlanner.plan(
      fixture(
        days: [day(1, '09:00'), day(2, '09:00')],
        saved: [selection(.01)],
        route: {
          'breaks': [originalBreak],
          'optimized_places': [
            {
              'place_id': 'venue',
              'day_number': 1,
              'visit_order': 1,
              'status': 'MISSED',
              'distance_from_previous': 1.5,
              'travel_time_minutes': 3,
            },
          ],
        },
      ),
      affectedDays: {2},
    );
    expect(plan['breaks'], [originalBreak]);
    expect((plan['optimized_places'] as List).single['status'], 'MISSED');
    expect(plan['route_geometry']['days'], isEmpty);
  });
}
