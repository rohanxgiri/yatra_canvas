import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../models/optimized_route.dart';
import '../models/place.dart';
import '../models/trip_day.dart';
import '../models/trip_start_location.dart';
import 'city_pack_repository.dart';
import 'hybrid_city_repository.dart';
import '../config/api_config.dart';
import 'offline_attraction_ranking.dart';
import 'offline_trip_context.dart';

const offlineAssistantEnabled = bool.fromEnvironment(
  'ENABLE_OFFLINE_ASSISTANT',
  defaultValue: true,
);

class OfflineTravelAnswer {
  const OfflineTravelAnswer(
    this.text, {
    this.source,
    this.reviewedOn,
    this.attribution,
    this.proposal,
    this.change,
    this.onlineEvidence = false,
  });

  final String text;
  final String? source;
  final String? reviewedOn;
  final String? attribution;
  final OfflineTripProposal? proposal;
  final OfflineTripChange? change;
  final bool onlineEvidence;
}

class OfflineTravelAssistant {
  OfflineTravelAssistant({
    CityPackRepository? packs,
    this.ranking = const OfflineAttractionRanking(),
  }) : packs = packs ?? CityPackRepository.shared;

  final CityPackRepository packs;
  final OfflineAttractionRanking ranking;
  static const maxQuestionLength = 240;

