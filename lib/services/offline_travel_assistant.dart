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
  static const _sightseeing = [
    PlaceCategory.heritage,
    PlaceCategory.religious,
    PlaceCategory.nature,
    PlaceCategory.tourism,
  ];
  static const _placeFields = {
    'historical_significance': 'history',
    'cultural_significance': 'cultural significance',
    'architectural_significance': 'architecture',
    'tourist_interests': 'tourist interests',
    'detailed_description': 'more details',
    'accessibility': 'accessibility',
    'facilities': 'facilities',
    'why_visit': 'visit highlights',
    'family_guidance': 'family guidance',
    'visitor_guidance': 'visitor guidance',
  };
  static const _editorialLabels = {
    'why_visit': 'Reviewed visit highlight',
    'family_guidance': 'Reviewed family guidance',
    'visitor_guidance': 'Reviewed visitor guidance',
    'tourist_interests': 'Reviewed tourist interests',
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
    r'what is special about (?:this place|it)|'
    r'what makes (?:this place|it) special)$',
  );
  static final _interestQuestion = RegExp(
    r'^(?:(?:which|what) (?:places|attractions) (?:are best|are good|'
    r'are suitable|are recommended|are there|do you recommend) for |'
    r'(?:which|what) (?:places|attractions) suit |'
    r'(?:suggest|recommend|show me) (?:places |attractions )?(?:for )?|'
    r'(?:places|attractions) for )(.+)$',
  );
  static final _detailQuestions = <String, RegExp>{
    'historical_significance': RegExp(
      r'^(?:what is the history of|tell me (?:about )?the history of|'
      r'what is the historical significance of) (.+)$',
    ),
    'cultural_significance': RegExp(
      r'^what is the cultural significance of (.+)$',
    ),
    'architectural_significance': RegExp(
      r'^(?:what is the architectural significance of|tell me about the architecture of) (.+)$',
    ),
    'tourist_interests': RegExp(
      r'^(?:what interests does (.+?) suit|tourist interests for (.+))$',
    ),
    'detailed_description': RegExp(
      r'^(?:what verified details are recorded for|tell me more about) (.+)$',
    ),
    'why_visit': RegExp(
      r'^(?:(?:why should i visit|why visit|what can i see at|'
      r'what can i expect to see at) (.+)|why should i add (.+?) to my itinerary)$',
    ),
    'family_guidance': RegExp(
      r'^(?:family guidance for (.+)|is (.+?) suitable for families)$',
    ),
    'visitor_guidance': RegExp(r'^what should i know before visiting (.+)$'),
    'facilities': RegExp(
      r'^(?:what facilities are there at|facilities at) (.+)$',
    ),
    'accessibility': RegExp(
      r'^(?:accessibility at (.+)|is (.+?) (?:wheelchair )?accessible)$',
    ),
  };
  static const _contextDetails = {
    'what is the history here': 'historical_significance',
    'why is this place famous': 'fame',
    'is it worth visiting': 'why_visit',
    'what can i expect to see': 'why_visit',
    'what can i see here': 'why_visit',
    'what makes this attraction different': 'architectural_significance',
    'what is the architectural significance here': 'architectural_significance',
    'what interests does this place suit': 'tourist_interests',
    'why should i add this place to my itinerary': 'why_visit',
    'what facilities are here': 'facilities',
    'is it wheelchair accessible': 'accessibility',
    'is this place wheelchair accessible': 'accessibility',
  };

  Future<OfflineTravelAnswer> answer({
    required String cityId,
    required String question,
    String? placeId,
    Set<PlaceCategory> preferences = const {},
    OptimizedRoute? itinerary,
  }) async {
    if (question.length > maxQuestionLength) return _unavailable;
    final text = _normalize(question)
        .replaceFirst(RegExp(r'^(?:please |(?:can|could|would) you )'), '')
        .replaceFirst(RegExp(r' please$'), '');
    if (text.isEmpty) return _unavailable;
    final city = await packs.city(cityId);
    if (city == null) return _unavailable;
    final cityName = city['name'] as String;
    final cityTerm = _normalize(cityName);
    final similarToFocusedPlace = const {
      'what other similar places are available',
      'what other places are like this',
    }.contains(text);
    if ({
      'what types of attractions are available',
      'what types of attractions are available here',
      'what types of attractions are available in $cityTerm',
      'what kinds of places can i explore',
    }.contains(text)) {
      final available = await packs.cityPlaceCategories(cityId);
      final labels = PlaceCategory.values
          .where((item) => available.contains(item.apiValue))
          .map((item) => item.label)
          .join(', ');
      return labels.isEmpty
          ? _unavailable
          : OfflineTravelAnswer(
              'Categories in the $cityName city pack\n$labels',
            );
    }
    if (!similarToFocusedPlace && _timeSensitive.hasMatch(text)) {
      return _dynamic;
    }
    final itineraryEntry = RegExp(r'^why was (.+?) added to my itinerary$')
        .firstMatch(text)
        ?.group(1);
    if (itineraryEntry != null) {
      final stops = _orderedStops(itinerary);
      if (stops.isEmpty) {
        return const OfflineTravelAnswer(
          'Open a generated itinerary to check its stops.',
        );
      }
      if (const {
        'this place',
        'this attraction',
        'it',
      }.contains(itineraryEntry)) {
        return _itineraryReason(stops.where((stop) => stop.placeId == placeId));
      }
      final direct = stops
          .where((stop) => _normalize(stop.name) == itineraryEntry)
          .toList();
      if (direct.isNotEmpty) return _itineraryReason(direct);
      final place = await _findPlace(cityId, cityTerm, itineraryEntry);
      return _itineraryReason(
        stops.where((stop) => stop.placeId == place?['id']),
      );
    }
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
    if (const {
      'what are the highlights of my itinerary',
      'summarize my itinerary',
      'itinerary highlights',
      'which attractions are already on my itinerary',
      'what have i already planned',
    }.contains(text)) {
      final stops = _orderedStops(itinerary);
      if (stops.isEmpty) {
        return const OfflineTravelAnswer(
          'Open a generated itinerary to see its planned highlights.',
        );
      }
      return OfflineTravelAnswer(
        [
          'From your itinerary',
          for (final stop in stops.take(8))
            '• Day ${stop.dayNumber}: ${stop.name}',
          if (stops.length > 8) 'See the itinerary for the remaining stops.',
        ].join('\n'),
      );
    }
    if (RegExp(
      r'^(?:what should i (?:carry|pack)(?: for (?:my|the|this|a) trip)?|packing advice)$',
    ).hasMatch(text)) {
      return const OfflineTravelAnswer(
        'For general packing, consider comfortable walking shoes, a reusable '
        'water bottle, sun protection, and a charger. Check the forecast and '
        'venue requirements before you pack.',
      );
    }

    final missingFor = RegExp(
      r'^what information is (?:missing|unavailable offline)(?: (?:about|for) (.+))?$',
    ).firstMatch(text);
    if (missingFor != null) {
      final name = missingFor.group(1);
      final place = name == null || const {'this place', 'it'}.contains(name)
          ? (placeId == null
                ? null
                : await packs.getPlace(
                    cityId,
                    placeId,
                    includeRuntimeEnrichment: false,
                  ))
          : await _findPlace(cityId, cityTerm, name);
      if (place == null) return _unavailable;
      final missing = <String>[
        if ((await _explain(cityId, place)).source == null) 'description',
        for (final field in _placeFields.entries)
          if (await _reviewedField(cityId, place, field.key) == null)
            field.value,
      ];
      return OfflineTravelAnswer(
        missing.isEmpty
            ? 'This city pack has reviewed information for all supported place details.'
            : 'Reviewed details missing for ${place['name']}\n'
                  '${missing.map((label) => '• $label').join('\n')}',
      );
    }
    final historical = RegExp(
      r'^is (.+?) (?:a historical|an historic|a historic) attraction$',
    ).firstMatch(text)?.group(1);
    if (historical != null) {
      final focused = const {'this', 'this place', 'it'}.contains(historical);
      final place = focused
          ? (placeId == null
                ? null
                : await packs.getPlace(
                    cityId,
                    placeId,
                    includeRuntimeEnrichment: false,
                  ))
          : await _findPlace(cityId, cityTerm, historical);
      return place == null
          ? _unavailable
          : OfflineTravelAnswer(
              '${place['name']} is listed under ${_category(place)} in this city pack.',
            );
    }
    final contextField = _contextDetails[text];
    if (contextField != null && placeId != null) {
      final place = await packs.getPlace(
        cityId,
        placeId,
        includeRuntimeEnrichment: false,
      );
      if (place == null) return _unavailable;
      return _explainField(cityId, place, contextField);
    }
    for (final question in _detailQuestions.entries) {
      final match = question.value.firstMatch(text);
      final name =
          match?.group(1) ??
          (match != null && match.groupCount > 1 ? match.group(2) : null);
      if (name == null) continue;
      if (placeId != null && const {'this place', 'it'}.contains(name)) {
        final place = await packs.getPlace(
          cityId,
          placeId,
          includeRuntimeEnrichment: false,
        );
        if (place == null) return _unavailable;
        return _explainField(cityId, place, question.key);
      }
      if (name == cityTerm) break;
      final place = await _findPlace(cityId, cityTerm, name);
      if (place == null) return _unavailable;
      return _explainField(cityId, place, question.key);
    }
    final overview = {
      cityTerm,
      'tell me about $cityTerm',
      'what is special about $cityTerm',
      'what makes $cityTerm special',
      'why should i visit $cityTerm',
      'why visit $cityTerm',
      'what can i visit in $cityTerm',
      'what should i visit in $cityTerm',
      'what can i explore in $cityTerm',
      'what can i explore here',
      'what is $cityTerm famous for',
      'what is this city famous for',
      'what are the major attractions in $cityTerm',
      'what are its major attractions',
      'what are the major attractions',
      'what can i see at $cityTerm',
      'what can i visit here',
      'what can i visit',
      'what are the top attractions',
    };
    if (overview.contains(text)) {
      return _suggest(cityId, cityName, _sightseeing);
    }
    if (RegExp(
          r'^what (?:can|could|should) i (?:cover|see|visit|do) '
          r'(?:in|with) half (?:a )?day(?: in (.+))?$',
        ).firstMatch(text)
        case final halfDay?) {
      if (halfDay.group(1) != null && halfDay.group(1) != cityTerm) {
        return _unavailable;
      }
      return _suggest(
        cityId,
        cityName,
        preferences.isEmpty ? _sightseeing : preferences.toList(),
        maxVisitMinutes: 180,
        totalVisitMinutes: 180,
        excludeIds: _orderedStops(itinerary)
            .map((stop) => stop.placeId)
            .toSet(),
      );
    }
    if (const {
      'what can i visit on a short trip',
      'what can i do on a short visit',
      'what can i see on a short visit',
    }.contains(text)) {
      return _suggest(cityId, cityName, _sightseeing, maxVisitMinutes: 60);
    }
    final recommendation = RegExp(r'^why (?:was|is) (.+?) recommended$')
        .firstMatch(text)
        ?.group(1);
    if (recommendation != null) {
      final focused = const {
        'this place',
        'this attraction',
        'it',
      }.contains(recommendation);
      final place = focused
          ? (placeId == null
                ? null
                : await packs.getPlace(
                    cityId,
                    placeId,
                    includeRuntimeEnrichment: false,
                  ))
          : await _findPlace(cityId, cityTerm, recommendation);
      if (place == null) return _unavailable;
      final interest = await _reviewedField(cityId, place, 'tourist_interests');
      if (interest != null) return interest;
      final category = _category(place);
      final matches = preferences.any(
        (item) => item.apiValue == place['category'],
      );
      return OfflineTravelAnswer(
        '${place['name']} is listed under $category in this city pack. '
        '${matches ? 'That category matches one of your selected interests.' : 'The original recommendation reason isn’t recorded offline.'}',
      );
    }
    final interestMatch = RegExp(
      r'^which (?:attractions|places) match my interests( (?:on|for) a short (?:trip|visit))?$',
    ).firstMatch(text);
    if (interestMatch != null) {
      return preferences.isEmpty
          ? const OfflineTravelAnswer(
              'Tell me an interest, such as history, nature, or shopping.',
            )
          : _suggest(
              cityId,
              cityName,
              preferences.toList(),
              maxVisitMinutes: interestMatch.group(1) == null ? null : 60,
              excludeIds: {
                if (itinerary != null)
                  for (final stop in itinerary.places)
                    if (!stop.isSkipped && !stop.isMissed) stop.placeId,
              },
            );
    }

    final interestText = _interestQuestion.firstMatch(text)?.group(1);
    if (interestText != null) {
      final interest = interestText.replaceFirst(
        RegExp(r' (?:lovers|fans)$'),
        '',
      );
      final categories = [
        for (final entry in _interests.entries)
          if (entry.value.contains(interest)) entry.key,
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
      return _compare(first, second);
    }
    if (text == 'which two attractions should i compare') {
      final places = await packs.getCityPlaces(
        cityId,
        categories: _sightseeing.map((item) => item.apiValue).toList(),
        limit: 25,
        includeRuntimeEnrichment: false,
      );
      final first = places.firstOrNull;
      if (first == null) return _unavailable;
      final alternatives = places
          .skip(1)
          .where(
            (place) =>
                _normalize(place['name'] as String) !=
                _normalize(first['name'] as String),
          );
      final second =
          alternatives
              .where((place) => place['category'] != first['category'])
              .firstOrNull ??
          alternatives.firstOrNull;
      return second == null ? _unavailable : _compare(first, second);
    }

    final similar = RegExp(
      r'^(?:which )?(?:places|attractions)(?: are)? similar to (.+)$',
    ).firstMatch(text)?.group(1);
    if (similar != null || (similarToFocusedPlace && placeId != null)) {
      final place = similar != null
          ? await _findPlace(cityId, cityTerm, similar)
          : await packs.getPlace(
              cityId,
              placeId!,
              includeRuntimeEnrichment: false,
            );
      if (place == null) return _unavailable;
      final category = PlaceCategory.values
          .where((item) => item.apiValue == place['category'])
          .firstOrNull;
      if (category == null) return _unavailable;
      return _suggest(
        cityId,
        cityName,
        [category],
        excludeIds: {place['id'] as String},
      );
    }

    final special = RegExp(r'^what makes (.+) special$')
        .firstMatch(text)
        ?.group(1);
    final famous = RegExp(r'^why is (.+) famous$').firstMatch(text)?.group(1);
    final place = placeId != null && _followUp.hasMatch(text)
        ? await packs.getPlace(cityId, placeId, includeRuntimeEnrichment: false)
        : await _findPlace(
            cityId,
            cityTerm,
            special ??
                famous ??
                text
                    .replaceFirst(_explanation, '')
                    .replaceFirst(RegExp(r' famous(?: for)?$'), ''),
          );
    if (place == null) return _unavailable;
    if (famous != null) return _explainField(cityId, place, 'fame');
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
    const pageSize = 20;
    Map<String, dynamic>? match;
    for (var offset = 0; offset < 100; offset += pageSize) {
      final candidates = await packs.getCityPlaces(
        cityId,
        query: key,
        limit: pageSize,
        offset: offset,
        includeRuntimeEnrichment: false,
      );
      for (final candidate in candidates) {
        final names = [
          candidate['name'],
          candidate['name_en'],
          candidate['name_hi'],
          ...candidate['aliases'] as List,
        ].whereType<String>();
        if (names.any((name) => stripCity(_normalize(name)) == key)) {
          if (match != null) return null;
          match = candidate;
        }
      }
      if (candidates.length < pageSize) return match;
    }
    return null;
  }

  Future<OfflineTravelAnswer> _suggest(
    String cityId,
    String cityName,
    List<PlaceCategory> categories, {
    Set<String> excludeIds = const {},
    int? maxVisitMinutes,
    int? totalVisitMinutes,
  }) async {
    final places = await packs.getCityPlaces(
      cityId,
      categories: categories.map((category) => category.apiValue).toList(),
      limit: maxVisitMinutes != null ? 35 : 20,
      includeRuntimeEnrichment: false,
    );
    final names = <String>{};
    var remainingOnSite = totalVisitMinutes;
    final suggestions = places
        .where((place) {
          final minutes = place['recommended_visit_minutes'];
          return !excludeIds.contains(place['id']) &&
              (maxVisitMinutes == null ||
                  (minutes is int &&
                      minutes > 0 &&
                      minutes <= maxVisitMinutes &&
                      !const {
                        'station',
                        'airport',
                        'aerodrome',
                      }.contains(place['subcategory']) &&
                      !_normalize(place['name'] as String)
                          .contains('airport')));
        })
        .where((place) {
          final minutes = place['recommended_visit_minutes'];
          final remaining = remainingOnSite;
          if (remaining != null && (minutes is! int || minutes > remaining)) {
            return false;
          }
          if (!names.add(_normalize(place['name'] as String))) return false;
          if (remaining != null && minutes is int) {
            remainingOnSite = remaining - minutes;
          }
          return true;
        })
        .take(5)
        .toList();
    if (suggestions.isEmpty) return _unavailable;
    return OfflineTravelAnswer(
      [
        'From the $cityName city pack',
        if (totalVisitMinutes != null)
          'Up to $totalVisitMinutes min on site. Use the planner to check travel and opening hours.',
        for (final place in suggestions)
          '• ${place['name']} (${_category(place)})'
              '${maxVisitMinutes == null ? '' : " · about ${place['recommended_visit_minutes']} min on site"}',
      ].join('\n'),
    );
  }

  Future<OfflineTravelAnswer> _explainField(
    String cityId,
    Map<String, dynamic> place,
    String field,
  ) async {
    final answer = await _reviewedField(
      cityId,
      place,
      field == 'fame' ? 'historical_significance' : field,
    );
    if (answer != null) return answer;
    if (field == 'why_visit' || field == 'fame') return _explain(cityId, place);
    return _unavailable;
  }

  Future<OfflineTravelAnswer?> _reviewedField(
    String cityId,
    Map<String, dynamic> place,
    String field,
  ) async {
    final entry = await packs.assistantDetail(
      cityId,
      place['id'] as String,
      field,
    );
    final label = _editorialLabels[field];
    final kind = label == null ? 'factual_excerpt' : 'editorial_excerpt';
    if (entry is Map && entry['kind'] == kind && entry['value'] is String) {
      return _citedAnswer(entry, entry['value'] as String, label: label);
    }
    return null;
  }

  static OfflineTravelAnswer _itineraryReason(
    Iterable<OptimizedRoutePlace> matches,
  ) {
    if (matches.length != 1) {
      return const OfflineTravelAnswer(
        'I couldn’t identify a single matching stop in your itinerary.',
      );
    }
    final stop = matches.single;
    return OfflineTravelAnswer(
      'Your itinerary lists ${stop.name} on day ${stop.dayNumber}, stop ${stop.visitOrder}. '
      'The itinerary doesn’t record why it was added.',
    );
  }

  static OfflineTravelAnswer _compare(
    Map<String, dynamic> first,
    Map<String, dynamic> second,
  ) {
    String summary(Map<String, dynamic> place) {
      final minutes = place['recommended_visit_minutes'];
      final estimate = minutes is int && minutes > 0
          ? ' · about $minutes min on site'
          : '';
      return '• ${place['name']} (${_category(place)})$estimate';
    }

    return OfflineTravelAnswer(
      'From this city pack\n${summary(first)}\n${summary(second)}',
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
        entry['description_sha256'] ==
            sha256.convert(utf8.encode(description)).toString()) {
      final cited = _citedAnswer(entry, description);
      if (cited != null) return cited;
    }
    return OfflineTravelAnswer(
      '${place['name']} is listed under ${_category(place)}. '
      'A reviewed description isn’t available in this city pack.',
    );
  }

  OfflineTravelAnswer? _citedAnswer(Map entry, String value, {String? label}) {
    if (value.runes.length < 15 ||
        value.runes.length > 500 ||
        entry['source_url'] is! String ||
        entry['reviewed_at'] is! String ||
        entry['attribution'] is! String ||
        entry['license'] is! String) {
      return null;
    }
    final source = Uri.tryParse(entry['source_url'] as String);
    final reviewed = DateTime.tryParse(entry['reviewed_at'] as String);
    if (source == null ||
        source.scheme != 'https' ||
        source.host.isEmpty ||
        source.userInfo.isNotEmpty ||
        source.hasQuery ||
        source.hasFragment ||
        reviewed == null ||
        reviewed.isAfter(DateTime.now())) {
      return null;
    }
    return OfflineTravelAnswer(
      label == null ? value : '$label\n$value',
      source: source.toString(),
      reviewedOn: reviewed.toUtc().toIso8601String().split('T').first,
      attribution: '${entry['attribution']} · ${entry['license']}',
    );
  }

  static OfflineTravelAnswer _dayAnswer(int day, OptimizedRoute? itinerary) {
    if (itinerary == null || day < 1 || day > itinerary.totalDays) {
      return const OfflineTravelAnswer(
        'Open a generated itinerary with that day to see its planned stops.',
      );
    }
    final stops = _orderedStops(itinerary)
        .where((place) => place.dayNumber == day)
        .toList();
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

  static List<OptimizedRoutePlace> _orderedStops(OptimizedRoute? itinerary) =>
      [
        for (final place in itinerary?.places ?? const <OptimizedRoutePlace>[])
          if (!place.isSkipped && !place.isMissed) place,
      ]..sort((a, b) {
        final day = a.dayNumber.compareTo(b.dayNumber);
        return day != 0 ? day : a.visitOrder.compareTo(b.visitOrder);
      });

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
