import 'dart:async';
import 'dart:convert';
import 'dart:io' show HttpDate;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/place.dart';
import 'android_test_diagnostics.dart';
import 'authenticated_client.dart';
import 'city_pack_repository.dart';

enum CitySyncState {
  checking,
  updating,
  current,
  slow,
  unreachable,
  providerUnavailable,
}

/// Coordinates device data and the existing backend. Pack and trip IDs stay local.
class HybridCityRepository {
  HybridCityRepository(this.packs, this.network);

  static final shared = HybridCityRepository(
    CityPackRepository.shared,
    AuthenticatedClient(),
  );

  final CityPackRepository packs;
  final http.Client network;
  final status = ValueNotifier<Map<String, CitySyncState>>({});
  final diagnostics = <String, int>{};
  final _cityIds = <String, String>{};
  final _resolving = <String, Future<String>>{};
  final _running = <String, Future<void>>{};
  final _retryAt = <String, DateTime>{};
  final _cooldowns = <String, DateTime>{};
  final _failures = <String, int>{};
  final _networkFailures = <String>{};
  final _mergeQueue = <String, Future<void>>{};

  void retryAfterReconnect() {
    for (final key in _networkFailures) {
      _retryAt.remove(key);
      _failures.remove(key);
    }
    _networkFailures.clear();
  }

  Future<({List<Map<String, dynamic>> places, String? cursor})> recommendations(
    String cityId,
    Iterable<String> categories, {
    int limit = 30,
    int offset = 0,
  }) async {
    final filter = categories.toSet();
    final local = await packs.getCityPlaces(
      cityId,
      categories: filter.toList(),
      limit: limit + 1,
      offset: offset,
    );
    final additional = offset == 0
        ? await packs.runtimePlaces(cityId)
        : const <Map<String, dynamic>>[];
    return (
      places: [
        ...local.take(limit),
        ...additional
            .where((p) => filter.isEmpty || filter.contains(p['category']))
            .take(limit),
      ],
      cursor: local.length > limit ? '${offset + limit}' : null,
    );
  }

  Future<List<Map<String, dynamic>>> searchLocal(
    String cityId,
    String query,
    int limit,
  ) async {
    final local = await packs.getCityPlaces(cityId, query: query, limit: limit);
    final words = normalize(query).split(' ').where((word) => word.isNotEmpty);
    final retained = await packs.runtimePlaces(cityId);
    return [
      ...local,
      ...retained
          .where((row) => words.every(normalize(row['name']).contains))
          .take(limit),
    ];
  }

  static Map<String, dynamic> recommendationRow(Map<String, dynamic> place) => {
    ...place,
    'place_details': place,
    'matched_categories': [place['category']],
    'recommendation_score': place['travel_relevance_score'] ?? 0,
    'recommendation_reason': place['base_source'] == 'city_pack'
        ? 'Available in the city pack'
        : 'Found online and saved on this device',
    'access_confidence': 'UNKNOWN',
  };

  static Map<String, dynamic> searchRow(Map<String, dynamic> place) => {
    ...place,
    'place_id': place['id'],
    'external_place_id': place['id'],
    'source': place['provider_source'] ?? place['base_source'],
  };

