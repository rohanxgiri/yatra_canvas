import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../models/optimized_route.dart';
import '../models/place.dart';
import 'city_pack_repository.dart';

const offlineAssistantEnabled = bool.fromEnvironment(
  'ENABLE_OFFLINE_ASSISTANT',
);

class OfflineTravelAnswer {
  const OfflineTravelAnswer(
    this.text, {
    this.source,
    this.reviewedOn,
    this.attribution,
  });

  final String text;
  final String? source;
  final String? reviewedOn;
  final String? attribution;
}

class OfflineTravelAssistant {
  OfflineTravelAssistant({CityPackRepository? packs})
    : packs = packs ?? CityPackRepository.shared;

  final CityPackRepository packs;
  static const maxQuestionLength = 240;

  static const _unavailable = OfflineTravelAnswer(
    'I don’t have verified information for that question in this city pack.',
  );
  static const _dynamic = OfflineTravelAnswer(
    'This city pack can’t confirm current conditions, schedules, or prices. '
    'Check with the venue or a current travel source before you go.',
  );
  static const _interests = {
    PlaceCategory.heritage: ['history', 'historic', 'heritage', 'architecture'],
    PlaceCategory.religious: ['religious', 'temple', 'temples', 'spiritual'],
    PlaceCategory.food: ['food', 'restaurants'],
    PlaceCategory.cafes: ['cafe', 'cafes', 'coffee'],
    PlaceCategory.markets: ['market', 'markets', 'shopping'],
    PlaceCategory.nature: ['nature', 'parks', 'gardens'],
    PlaceCategory.tourism: ['sightseeing', 'attractions'],
  };

  static final _timeSensitive = RegExp(
    r'\b(today|tomorrow|tonight|now|current|currently|live|weather|temperature|'
    r'forecast|traffic|distance|commute|flight|timetable|schedule|hours?|'
    r'tickets?|pricing|prices?|costs?|fee|fees|budget|available|availability|'
    r'open|closed|restrictions?|safe|unsafe)\b',
  );
  static final _explanation = RegExp(
    r'^(?:tell me about |what is special about |what can i see at |'
    r'why should i visit |why visit |what is |why is )',
  );
  static final _followUp = RegExp(
    r'^(?:tell me about (?:this place|it)|why (?:visit|should i visit) '
    r'(?:this place|it)|why is (?:this place|it) famous|'
    r'is it worth visiting|what can i expect to see|'
    r'what is special about (?:this place|it))$',
  );
  static final _interestQuestion = RegExp(
    r'^(?:(?:which|what) (?:places|attractions) (?:are best|are good|'
    r'are suitable|are recommended|are there|do you recommend) for |'
    r'(?:suggest|recommend|show me) (?:places |attractions )?(?:for )?|'
    r'(?:places|attractions) for )(.+)$',
  );

  Future<OfflineTravelAnswer> answer({
    required String cityId,
    required String question,
    String? placeId,
    Set<PlaceCategory> preferences = const {},
    OptimizedRoute? itinerary,
  }) async {
    if (question.length > maxQuestionLength) return _unavailable;
    final text = _normalize(question);
    if (text.isEmpty) return _unavailable;
    final city = await packs.city(cityId);
    if (city == null) return _unavailable;
    final cityName = city['name'] as String;
    if (_timeSensitive.hasMatch(text)) return _dynamic;
    final day = RegExp(
      r'^(?:what (?:can i visit|is planned|have i planned) on |summarize )day '
      r'(\d{1,2}|one|two|three|four|five|six|seven)$',
    ).firstMatch(text)?.group(1);
    if (day != null) {
      const numbers = ['one', 'two', 'three', 'four', 'five', 'six', 'seven'];
      return _dayAnswer(
        int.tryParse(day) ?? numbers.indexOf(day) + 1,
        itinerary,
      );
    }
    if (RegExp(
      r'^(?:what should i (?:carry|pack)(?: for (?:my|the|this) trip)?|packing advice)$',
    ).hasMatch(text)) {
      return const OfflineTravelAnswer(
        'For general packing, consider comfortable walking shoes, a reusable '
        'water bottle, sun protection, and a charger. Check the forecast and '
        'venue requirements before you pack.',
      );
    }

    final cityTerm = _normalize(cityName);
    final overview = {
      cityTerm,
      'tell me about $cityTerm',
      'what is special about $cityTerm',
      'what can i visit in $cityTerm',
      'what can i visit here',
      'what can i visit',
      'what are the top attractions',
    };
    if (overview.contains(text)) {
      return _suggest(cityId, cityName, const [
        PlaceCategory.heritage,
        PlaceCategory.religious,
        PlaceCategory.nature,
        PlaceCategory.tourism,
      ]);
    }
    if (RegExp(r'^which (?:attractions|places) match my interests$')
        .hasMatch(text)) {
      return preferences.isEmpty
          ? const OfflineTravelAnswer(
              'Tell me an interest, such as history, nature, or shopping.',
            )
          : _suggest(cityId, cityName, preferences.toList());
    }

    final interestText = _interestQuestion.firstMatch(text)?.group(1);
    if (interestText != null) {
      final categories = [
        for (final entry in _interests.entries)
          if (entry.value.contains(interestText)) entry.key,
      ];
      return categories.isEmpty
          ? _unavailable
          : _suggest(cityId, cityName, categories);
    }

    final comparison = RegExp(r'^compare (.+) (?:and|with|vs) (.+)$')
        .firstMatch(text);
    if (comparison != null) {
      final first = await _findPlace(cityId, cityTerm, comparison.group(1)!);
      final second = await _findPlace(cityId, cityTerm, comparison.group(2)!);
      if (first == null || second == null || first['id'] == second['id']) {
        return _unavailable;
      }
      return OfflineTravelAnswer(
        '${first['name']} is listed under ${_category(first)}. '
        '${second['name']} is listed under ${_category(second)}.',
      );
    }

    final place = placeId != null && _followUp.hasMatch(text)
        ? await packs.getPlace(cityId, placeId, includeRuntimeEnrichment: false)
        : await _findPlace(
            cityId,
            cityTerm,
            text
                .replaceFirst(_explanation, '')
                .replaceFirst(RegExp(r' famous(?: for)?$'), ''),
          );
    if (place == null) return _unavailable;
    return _explain(cityId, place);
  }

