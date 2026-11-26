import '../models/place.dart';
import 'city_pack_repository.dart';

String normalizePackName(String value) => value
    .toLowerCase()
    .replaceAll(RegExp(r'[^\p{L}\p{M}\p{N}]+', unicode: true), ' ')
    .trim();

Iterable<String> packNames(Map<String, dynamic> place) => [
  place['name'],
  place['name_en'],
  place['name_hi'],
  ...(place['aliases'] as List? ?? const []),
].whereType<String>().map(normalizePackName).where((name) => name.isNotEmpty);

typedef VisitWindow = ({String weekday, int start, int end});
typedef PackCoordinate = ({double latitude, double longitude});

PackCoordinate? packCoordinate(Map<String, dynamic> place) {
  final lat = place['latitude'];
  final lon = place['longitude'];
  if (lat is! num ||
      lon is! num ||
      !lat.isFinite ||
      !lon.isFinite ||
      lat.abs() > 90 ||
      lon.abs() > 180) {
    return null;
  }
  return (latitude: lat.toDouble(), longitude: lon.toDouble());
}

class OfflineAttractionRanking {
  const OfflineAttractionRanking({
    this.interestWeight = 30,
    this.diversityWeight = 18,
    this.qualityWeight = 8,
    this.proximityWeight = 5,
  });

  final double interestWeight;
  final double diversityWeight;
  final double qualityWeight;
  final double proximityWeight;

  List<({Map<String, dynamic> place, String reason})> rank(
    Iterable<Map<String, dynamic>> places, {
    required Set<PlaceCategory> interests,
    Set<String> excludedIds = const {},
    Iterable<Map<String, dynamic>> excludedPlaces = const [],
    int? maxVisitMinutes,
    int? totalVisitMinutes,
    VisitWindow? window,
    PackCoordinate? anchor,
  }) {
    final categories = interests.map((interest) => interest.apiValue).toSet();
    final seenIds = {...excludedIds};
    final seenNames = <String>{
      for (final place in excludedPlaces) ...packNames(place),
    };
    final counts = <String, int>{};
    final candidates =
        <
          ({
            Map<String, dynamic> place,
            Set<String> names,
            String category,
            int? minutes,
            double score,
            String reason,
          })
        >[];
    for (final place in places) {
      final id = place['id'];
      final category = place['category'];
      final name = place['name'];
      if (id is! String ||
          seenIds.contains(id) ||
          category is! String ||
          name is! String ||
          name.trim().isEmpty ||
          const {
            'station',
            'airport',
            'aerodrome',
          }.contains(place['subcategory'])) {
        continue;
      }
      final duration = place['recommended_visit_minutes'];
      final minutes = duration is int && duration > 0 ? duration : null;
      if (maxVisitMinutes != null &&
          (minutes == null ||
              minutes > maxVisitMinutes ||
              normalizePackName(name).contains('airport'))) {
        continue;
      }
      if (window != null &&
          (minutes == null || !_fitsWindow(place, window, minutes))) {
        continue;
      }
      final names = packNames(place).toSet();
      if (names.any(seenNames.contains)) continue;
      final matches = categories.contains(category);
      final quality = place['travel_relevance_score'];
      final coordinate = packCoordinate(place);
      final distance = anchor == null || coordinate == null
          ? null
          : CityPackRepository.distanceMeters(
              anchor.latitude,
              anchor.longitude,
              coordinate.latitude,
              coordinate.longitude,
            );
      final label = PlaceCategory.values
          .where((item) => item.apiValue == category)
          .firstOrNull
          ?.label;
      candidates.add((
        place: place,
        names: names,
        category: category,
        minutes: minutes,
        score:
            (matches ? interestWeight : 0) +
            (quality is num && quality.isFinite
                ? qualityWeight * quality.clamp(0, 100) / 100
                : 0) +
            (distance == null ? 0 : proximityWeight / (1 + distance / 1500)),
        reason: [
          if (label != null) matches ? 'matches $label' : 'listed under $label',
          if (window != null && place['hours_verification'] == 'VERIFIED')
            'fits a verified opening window'
          else if (window != null)
            'hours unverified',
          if (distance != null && distance <= 1500)
            'near the reference place by coordinates',
        ].join(' · '),
      ));
    }
    final result = <({Map<String, dynamic> place, String reason})>[];
    var remaining = totalVisitMinutes;
    while (result.length < 5) {
      candidates.removeWhere(
        (item) =>
            seenIds.contains(item.place['id']) ||
            item.names.any(seenNames.contains) ||
            (remaining != null &&
                (item.minutes == null || item.minutes! > remaining)),
      );
      if (candidates.isEmpty) break;
      double score(int index) {
        final item = candidates[index];
        return item.score +
            diversityWeight / (1 + (counts[item.category] ?? 0));
      }

      var best = 0;
      for (var index = 1; index < candidates.length; index++) {
        final comparison = score(index).compareTo(score(best));
        if (comparison > 0) best = index;
      }
      final item = candidates.removeAt(best);
      seenIds.add(item.place['id'] as String);
      seenNames.addAll(item.names);
      counts.update(item.category, (count) => count + 1, ifAbsent: () => 1);
      if (remaining != null) remaining -= item.minutes!;
      result.add((place: item.place, reason: item.reason));
    }
    return result;
  }

  static bool _fitsWindow(
    Map<String, dynamic> place,
    VisitWindow window,
    int minutes,
  ) {
    if (window.end - window.start < minutes) return false;
    if (place['hours_verification'] != 'VERIFIED') return true;
    final schedule = place['opening_hours'];
    if (schedule is! Map || !schedule.containsKey(window.weekday)) return false;
    final intervals = schedule[window.weekday];
    if (intervals is! List) return false;
    return intervals.whereType<Map>().any((interval) {
      final start = minuteOfDay(interval['open']);
      final end = minuteOfDay(interval['close']);
      if (start == null || end == null) return false;
      final availableFrom = start > window.start ? start : window.start;
      final availableUntil = end < window.end ? end : window.end;
      return availableUntil - availableFrom >= minutes;
    });
  }
}

int? minuteOfDay(Object? value) {
  if (value is! String) return null;
  final match = RegExp(r'^(\d{1,2}):(\d{2})(?::\d{2})?$').firstMatch(value);
  if (match == null) return null;
  final hour = int.parse(match[1]!);
  final minute = int.parse(match[2]!);
  return hour < 24 && minute < 60 || hour == 24 && minute == 0
      ? hour * 60 + minute
      : null;
}