  Future<void> refresh(
    String origin,
    String cityId,
    Map<String, dynamic> profile, {
    String? requestId,
  }) {
    final categories =
        (profile['categories'] as List? ?? []).cast<String>().toList()..sort();
    if (categories.isEmpty) return Future.value();
    final key =
        '$origin/$cityId/${categories.join(',')}/${profile['category_filter'] ?? ''}';
    return _once(key, origin, cityId, const Duration(hours: 1), () async {
      final backendCity = await _backendCity(origin, cityId);
      _setState(cityId, CitySyncState.updating);
      final payload = {
        'categories': categories,
        'limit': 40,
        if (profile['category_filter'] != null)
          'category_filter': profile['category_filter'],
        if (profile['purposes'] != null) 'purposes': profile['purposes'],
        if (profile['interests'] != null) 'interests': profile['interests'],
      };
      // The backend recommendation read schedules provider jobs. Revisit the
      // stored page twice so a warm device can pick up results from those jobs.
      var pending = false;
      for (var attempt = 0; attempt < 3; attempt++) {
        if (attempt > 0) {
          await Future<void>.delayed(Duration(seconds: 4 * attempt));
        }
        final response = await _request(
          'POST',
          '$origin/cities/$backendCity/recommendations',
          body: payload,
          requestId: requestId,
        );
        final rows = (jsonDecode(response.body) as List)
            .whereType<Map<String, dynamic>>()
            .toList();
        await _merge(cityId, rows);
        final state = response.headers['x-refresh-state'];
        pending = const {'scheduled', 'queued', 'refreshing'}.contains(state);
        if (const {'failed', 'refresh_failed', 'unavailable'}.contains(state)) {
          throw const _SyncFailure(CitySyncState.providerUnavailable);
        }
        if (!pending && (attempt > 0 || !rows.any(_awaitingImage))) break;
      }
      if (pending) throw const _SyncFailure(CitySyncState.updating);
    });
  }

  Future<void> search(String origin, String cityId, String query) {
    final normalized = normalize(query);
    if (normalized.length < 3 || query.length > 160) return Future.value();
    return _once(
      '$origin/$cityId/search/$normalized',
      origin,
      cityId,
      const Duration(minutes: 20),
      () async {
        final backendCity = await _backendCity(origin, cityId);
        final uri = Uri.parse('$origin/cities/$backendCity/places/search')
            .replace(queryParameters: {'query': query, 'limit': '15'});
        final response = await _request('GET', uri.toString());
        await _merge(
          cityId,
          (jsonDecode(response.body) as List)
              .whereType<Map<String, dynamic>>()
              .toList(),
        );
      },
      publishStatus: false,
    );
  }

  Future<void> enrichPlace(
    String origin,
    String cityId,
    String placeId,
    String name,
  ) {
    return _once(
      '$origin/$cityId/place/$placeId',
      origin,
      cityId,
      const Duration(hours: 12),
      () async {
        final backendCity = await _backendCity(origin, cityId);
        Future<String?> findBackendId() async =>
            (await packs.runtimeIdentities(cityId)).entries
                .where(
                  (entry) =>
                      entry.value == placeId &&
                      entry.key.startsWith('backend:'),
                )
                .map((entry) => entry.key.substring('backend:'.length))
                .firstOrNull;
        var backendId = await findBackendId();
        if (backendId == null) {
          final cityName = (await packs.city(cityId))?['name'] as String?;
          final query =
              cityName != null &&
                  name.toLowerCase().endsWith(' ${cityName.toLowerCase()}')
              ? name.substring(0, name.length - cityName.length - 1)
              : name;
          await search(origin, cityId, query);
          backendId = await findBackendId();
        }
        if (backendId == null) return;
        final response = await _request(
          'GET',
          '$origin/cities/$backendCity/places/${Uri.encodeComponent(backendId)}',
        );
        await _merge(cityId, [
          jsonDecode(response.body) as Map<String, dynamic>,
        ]);
      },
      publishStatus: false,
    );
  }

  static bool _awaitingImage(Map<String, dynamic> row) => row['image'] == null;