  Future<Map<String, dynamic>?> _findPlace(
    String cityId,
    String cityTerm,
    String term,
  ) async {
    String stripCity(String name) => name.endsWith(' $cityTerm')
        ? name.substring(0, name.length - cityTerm.length - 1)
        : name;
    final key = stripCity(term);
    if (key.isEmpty) return null;
    final candidates = await packs.getCityPlaces(
      cityId,
      query: key,
      limit: 20,
      includeRuntimeEnrichment: false,
    );
    final matching = candidates.where(
      (place) => [
        place['name'],
        place['name_en'],
        place['name_hi'],
        ...place['aliases'] as List,
      ].whereType<String>().any((name) => stripCity(_normalize(name)) == key),
    );
    return matching.length == 1 ? matching.single : null;
  }

  Future<OfflineTravelAnswer> _suggest(
    String cityId,
    String cityName,
    List<PlaceCategory> categories,
  ) async {
    final places = await packs.getCityPlaces(
      cityId,
      categories: categories.map((category) => category.apiValue).toList(),
      limit: 5,
      includeRuntimeEnrichment: false,
    );
    if (places.isEmpty) return _unavailable;
    return OfflineTravelAnswer(
      [
        'From the $cityName city pack',
        for (final place in places) '• ${place['name']} (${_category(place)})',
      ].join('\n'),
    );
  }

  Future<OfflineTravelAnswer> _explain(
    String cityId,
    Map<String, dynamic> place,
  ) async {
    final entry = (await packs.assistantSources(cityId))[place['id']];
    final description = place['description'];
    if (entry is Map &&
        description is String &&
        description.length >= 15 &&
        description.length <= 500 &&
        entry['source_url'] is String &&
        entry['reviewed_at'] is String &&
        entry['attribution'] is String &&
        entry['license'] is String &&
        entry['description_sha256'] ==
            sha256.convert(utf8.encode(description)).toString()) {
      final source = Uri.tryParse(entry['source_url'] as String);
      final date = DateTime.tryParse(entry['reviewed_at'] as String);
      if (source != null &&
          source.scheme == 'https' &&
          source.host.isNotEmpty &&
          source.userInfo.isEmpty &&
          date != null) {
        return OfflineTravelAnswer(
          description,
          source: source.toString(),
          reviewedOn: date.toUtc().toIso8601String().split('T').first,
          attribution: '${entry['attribution']} · ${entry['license']}',
        );
      }
    }
    return OfflineTravelAnswer(
      '${place['name']} is listed under ${_category(place)}. '
      'A reviewed description isn’t available in this city pack.',
    );
  }

  static OfflineTravelAnswer _dayAnswer(int day, OptimizedRoute? itinerary) {
    if (itinerary == null || day < 1 || day > itinerary.totalDays) {
      return const OfflineTravelAnswer(
        'Open a generated itinerary with that day to see its planned stops.',
      );
    }
    final stops =
        itinerary.places
            .where(
              (place) =>
                  place.dayNumber == day && !place.isSkipped && !place.isMissed,
            )
            .toList()
          ..sort((a, b) => a.visitOrder.compareTo(b.visitOrder));
    if (stops.isEmpty) {
      return OfflineTravelAnswer('Day $day has no scheduled stops.');
    }
    return OfflineTravelAnswer(
      [
        'From your itinerary for day $day',
        for (final stop in stops.take(8)) '• ${stop.name}',
        if (stops.length > 8) 'See the itinerary for the remaining stops.',
      ].join('\n'),
    );
  }

  static String _category(Map<String, dynamic> place) {
    final raw = place['category'];
    return PlaceCategory.values
            .where((category) => category.apiValue == raw)
            .firstOrNull
            ?.label ??
        'places to explore';
  }

  static String _normalize(String value) => value
      .toLowerCase()
      .replaceAll(RegExp(r'[^\p{L}\p{M}\p{N}]+', unicode: true), ' ')
      .trim();
}