  static const _unavailable = OfflineTravelAnswer(
    'I don’t have verified information for that question in this city pack.',
  );
  static const _dynamic = OfflineTravelAnswer(
    'This city pack can’t confirm current conditions, schedules, or prices. '
    'Check with the venue or a current travel source before you go.',
  );
  static const _interests = {
    PlaceCategory.heritage: [
      'history',
      'historic',
      'historical',
      'heritage',
      'architecture',
      'culture',
      'photography',
    ],
    PlaceCategory.religious: ['religious', 'temple', 'temples', 'spiritual'],
    PlaceCategory.food: ['food', 'restaurants'],
    PlaceCategory.cafes: ['cafe', 'cafes', 'coffee'],
    PlaceCategory.markets: ['market', 'markets', 'shopping'],
    PlaceCategory.nature: ['nature', 'parks', 'gardens'],
    PlaceCategory.tourism: ['sightseeing', 'attractions', 'photography'],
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
    OfflineTripContext trip = const OfflineTripContext(),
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
    final copilot = await _tripAnswer(
      text,
      cityId,
      cityName,
      cityTerm,
      placeId,
      preferences,
      itinerary,
      trip,
    );
    if (copilot != null) return copilot;
    final excluded = {
      for (final stop in _orderedStops(itinerary)) stop.placeId,
      for (final selection in trip.selections) selection.placeId,
    };
    final selectedNames = <Map<String, dynamic>>[
      for (final stop in _orderedStops(itinerary)) {'name': stop.name},
      for (final selection in trip.selections) {'name': selection.place.name},
    ];
    if (text == 'what is $cityTerm famous for') {
      return _suggest(
        cityId,
        cityName,
        _sightseeing,
        excludeIds: excluded,
        excludedPlaces: selectedNames,
      );
    }
    if (text == 'what should i carry for my $cityTerm trip' ||
        text == 'what should i pack') {
      return const OfflineTravelAnswer(
        'For general day trips, carry drinking water, comfortable footwear, a charged phone and a copy of your itinerary. Check the forecast and venue rules before you leave.',
        source: 'General travel guidance',
      );
    }
    if (text == 'what can i visit within my budget') {
      return OfflineTravelAnswer(
        [
          if (trip.budget != null)
            'Your trip budget preference is ${trip.budget}.',
          'I don’t have enough verified admission and transport prices to calculate which stops fit your budget. Check the venue’s current prices before booking.',
        ].join(' '),
      );
    }
    final nearby = RegExp(
      r'^(?:what can i visit|suggest (?:another|a) attraction) near (.+)$',
    ).firstMatch(text)?.group(1);
    if (nearby != null) {
      final start = trip.startLocation;
      if (nearby == 'my hotel' &&
          start != null &&
          start.type == TripStartLocationType.hotel) {
        return _suggest(
          cityId,
          cityName,
          _sightseeing,
          anchor: (latitude: start.latitude, longitude: start.longitude),
          excludeIds: excluded,
          excludedPlaces: selectedNames,
        );
      }
      final reference = await _findPlace(cityId, cityTerm, nearby);
      if (reference != null) {
        return _suggest(
          cityId,
          cityName,
          _sightseeing,
          anchor: packCoordinate(reference),
          excludeIds: {...excluded, reference['id'] as String},
          excludedPlaces: [...selectedNames, reference],
        );
      }
    }
    final similarToFocusedPlace = const {
      'what other similar places are available',
      'what other places are like this',
      'which attractions are similar to this one',
      'which places are similar to this one',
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
      r'^(?:what (?:can i visit|is planned|have i planned) (?:on|for) |summarize )day '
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
      return _suggest(
        cityId,
        cityName,
        preferences.isEmpty ? _sightseeing : preferences.toList(),
        excludeIds: excluded,
        excludedPlaces: selectedNames,
      );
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
        excludeIds: excluded,
        excludedPlaces: selectedNames,
      );
    }
    if (const {
      'what can i visit on a short trip',
      'what can i do on a short visit',
      'what can i see on a short visit',
    }.contains(text)) {
      return _suggest(
        cityId,
        cityName,
        _sightseeing,
        maxVisitMinutes: 60,
        excludeIds: excluded,
        excludedPlaces: selectedNames,
      );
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
      r'^which (?:attractions|places) (?:match|suit) my interests( (?:on|for) a short (?:trip|visit))?$',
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
              excludeIds: excluded,
              excludedPlaces: selectedNames,
            );
    }

    final interestText =
        _interestQuestion.firstMatch(text)?.group(1) ??
        RegExp(
          r'^which (historical|heritage|religious) (?:attractions|places) should i visit$',
        ).firstMatch(text)?.group(1);
    if (interestText != null) {
      final interests = interestText.split(' ').toSet();
      final categories = [
        for (final entry in _interests.entries)
          if (entry.value.any(interests.contains)) entry.key,
      ];
      return categories.isEmpty
          ? _unavailable
          : _suggest(
              cityId,
              cityName,
              categories,
              excludeIds: excluded,
              excludedPlaces: selectedNames,
            );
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
        excludeIds: {...excluded, place['id'] as String},
        excludedPlaces: [...selectedNames, place],
        anchor: packCoordinate(place),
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

  /// Consult only retained evidence or an exact place search for supported fields.
  Future<OfflineTravelAnswer> answerWithRuntime({
    required String cityId,
    required String question,
    String? placeId,
    Set<PlaceCategory> preferences = const {},
    OptimizedRoute? itinerary,
    OfflineTripContext trip = const OfflineTripContext(),
    required HybridCityRepository hybrid,
    bool allowNetwork = true,
  }) async {
    final local = await answer(
      cityId: cityId,
      question: question,
      placeId: placeId,
      preferences: preferences,
      itinerary: itinerary,
      trip: trip,
    );
    if (question.length > maxQuestionLength) return local;
    final match = RegExp(
      r'^(?:what (?:is|are) (?:the )?)?(website|address|opening hours)(?: (?:of|for) (.+))?$',
    ).firstMatch(_normalize(question));
    if (match == null || !(await packs.hasCityPack(cityId))) return local;
    final field = match.group(1)!.replaceAll(' ', '_');
    final name = match.group(2);
    Future<Map<String, dynamic>?> lookup() async {
      if (name == null && placeId != null) {
        return packs.getPlace(cityId, placeId);
      }
      if (name == null) return null;
      final matches = (await hybrid.searchLocal(cityId, name, 20))
          .where(
            (place) => [
              place['name'],
              ...?place['aliases'] as List?,
            ].map(HybridCityRepository.normalize).contains(name),
          )
          .toList();
      return matches.length == 1 ? matches.single : null;
    }

    var place = await lookup();
    if (allowNetwork &&
        (place?[field] == null ||
            (place?[field] is Map && (place![field] as Map).isEmpty))) {
      final query = place?['name'] as String? ?? name;
      if (query != null) {
        try {
          await hybrid
              .search(ApiConfig.baseUrl, cityId, query)
              .timeout(const Duration(seconds: 6));
        } on TimeoutException {
          /* Available evidence remains usable. */
        }
        place = await lookup();
      }
    }
    final provenance = (place?['runtime_provenance'] as Map?)?[field] as Map?;
    final value =
        place?[field == 'opening_hours' ? 'raw_opening_hours' : field];
    if (value is! String || value.trim().isEmpty) return local;
    return OfflineTravelAnswer(
      '${place!['name']} · $value${field == 'opening_hours' ? '. Check with the venue before visiting.' : ''}',
      source: provenance != null
          ? 'YatraCanvas backend · ${provenance['retrieved_at']}'
          : 'City pack record',
      onlineEvidence: provenance != null,
    );
  }

  Future<OfflineTravelAnswer?> _tripAnswer(
    String text,
    String cityId,
    String cityName,
    String cityTerm,
    String? focus,
    Set<PlaceCategory> preferences,
    OptimizedRoute? route,
    OfflineTripContext trip,
  ) async {
    const openTrip = OfflineTravelAnswer(
      'Open a generated itinerary to review your plan.',
    );
    final stops = _orderedStops(route);
    if (const {
      'which places have i already selected',
      'which attractions have i already selected',
      'what places have i selected',
    }.contains(text)) {
      final selections = trip.selections;
      return OfflineTravelAnswer(
        selections.isEmpty
            ? 'No selected places are available here.'
            : [
                'Your selected places',
                for (final item in selections.take(8))
                  '• ${item.place.name}${trip.protects(item.placeId) ? ' · protected' : ''}',
                if (selections.length > 8)
                  'See your trip for the remaining selections.',
              ].join('\n'),
      );
    }
    if (RegExp(
      r'^which (?:places|attractions) in my itinerary match my interests$',
    ).hasMatch(text)) {
      if (route == null) return openTrip;
      if (preferences.isEmpty) {
        return const OfflineTravelAnswer(
          'Choose trip interests to compare them with your stops.',
        );
      }
      final matches = [
        for (final stop in stops)
          for (final category in preferences)
            if (category.apiValue == stop.category)
              '• Day ${stop.dayNumber}: ${stop.name} · ${category.label}',
      ];
      return OfflineTravelAnswer(
        matches.isEmpty
            ? 'No planned stops match your selected categories.'
            : ['Stops matching your interests', ...matches.take(8)].join('\n'),
      );
    }
    if (text == 'why was this attraction selected' ||
        text == 'why was this place selected') {
      final selection = trip.selections
          .where((item) => item.placeId == focus)
          .firstOrNull;
      if (selection == null) {
        return _itineraryReason(stops.where((stop) => stop.placeId == focus));
      }
      return OfflineTravelAnswer(
        [
          '${selection.place.name} is in your selected places.',
          if (selection.isLocked || selection.assignmentMode.name == 'locked')
            'It has a locked placement.',
          if (selection.mustVisit) 'It is marked must-visit.',
          if (preferences.any(
            (item) => item.apiValue == selection.place.category,
          ))
            'Its category matches one of your interests.',
          'The selection does not have a recorded reason.',
        ].join(' '),
      );
    }
    if (const {
      'replan my trip',
      'replan my itinerary',
      'replan remaining activities',
      'replan remaining unscheduled activities',
      'preview a replan',
      'improve my trip route',
      'reorder my itinerary',
      'reduce travel in my itinerary',
    }.contains(text)) {
      return route == null
          ? openTrip
          : const OfflineTravelAnswer(
              'Review the planner’s proposed itinerary, including unscheduled stops and constraints. Apply it only if the preview works for you.',
              proposal: OfflineTripProposal.replan,
            );
    }
    final dayToken = RegExp(
      r'\bday (\d{1,2}|one|two|three|four|five|six|seven)\b',
    ).firstMatch(text)?.group(1);
    const numbers = ['one', 'two', 'three', 'four', 'five', 'six', 'seven'];
    final dayNumber = dayToken == null
        ? null
        : int.tryParse(dayToken) ?? numbers.indexOf(dayToken) + 1;
    final day = dayNumber == null ? null : trip.day(dayNumber);
    if (RegExp(
      r'^why (?:does day .+ have fewer (?:stops|places|attractions)|were .+ grouped together|was .+ not scheduled)$',
    ).hasMatch(text)) {
      if (route == null) return openTrip;
      final target = RegExp(r'^why was (.+) not scheduled$')
          .firstMatch(text)
          ?.group(1);
      if (target != null) {
        final matches = route.unscheduledPlaces.where(
          (place) => _normalize(place.name) == target,
        );
        if (matches.length == 1) {
          final place = matches.single;
          return OfflineTravelAnswer(
            '${place.name} was left unscheduled. Planner reason: ${place.reason}',
          );
        }
        return const OfflineTravelAnswer(
          'I don’t see a recorded reason for that unscheduled place.',
        );
      }
      if (dayNumber != null) {
        return OfflineTravelAnswer(
          [
            'Day $dayNumber has ${stops.where((stop) => stop.dayNumber == dayNumber).length} recorded stops.',
            if (day != null) 'The day is set to ${day.dayType.label}.',
            'The itinerary does not record a specific reason for that stop count.',
          ].join(' '),
        );
      }
      return const OfflineTravelAnswer(
        'The itinerary records the stops and their order. It does not record why they were grouped.',
      );
    }
    final lighterDay = RegExp(
      r'^(?:(?:can i )?visit fewer places|(?:reduce|suggest fewer) (?:stops|places|attractions)|lighten)(?: on)? (?:today|day .+)$',
    ).hasMatch(text);
    if (lighterDay) {
      if (route == null) return openTrip;
      final cityDate =
          text.endsWith(' today') &&
              (await packs.diagnostics(cityId))['timezone'] == 'Asia/Kolkata'
          ? DateTime.now().toUtc().add(const Duration(minutes: 330))
          : null;
      final targetDay = day ?? (cityDate == null ? null : trip.today(cityDate));
      if (targetDay == null) {
        return const OfflineTravelAnswer(
          'Choose a recorded trip day to review a lighter plan.',
        );
      }
      if (targetDay.dayType == DayType.rest ||
          targetDay.dayType == DayType.travel) {
        return OfflineTravelAnswer(
          'Day ${targetDay.dayNumber} is set to ${targetDay.dayType.label}.',
        );
      }
      final candidates =
          stops
              .where(
                (stop) =>
                    stop.dayNumber == targetDay.dayNumber &&
                    stop.isPlanned &&
                    (cityDate == null ||
                        (minuteOfDay(stop.plannedArrivalTime) ?? -1) >=
                            cityDate.hour * 60 + cityDate.minute) &&
                    trip.selections.any(
                      (item) => item.placeId == stop.placeId,
                    ) &&
                    !trip.protects(stop.placeId),
              )
              .toList()
            ..sort((a, b) => b.visitOrder.compareTo(a.visitOrder));
      if (candidates.isEmpty) {
        return const OfflineTravelAnswer(
          'There are no adjustable planned stops for that day.',
        );
      }
      final candidate = candidates.first;
      return OfflineTravelAnswer(
        'Lighter day preview for day ${targetDay.dayNumber}\n'
        '• Consider leaving out ${candidate.name}, an unlocked planned stop.\n'
        'Review the stop in your trip controls, then preview the updated schedule in the planner.',
        proposal: OfflineTripProposal.lightenDay,
        change: OfflineTripChange(remove: candidate.placeId),
      );
    }
    final placement = RegExp(r'^(can i visit|move) (.+?) (?:on|to) day .+$')
        .firstMatch(text);
    if (placement != null && day != null) {
      final place = await _findPlace(
        cityId,
        cityTerm,
        placement.group(2)!,
        allowTypo: false,
      );
      if (place == null) return _unavailable;
      if (day.dayType == DayType.rest || day.dayType == DayType.travel) {
        return OfflineTravelAnswer(
          'Day ${day.dayNumber} is set to ${day.dayType.label}.',
        );
      }
      final id = place['id'] as String;
      final selected = trip.selections.any(
        (selection) => selection.placeId == id,
      );
      if (selected &&
          (trip.protects(id) ||
              stops.any((stop) => stop.placeId == id && !stop.isPlanned))) {
        return OfflineTravelAnswer(
          '${place['name']} has a protected or recorded visit.',
        );
      }
      if (stops.any(
        (stop) => stop.placeId == id && stop.dayNumber == day.dayNumber,
      )) {
        return OfflineTravelAnswer(
          '${place['name']} is already planned for Day ${day.dayNumber}.',
        );
      }
      return OfflineTravelAnswer(
        'Review whether ${place['name']} can fit on Day ${day.dayNumber}.',
        proposal: selected ? OfflineTripProposal.move : OfflineTripProposal.add,
        change: OfflineTripChange(
          add: selected ? null : id,
          move: selected ? id : null,
          day: day.dayNumber,
        ),
      );
    }
    if (text == 'what else can fit into my trip' ||
        RegExp(r'^what else (?:can|could) fit(?: on| into)? day .+$')
            .hasMatch(text)) {
      if (route == null) return openTrip;
      final plannedDay =
          day ??
          (dayNumber == null
              ? trip.days
                    .where((item) => trip.remainingWindow(item, route) != null)
                    .firstOrNull
              : null);
      final window = plannedDay == null
          ? null
          : trip.remainingWindow(plannedDay, route);
      if (window == null) {
        return const OfflineTravelAnswer(
          'There is no remaining window with recorded times for that day.',
        );
      }
      final dayStops = stops.where(
        (stop) => stop.dayNumber == plannedDay!.dayNumber,
      );
      final last = dayStops.lastOrNull;
      final place = last == null
          ? null
          : await packs.getPlace(
              cityId,
              last.placeId,
              includeRuntimeEnrichment: false,
            );
      return _suggest(
        cityId,
        cityName,
        preferences.isEmpty ? _sightseeing : preferences.toList(),
        excludeIds: {
          for (final stop in stops) stop.placeId,
          for (final choice in trip.selections) choice.placeId,
        },
        excludedPlaces: [
          for (final stop in stops) {'name': stop.name},
          for (final choice in trip.selections) {'name': choice.place.name},
        ],
        maxVisitMinutes: window.end - window.start,
        totalVisitMinutes: window.end - window.start,
        window: window,
        anchor: place == null ? null : packCoordinate(place),
        proposal: OfflineTripProposal.add,
      );
    }
    final change = RegExp(
      r'^(add|remove|replace) (.+?)(?: (?:in|to|from) my (?:trip|itinerary))?$',
    ).firstMatch(text);
    if (change == null) return null;
    final verb = change.group(1)!;
    final targets = change.group(2)!.split(' with ');
    if (trip.selections.isEmpty && route == null && verb != 'add') {
      return openTrip;
    }
    Future<Map<String, dynamic>?> resolve(String term) =>
        const {'this place', 'this attraction', 'it'}.contains(term) &&
            focus != null
        ? packs.getPlace(cityId, focus, includeRuntimeEnrichment: false)
        : _findPlace(cityId, cityTerm, term, allowTypo: false);
    final target = await resolve(targets.first);
    if (target == null) return _unavailable;
    final id = target['id'] as String;
    final routeStops = route?.places ?? const <OptimizedRoutePlace>[];
    bool isSelected(Object? id) =>
        routeStops.any((stop) => stop.placeId == id) ||
        trip.selections.any((item) => item.placeId == id);
    final name = target['name'];
    if (verb == 'add') {
      if (isSelected(id)) {
        return OfflineTravelAnswer('$name is already selected.');
      }
      return OfflineTravelAnswer(
        'Consider adding $name (${_category(target)}). The planner checks where it can fit.',
        proposal: OfflineTripProposal.add,
        change: OfflineTripChange(add: id),
      );
    }
    if (!isSelected(id)) {
      return OfflineTravelAnswer('$name is not in your current selections.');
    }
    if (!trip.selections.any((item) => item.placeId == id) ||
        trip.protects(id) ||
        routeStops.any((stop) => stop.placeId == id && !stop.isPlanned)) {
      return OfflineTravelAnswer(
        '$name is protected, has visit history, or has no editable selection here. Review its status in your trip.',
      );
    }
    if (verb == 'remove') {
      return OfflineTravelAnswer(
        'Consider removing $name. Review the schedule before applying the change.',
        proposal: OfflineTripProposal.remove,
        change: OfflineTripChange(remove: id),
      );
    }
    final replacement = targets.length == 2
        ? await resolve(targets.last)
        : null;
    if (replacement == null || isSelected(replacement['id'])) {
      return const OfflineTravelAnswer(
        'Choose a different named place from this city pack that is not already selected.',
      );
    }
    return OfflineTravelAnswer(
      'Consider replacing $name with ${replacement['name']} (${_category(replacement)}). Review the revised schedule before applying the change.',
      proposal: OfflineTripProposal.replace,
      change: OfflineTripChange(remove: id, add: replacement['id'] as String),
    );
  }

  Future<Map<String, dynamic>?> _findPlace(
    String cityId,
    String cityTerm,
    String term, {
    bool allowTypo = true,
  }) async {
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
        if (packNames(candidate).any((name) => stripCity(name) == key)) {
          if (match != null) return null;
          match = candidate;
        }
      }
      if (candidates.length < pageSize) {
        return match ??
            (allowTypo ? await _findTypo(cityId, key, stripCity) : null);
      }
    }
    return null;
  }

  Future<Map<String, dynamic>?> _findTypo(
    String cityId,
    String key,
    String Function(String) stripCity,
  ) async {
    final words = key.split(' ');
    if (words.length < 2 ||
        words.length > 5 ||
        words.any((word) => !RegExp(r'^[a-z]+$').hasMatch(word))) {
      return null;
    }
    String? id;
    for (final row in await packs.assistantPlaceNames(cityId)) {
      if (!packNames(row).any((value) => _minorTypo(words, stripCity(value)))) {
        continue;
      }
      if (id != null) return null;
      id = row['id'] as String;
    }
    return id == null
        ? null
        : packs.getPlace(cityId, id, includeRuntimeEnrichment: false);
  }

  static bool _minorTypo(List<String> words, String name) {
    final candidate = name.split(' ');
    if (words.length != candidate.length) return false;
    var difference = false;
    for (var index = 0; index < words.length; index++) {
      var a = words[index];
      var b = candidate[index];
      if (a == b) continue;
      if (difference ||
          a.length < 5 ||
          b.length < 5 ||
          (a.length - b.length).abs() > 1) {
        return false;
      }
      difference = true;
      if (a.length > b.length) (a, b) = (b, a);
      var start = 0;
      while (start < a.length && a[start] == b[start]) {
        start++;
      }
      if (a.length < b.length) {
        if (a.substring(start) != b.substring(start + 1)) return false;
      } else if (a.substring(start + 1) != b.substring(start + 1) &&
          !(start + 1 < a.length &&
              a[start] == b[start + 1] &&
              a[start + 1] == b[start] &&
              a.substring(start + 2) == b.substring(start + 2))) {
        return false;
      }
    }
    return difference;
  }

  Future<OfflineTravelAnswer> _suggest(
    String cityId,
    String cityName,
    List<PlaceCategory> categories, {
    Set<String> excludeIds = const {},
    Iterable<Map<String, dynamic>> excludedPlaces = const [],
    int? maxVisitMinutes,
    int? totalVisitMinutes,
    VisitWindow? window,
    PackCoordinate? anchor,
    OfflineTripProposal? proposal,
  }) async {
    final byCategory = await Future.wait([
      for (final category in categories.toSet())
        packs.getCityPlaces(
          cityId,
          category: category.apiValue,
          limit: maxVisitMinutes == null ? 12 : 20,
          includeRuntimeEnrichment: false,
        ),
    ]);
    final suggestions = ranking.rank(
      byCategory.expand((places) => places),
      interests: categories.toSet(),
      excludedIds: excludeIds,
      excludedPlaces: excludedPlaces,
      maxVisitMinutes: maxVisitMinutes,
      totalVisitMinutes: totalVisitMinutes,
      window: window,
      anchor: anchor,
    );
    if (suggestions.isEmpty) {
      return window == null
          ? _unavailable
          : const OfflineTravelAnswer(
              'I didn’t find a new place with a recorded visit duration that fits this day’s remaining window.',
            );
    }
    return OfflineTravelAnswer(
      [
        'From the $cityName city pack',
        if (window != null)
          'Up to ${window.end - window.start} min remain after your last stop or break. The planner must check travel before you add anything.'
        else if (totalVisitMinutes != null)
          'Up to $totalVisitMinutes min on site. Use the planner to check travel and opening hours.',
        for (final (:place, :reason) in suggestions)
          '• ${place['name']} (${_category(place)})'
              '${maxVisitMinutes == null ? '' : " · about ${place['recommended_visit_minutes']} min on site"}'
              '${reason.isEmpty ? '' : ' · $reason'}',
        if (proposal != null) 'Review any change in your trip controls.',
      ].join('\n'),
      proposal: proposal,
      change: proposal == OfflineTripProposal.add
          ? OfflineTripChange(add: suggestions.first.place['id'] as String)
          : null,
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

  static String _normalize(String value) => normalizePackName(value);
}