  Future<void> _once(
    String key,
    String origin,
    String cityId,
    Duration ttl,
    Future<void> Function() fetch, {
    bool publishStatus = true,
  }) {
    if (_running[key] case final current?) return current;
    final now = DateTime.now();
    if (_retryAt[key]?.isAfter(now) == true ||
        _cooldowns[origin]?.isAfter(now) == true ||
        _running.length >= 3) {
      _count('cache_or_backoff');
      return Future.value();
    }
    if (_retryAt.length > 512) {
      _retryAt.removeWhere((_, value) => value.isBefore(now));
    }
    if (publishStatus) _setState(cityId, CitySyncState.checking);
    return _running[key] = (() async {
      try {
        await fetch();
        await packs.recordRuntimeSync(cityId, DateTime.now());
        androidAcceptanceEvent('city_sync $cityId current');
        _retryAt[key] = DateTime.now().add(ttl);
        _failures.remove(key);
        _networkFailures.remove(key);
        if (publishStatus) _setState(cityId, CitySyncState.current);
      } on Object catch (error) {
        final failure = error is _SyncFailure
            ? error.state
            : switch (error) {
                TimeoutException() => CitySyncState.slow,
                http.ClientException() => CitySyncState.unreachable,
                _ => CitySyncState.providerUnavailable,
              };
        _count(failure.name);
        androidAcceptanceEvent('city_sync $cityId ${failure.name}');
        if (failure == CitySyncState.unreachable ||
            failure == CitySyncState.slow) {
          _networkFailures.add(key);
        }
        final count = (_failures[key] ?? 0).clamp(0, 4);
        if (_failures.length >= 512) _failures.clear();
        _failures[key] = count + 1;
        _retryAt[key] = DateTime.now().add(Duration(seconds: 30 << count));
        if (publishStatus) _setState(cityId, failure);
      } finally {
        _running.remove(key);
      }
    })();
  }

  Future<String> _backendCity(String origin, String cityId) {
    final key = '$origin/$cityId';
    if (_cityIds[key] case final cached?) return Future.value(cached);
    return _resolving.putIfAbsent(key, () async {
      try {
        final city = await packs.city(cityId);
        if (city == null) {
          throw const _SyncFailure(CitySyncState.providerUnavailable);
        }
        final response = await _request(
          'POST',
          '$origin/cities/resolve',
          body: {
            for (final field in [
              'name',
              'state',
              'country',
              'latitude',
              'longitude',
            ])
              field: city[field],
          },
        );
        return _cityIds[key] =
            (jsonDecode(response.body) as Map)['id'] as String;
      } finally {
        _resolving.remove(key);
      }
    });
  }

