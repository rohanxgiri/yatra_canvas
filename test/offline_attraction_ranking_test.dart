import 'package:flutter_test/flutter_test.dart';
import 'package:yatra_canvas/models/place.dart';
import 'package:yatra_canvas/services/offline_attraction_ranking.dart';

Map<String, dynamic> attraction(
  String id,
  String name,
  String category, {
  int? duration = 45,
  List<String> aliases = const [],
  int? score,
  Map<String, List<Map<String, String>>>? hours,
}) => {
  'id': id,
  'name': name,
  'category': category,
  'recommended_visit_minutes': duration,
  'aliases': aliases,
  'travel_relevance_score': score,
  if (hours != null) ...{
    'hours_verification': 'VERIFIED',
    'opening_hours': hours,
  },
};

void main() {
  const ranking = OfflineAttractionRanking();
  const interests = {PlaceCategory.nature, PlaceCategory.heritage};

  test('mixed ranking diversifies and excludes canonical IDs and aliases', () {
    final candidates = [
      attraction(
        'a',
        'Fort Gate',
        'heritage',
        aliases: ['East Gate'],
        score: 100,
      ),
      attraction('b', 'East Gate', 'heritage', score: 89),
      attraction('c', 'Lake Garden', 'nature'),
      attraction('d', 'Temple Wall', 'heritage', score: 90),
      attraction('e', 'Old Palace', 'heritage', score: 80),
      attraction('f', 'Royal House', 'heritage', aliases: ['Old Museum']),
    ];
    final result = ranking.rank(
      candidates,
      interests: interests,
      excludedIds: {'e'},
      excludedPlaces: [
        {'name': 'Old Museum'},
      ],
    );
    expect(result.map((item) => item.place['id']), ['a', 'c', 'd']);
    expect(result[1].reason, contains('matches Nature'));
    expect(
      ranking.rank(candidates, interests: interests).first.place['id'],
      'a',
    );
  });

  test('verified closures and split hours constrain scheduled suggestions', () {
    const morning = {
      'monday': [
        {'open': '08:00', 'close': '10:00'},
      ],
    };
    const split = {
      'monday': [
        {'open': '11:30', 'close': '12:00'},
        {'open': '13:00', 'close': '14:00'},
      ],
    };
    final result = ranking.rank(
      [
        attraction('closed', 'Closed Hall', 'heritage', hours: {'monday': []}),
        attraction('early', 'Early Hall', 'heritage', hours: morning),
        attraction('fits', 'Open Hall', 'heritage', score: 90, hours: split),
        attraction('unknown', 'Open Park', 'nature', duration: 30),
        attraction('missing', 'Unknown Visit', 'nature', duration: null),
        attraction('long', 'Long Walk', 'nature', duration: 120),
      ],
      interests: interests,
      window: (weekday: 'monday', start: 690, end: 850),
      maxVisitMinutes: 75,
      totalVisitMinutes: 75,
    );
    expect(result.map((item) => item.place['id']), ['fits', 'unknown']);
    expect(result.first.reason, contains('verified opening window'));
    expect(result.last.reason, contains('hours unverified'));
  });

  test(
    'ranks 70 mixed candidates within visit budget without duplicate output',
    () {
      final candidates = [
        for (var index = 0; index < 70; index++)
          attraction(
            'place-$index',
            'Attraction $index',
            index.isEven ? 'nature' : 'heritage',
            score: index,
            duration: 20 + index % 5,
          ),
      ];
      final clock = Stopwatch()..start();
      for (var run = 0; run < 300; run++) {
        final ranked = ranking.rank(
          candidates,
          interests: interests,
          totalVisitMinutes: 100,
        );
        final ids = ranked.map((item) => item.place['id']).toSet();
        expect(ids, hasLength(ranked.length));
        expect(
          ranked.map((item) => item.place['category']).toSet(),
          hasLength(2),
        );
        expect(
          ranked.fold<int>(
            0,
            (sum, item) =>
                sum + (item.place['recommended_visit_minutes'] as int),
          ),
          lessThanOrEqualTo(100),
        );
      }
      // ignore: avoid_print
      print('PHASE7_RANK_FIXTURE_MS ${clock.elapsedMicroseconds / 300000}');
    },
  );
}