  Future<http.Response> _request(
    String method,
    String url, {
    Map<String, dynamic>? body,
    String? requestId,
  }) async {
    final uri = Uri.parse(url);
    if (_cooldowns[uri.origin]?.isAfter(DateTime.now()) == true) {
      throw const _SyncFailure(CitySyncState.providerUnavailable);
    }
    final abort = Completer<void>();
    final request = http.AbortableRequest(
      method,
      uri,
      abortTrigger: abort.future,
    );
    if (requestId != null) request.headers['X-Request-ID'] = requestId;
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    _count('backend_requests');
    try {
      final response = await network
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 15));
      if (response.statusCode == 200) return response;
      if (response.statusCode == 429 ||
          response.headers.containsKey('retry-after')) {
        final value = response.headers['retry-after'];
        final now = DateTime.now();
        final seconds = int.tryParse(value ?? '');
        var deadline = now.add(
          Duration(seconds: seconds != null && seconds > 0 ? seconds : 120),
        );
        if (value != null && seconds == null) {
          try {
            deadline = HttpDate.parse(value);
          } on FormatException {
            /* Default cooldown. */
          }
        }
        _cooldowns[uri.origin] = deadline;
      }
      _count('backend_http_${response.statusCode}');
      throw _SyncFailure(
        const {502, 503, 504}.contains(response.statusCode)
            ? CitySyncState.unreachable
            : CitySyncState.providerUnavailable,
      );
    } finally {
      abort.complete();
    }
  }

  Future<void> _merge(String cityId, List<Map<String, dynamic>> rows) async {
    if (rows.isEmpty) return;
    final previous = _mergeQueue[cityId] ?? Future.value();
    final update = previous.then((_) => _mergeRows(cityId, rows));
    _mergeQueue[cityId] = update.then<void>((_) {}, onError: (Object _) {});
    await update;
  }

  Future<void> _mergeRows(
    String cityId,
    List<Map<String, dynamic>> rows,
  ) async {
    _count('remote_places', rows.length);
    final cityName = (await packs.city(cityId))?['name'] as String?;
    final retained = await packs.runtimePlaces(cityId);
    final identities = await packs.runtimeIdentities(cityId);
    final additions = <String, Map<String, dynamic>>{};
    final aliases = <String, String>{};
    var enriched = false;
    for (final row in rows) {
      final details = row['place_details'];
      final remote = <String, dynamic>{
        if (details is Map) ...Map<String, dynamic>.from(details),
        ...row,
      };
      final backendId = remote['id'] ?? remote['place_id'];
      final externalId = remote['external_place_id'];
      final keys = [
        if (backendId is String && backendId.isNotEmpty) 'backend:$backendId',
        if (externalId is String &&
            externalId.isNotEmpty &&
            remote['source'] == 'geoapify')
          'geoapify:$externalId',
      ];
      final name = remote['name'];
      if (keys.isEmpty ||
          name is! String ||
          normalize(name).isEmpty ||
          !_validCoordinates(remote)) {
        continue;
      }
      final known = keys
          .map((key) => aliases[key] ?? identities[key])
          .nonNulls
          .toSet();
      if (known.length > 1) continue;
      final knownId = known.singleOrNull;
      final localMatches = knownId == null
          ? await packs.getCityPlaces(
              cityId,
              query: name,
              limit: 30,
              includeRuntimeEnrichment: false,
            )
          : <Map<String, dynamic>>[];
      final candidates = [
        ...localMatches,
        ...retained.where((place) => !additions.containsKey(place['id'])),
        ...additions.values,
      ];
      final matches = candidates
          .where((place) => samePlace(place, remote, cityName: cityName))
          .toList();
      if (knownId == null && matches.length > 1) {
        _count('ambiguous_places');
        continue;
      }
      final existing = knownId == null
          ? matches.singleOrNull
          : additions[knownId] ??
                await packs.getPlace(
                  cityId,
                  knownId,
                  includeRuntimeEnrichment: false,
                ) ??
                retained.where((place) => place['id'] == knownId).firstOrNull;
      final id =
          existing?['id'] as String? ?? knownId ?? 'online_${keys.first}';
      for (final key in keys) {
        aliases[key] = id;
      }
      final fields = _fields(remote);
      if (existing?['base_source'] == 'city_pack') {
        _count('merged_places');
        if (fields.isNotEmpty) {
          await packs.cacheEnrichment(id, fields);
          enriched = true;
        }
        continue;
      }
      final category = remote['category'];
      additions[id] = {
        ...?existing,
        'id': id,
        'city_id': cityId,
        'name': existing?['name'] ?? name,
        'latitude': remote['latitude'],
        'longitude': remote['longitude'],
        'category': PlaceCategory.values.any((value) => value.name == category)
            ? category
            : existing?['category'] ?? 'tourism',
        'normalized_category':
            remote['normalized_category'] ?? existing?['normalized_category'],
        'review_count':
            remote['review_count'] ?? existing?['review_count'] ?? 0,
        'is_popular': remote['is_popular'] ?? existing?['is_popular'] ?? false,
        'is_heritage':
            remote['is_heritage'] ?? existing?['is_heritage'] ?? false,
        'is_local_speciality':
            remote['is_local_speciality'] ??
            existing?['is_local_speciality'] ??
            false,
        'base_source': 'runtime_api',
        'provider_source': remote['source'] ?? existing?['provider_source'],
        ...fields,
        if (fields.containsKey('opening_hours'))
          'opening_hours_status': 'KNOWN',
      };
    }
    await packs.saveRuntimePlaces(cityId, additions.values.toList(), aliases);
    androidAcceptanceEvent(
      'city_merge $cityId ${rows.length} ${additions.length}',
    );
    if (additions.isNotEmpty || enriched) packs.publishRuntimeChange(cityId);
  }

  static Map<String, dynamic> _fields(Map<String, dynamic> row) {
    final image = row['image'];
    final hours = row['opening_hours'];
    final fields = <String, dynamic>{
      for (final key in ['description', 'website', 'address'])
        if (row[key] is String && (row[key] as String).trim().isNotEmpty)
          key: row[key],
      if (row['recommended_visit_minutes'] is int &&
          row['recommended_visit_minutes'] > 0)
        'recommended_visit_minutes': row['recommended_visit_minutes'],
      if (hours is Map &&
          hours.isNotEmpty &&
          row['opening_hours_status'] == 'KNOWN') ...{
        'opening_hours': hours,
        if (row['raw_opening_hours'] is String)
          'raw_opening_hours': row['raw_opening_hours'],
        'hours_verification': 'UNVERIFIED',
      },
      if (image is Map &&
          image['status'] == 'resolved' &&
          image['provider'] == 'wikimedia' &&
          image['attribution'] is String &&
          image['license'] is String &&
          image['source_url'] is String &&
          [image['url'], image['thumbnail_url']].any(
            (value) =>
                value is String && Uri.tryParse(value)?.scheme == 'https',
          ))
        'image': image,
    };
    if (fields.isNotEmpty) {
      final fetchedAt = DateTime.now().toUtc().toIso8601String();
      final sources = row['field_sources'] as Map?;
      fields['runtime_provenance'] = {
        for (final key in fields.keys.toList())
          key: {
            'source': key == 'image'
                ? image['source_url']
                : sources?[key] ?? 'yatracanvas_backend',
            'fresh_until': DateTime.now()
                .toUtc()
                .add(const Duration(hours: 24))
                .toIso8601String(),
            'remote_id':
                row['id'] ?? row['place_id'] ?? row['external_place_id'],
            'retrieved_at': fetchedAt,
          },
      };
    }
    return fields;
  }

  static String normalize(Object? name) => (name?.toString() ?? '')
      .toLowerCase()
      .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ')
      .trim();

  static bool _validCoordinates(Map<String, dynamic> row) {
    final lat = row['latitude'], lon = row['longitude'];
    return lat is num &&
        lon is num &&
        lat.isFinite &&
        lon.isFinite &&
        lat.abs() <= 90 &&
        lon.abs() <= 180;
  }

  static bool samePlace(
    Map<String, dynamic> local,
    Map<String, dynamic> remote, {
    String? cityName,
  }) {
    const identityFields = [
      'osm_id',
      'overture_id',
      'wikidata_id',
      'foursquare_id',
    ];
    if (identityFields.any(
      (key) => local[key] != null && local[key] == remote[key],
    )) {
      return true;
    }
    if (identityFields.any(
      (key) =>
          local[key] != null &&
          remote[key] != null &&
          local[key] != remote[key],
    )) {
      return false;
    }
    if (!_validCoordinates(local) || !_validCoordinates(remote)) return false;
    final qualifier = ' ${normalize(cityName)}';
    String nameWithoutCity(Object? value) {
      final name = normalize(value);
      return cityName != null && name.endsWith(qualifier)
          ? name.substring(0, name.length - qualifier.length)
          : name;
    }

    final remoteName = nameWithoutCity(remote['name']);
    final names = [
      local['name'],
      ...?local['aliases'] as List?,
    ].map(nameWithoutCity);
    if (remoteName.isEmpty || !names.contains(remoteName)) return false;
    final category = remote['category'];
    final compatible =
        local['category'] == category ||
        const {
          'tourism',
          'heritage',
          'sightseeing',
        }.containsAll({local['category'], category});
    return compatible &&
        CityPackRepository.distanceMeters(
              (local['latitude'] as num).toDouble(),
              (local['longitude'] as num).toDouble(),
              (remote['latitude'] as num).toDouble(),
              (remote['longitude'] as num).toDouble(),
            ) <=
            85;
  }

  void _setState(String cityId, CitySyncState state) {
    status.value = {...status.value, cityId: state};
  }

  void _count(String key, [int increment = 1]) {
    diagnostics.update(
      key,
      (count) => count + increment,
      ifAbsent: () => increment,
    );
  }
}

class _SyncFailure implements Exception {
  const _SyncFailure(this.state);
  final CitySyncState state;
}
