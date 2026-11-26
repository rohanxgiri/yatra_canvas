import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:sqflite/sqflite.dart';
import 'package:crypto/crypto.dart';

import 'city_pack_repository.dart';
import 'authenticated_client.dart';
import 'hybrid_city_repository.dart';
import 'local_itinerary_planner.dart';
import '../models/auth_controller.dart';
import '../models/trip_draft.dart';

/// Application service gateway. It routes prepared cities to local repositories,
/// and preserves the existing HTTP transport for all other cities and trips.
/// Injected service clients are retained unchanged for existing integration tests.
class LocalFirstClient extends http.BaseClient {
  LocalFirstClient({
    http.Client? network,
    CityPackRepository? packs,
    OfflineTripStore? trips,
    this.allowEnrichment = true,
  }) : network = network ?? AuthenticatedClient(),
       packs = packs ?? CityPackRepository.shared,
       // Keep the public injectable name while resolving default storage by account.
       // ignore: prefer_initializing_formals
       _trips = trips {
    hybrid = network == null && packs == null
        ? HybridCityRepository.shared
        : HybridCityRepository(this.packs, this.network);
  }

  final http.Client network;
  final CityPackRepository packs;
  final OfflineTripStore? _trips;
  OfflineTripStore get trips =>
      _trips ??
      OfflineTripStore.forAccount(AuthController.instance.session?.user.id);
  final bool allowEnrichment;
  late final HybridCityRepository hybrid;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final origin = request.url.origin;
    final segments = request.url.pathSegments;
    final body = request is http.Request && request.body.isNotEmpty
        ? Map<String, dynamic>.from(jsonDecode(request.body) as Map)
        : <String, dynamic>{};
    Object? data;
    var status = 200;
    final headers = <String, String>{
      'content-type': 'application/json; charset=utf-8',
    };
    try {
      if (segments.length == 2 &&
          segments[0] == 'cities' &&
          ['search', 'autocomplete'].contains(segments[1])) {
        final local = await packs.searchCities(
          request.url.queryParameters['query'] ?? '',
        );
        if (local.isEmpty) return await network.send(request);
        if (segments[1] == 'autocomplete' && allowEnrichment) {
          return await network.send(request);
        }
        data = segments[1] == 'autocomplete' ? <Object>[] : local;
      } else if (segments.join('/') == 'cities/resolve') {
        final local = await packs.searchCities(body['name'] as String? ?? '');
        data = local
            .where(
              (c) =>
                  c['name'].toString().toLowerCase() ==
                      body['name'].toString().toLowerCase() &&
                  (body['state'] == null || c['state'] == body['state']) &&
                  c['country'] == body['country'],
            )
            .firstOrNull;
        if (data == null) return await network.send(request);
      } else if (segments.length >= 3 &&
          segments[0] == 'cities' &&
          await packs.hasCityPack(segments[1])) {
        final cityId = segments[1], action = segments.skip(2).join('/');
        if (action == 'recommendations' || action == 'discover-places') {
          final filter =
              body['category_filter'] as String? ??
              request.url.queryParameters['category'];
          final categories = filter != null
              ? [filter]
              : (body['categories'] as List? ?? []);
          final offset = int.tryParse(body['cursor'] as String? ?? '') ?? 0;
          final limit = (body['limit'] as int? ?? 30).clamp(1, 100);
          final snapshot = await hybrid.recommendations(
            cityId,
            categories.cast<String>(),
            offset: offset,
            limit: limit,
          );
          final selected = snapshot.places;
          if (snapshot.cursor case final cursor?) {
            headers['x-next-cursor'] = cursor;
          }
          if (allowEnrichment && offset == 0) {
            unawaited(
              hybrid.refresh(origin, cityId, {
                ...body,
                'categories': categories.cast<String>(),
              }, requestId: request.headers['X-Request-ID']),
            );
          }
          headers['x-refresh-state'] = 'idle';
          data = action == 'discover-places'
              ? selected
              : selected.map(HybridCityRepository.recommendationRow).toList();
        } else if (action == 'places/search') {
          final query = request.url.queryParameters['query'] ?? '';
          final limit =
              (int.tryParse(request.url.queryParameters['limit'] ?? '') ?? 10)
                  .clamp(1, 20);
          final places = await hybrid.searchLocal(cityId, query, limit);
          if (allowEnrichment) {
            unawaited(hybrid.search(origin, cityId, query));
          }
          data = places.map(HybridCityRepository.searchRow).toList();
        } else if (action == 'places/resolve') {
          data = body['external_place_id'] is String
              ? await packs.getPlace(
                  cityId,
                  body['external_place_id'] as String,
                )
              : null;
          data ??= (await packs.getCityPlaces(
            cityId,
            query: body['name'] as String?,
            limit: 10,
          )).where((p) => p['name'] == body['name']).firstOrNull;
          if (data == null) {
            status = 404;
            data = {'detail': 'Place is not available in this offline pack.'};
          }
        } else {
          return await network.send(request);
        }
      } else if (segments.join('/') == 'places/prefetch' &&
          await packs.hasCityPack(body['city_id'] as String? ?? '')) {
        await packs.getCityPlaces(body['city_id'] as String, limit: 8);
        status = 202;
        data = {'state': 'completed', 'source': 'city_pack'};
      } else if (segments.length == 1 &&
          segments.single == 'trips' &&
          request.method == 'POST' &&
          await packs.hasCityPack(body['city_id'] as String? ?? '')) {
        data = await trips.create(body, packs);
        status = 201;
      } else if (segments.length >= 2 &&
          segments[0] == 'trips' &&
          segments[1].startsWith('offline_')) {
        final result = await trips.handle(
          segments[1],
          segments.skip(2).join('/'),
          request.method,
          body,
          packs,
        );
        status = result.status;
        data = result.data;
      } else if (segments.join('/') == 'locations/autocomplete') {
        final cities = (await packs.index).values.cast<Map>();
        final lat = double.tryParse(
              request.url.queryParameters['latitude'] ?? '',
            ),
            lon = double.tryParse(
              request.url.queryParameters['longitude'] ?? '',
            );
        final requestedCity = request.url.queryParameters['city_id'];
        final city =
            requestedCity != null && await packs.hasCityPack(requestedCity)
            ? await packs.city(requestedCity)
            : lat == null || lon == null
            ? null
            : cities
                  .where(
                    (c) =>
                        CityPackRepository.distanceMeters(
                          lat,
                          lon,
                          (c['latitude'] as num).toDouble(),
                          (c['longitude'] as num).toDouble(),
                        ) <
                        50000,
                  )
                  .firstOrNull;
        if (city == null) return await network.send(request);
        final places = await packs.getCityPlaces(
          city['city_id'] as String,
          query: request.url.queryParameters['query'],
          hotelOnly: request.url.queryParameters['type'] == 'amenity',
          locationKind: request.url.queryParameters['location_kind'],
          limit: int.tryParse(request.url.queryParameters['limit'] ?? '') ?? 5,
        );
        data = {
          'results': [
            for (final p in places)
              {
                'name': p['name'],
                'formatted_address':
                    '${p['name']}, ${p['address'] ?? city['name']}',
                'latitude': p['latitude'],
                'longitude': p['longitude'],
                'provider': 'city_pack',
                'provider_place_id': p['id'],
                'country_code': 'in',
                'result_type': 'amenity',
                'city': city['name'],
                'state': city['state'],
              },
          ],
        };
      } else {
        return await network.send(request);
      }
    } on FormatException catch (error) {
      status = 422;
      data = {'detail': error.message};
    } on StateError catch (error) {
      status = 409;
      data = {'detail': error.message};
    }
    return http.StreamedResponse(
      Stream.value(utf8.encode(status == 204 ? '' : jsonEncode(data))),
      status,
      headers: headers,
      request: request,
    );
  }

  @override
  void close() {
    network.close();
    super.close();
  }
}

class LocalResponse {
  const LocalResponse(this.data, [this.status = 200]);
  final Object? data;
  final int status;
}

class OfflineTripStore {
  // ignore: prefer_initializing_formals
  OfflineTripStore({DatabaseFactory? factory, this.directory, this.accountId})
    // Preserve the public injectable argument and defer default SQLite setup.
    // ignore: prefer_initializing_formals
    : _factory = factory;
  static final shared = OfflineTripStore();
  static final changes = StreamController<OfflineTripStore>.broadcast();
  static final _accounts = <String, OfflineTripStore>{};
  static OfflineTripStore forAccount(String? id) => id == null
      ? shared
      : _accounts.putIfAbsent(id, () => OfflineTripStore(accountId: id));
  final String? accountId;
  final DatabaseFactory? _factory;
  DatabaseFactory get factory => _factory ?? databaseFactory;
  final String? directory;
  Future<Database>? _opening;
  Future<Database> database() => _opening ??= _open();
  Future<Database> _open() async => factory.openDatabase(
    '${directory ?? await factory.getDatabasesPath()}/yatracanvas_offline_trips${accountId == null ? '' : '_${sha256.convert(utf8.encode(accountId!))}'}.sqlite',
    options: OpenDatabaseOptions(
      version: 1,
      onCreate: (db, _) => db.execute(
        'CREATE TABLE trips (id TEXT PRIMARY KEY, payload TEXT NOT NULL)',
      ),
    ),
  );

  Future<Map<String, dynamic>> create(
    Map<String, dynamic> body,
    CityPackRepository packs,
  ) async {
    final id = 'offline_${body['request_id']}';
    final city = await packs.city(body['city_id'] as String);
    final days = body['days'] as int? ?? 1;
    if (days < 1 ||
        days > 30 ||
        body['request_id'] is! String ||
        city == null) {
      throw const FormatException('Invalid local trip');
    }
    final start = DateTime.parse(body['start_date'] as String);
    final db = await database();
    await db.transaction((txn) async {
      final existing = await txn.query(
        'trips',
        where: 'id = ?',
        whereArgs: [id],
      );
      if (existing.isNotEmpty) {
        final previous =
            jsonDecode(existing.single['payload'] as String) as Map;
        if (jsonEncode(previous['request']) != jsonEncode(body)) {
          throw StateError('Trip request ID was reused with different data.');
        }
        return;
      }
      final state = {
        '_library': {'revision': 0, 'dirty': true, 'state': 'active'},
        'request': body,
        'pack_version': (await packs.diagnostics(
          body['city_id'] as String,
        ))['pack_version'],
        'trip': {
          ...body,
          'trip_id': id,
          'city': city,
          'preferences': [
            ...?body['preferences'] as List?,
            ...?body['purposes'] as List?,
          ],
        },
        'days': [
          for (var i = 0; i < days; i++)
            {
              'id': '$id:day:${i + 1}',
              'trip_id': id,
              'day_number': i + 1,
              'date': start
                  .add(Duration(days: i))
                  .toIso8601String()
                  .split('T')
                  .first,
              'day_type': 'FULL_DAY',
              'start_time': '09:00',
              'end_time': '19:00',
            },
        ],
        'saved': <Object>[],
        'route': null,
        'stale': false,
      };
      await txn.insert('trips', {'id': id, 'payload': jsonEncode(state)});
    });
    changes.add(this);
    return {'trip_id': id};
  }

  /// Read the most recent device trips using the existing persisted contract.
  /// No server request, migration, or transfer between account files is involved.
  Future<List<TripDraft>> listTrips({int limit = 100}) async {
    final rows = await (await database()).query('trips', orderBy: 'rowid DESC');
    return [
      for (final row
          in rows
              .where(
                (row) =>
                    ((jsonDecode(row['payload'] as String)
                            as Map)['_library']?['state'] ??
                        'active') ==
                    'active',
              )
              .take(limit.clamp(1, 100)))
        TripDraft.fromJson(
          Map<String, dynamic>.from(
            (jsonDecode(row['payload'] as String) as Map)['trip'] as Map,
          ),
        ),
    ];
  }

  Future<List<Map<String, dynamic>>> libraryEntries() async {
    final rows = await (await database()).query('trips', orderBy: 'rowid DESC');
    return [
      for (final row in rows)
        _libraryEntry(
          Map<String, dynamic>.from(
            jsonDecode(row['payload'] as String) as Map,
          ),
        ),
    ];
  }

  Map<String, dynamic> _libraryEntry(Map<String, dynamic> state) {
    final meta = state['_library'] as Map? ?? {};
    final trip = Map<String, dynamic>.from(state['trip'] as Map);
    return {
      'id': trip['trip_id'],
      'kind': 'offline',
      'trip': trip,
      'title': meta['title'] ?? trip['trip_name'],
      'state': meta['state'] ?? 'active',
      'revision': meta['revision'] ?? 0,
      'dirty': meta['dirty'] ?? true,
    };
  }

  Future<Map<String, dynamic>?> exportTrip(String id) async {
    final rows = await (await database()).query(
      'trips',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final state = Map<String, dynamic>.from(
      jsonDecode(rows.single['payload'] as String) as Map,
    );
    final header = _libraryEntry(state);
    state.remove('_library');
    return {
      ...header,
      'payload': state,
      'digest': sha256.convert(utf8.encode(jsonEncode(state))).toString(),
    };
  }

  Future<void> acceptBackup(
    String id,
    Map<String, dynamic> version, {
    String? digest,
  }) async {
    await (await database()).transaction((txn) async {
      final rows = await txn.query(
        'trips',
        where: 'id = ?',
        whereArgs: [id],
        limit: 1,
      );
      if (rows.isEmpty) return;
      final state = Map<String, dynamic>.from(
        jsonDecode(rows.single['payload'] as String) as Map,
      );
      final meta = Map<String, dynamic>.from(
        state.remove('_library') as Map? ?? {},
      );
      final unchanged =
          digest != null &&
          sha256.convert(utf8.encode(jsonEncode(state))).toString() == digest;
      state['_library'] = {
        ...meta,
        ...version,
        'dirty': digest == null ? meta['dirty'] ?? true : !unchanged,
      };
      if (version['title'] != null) {
        state['trip']['trip_name'] = version['title'];
        state['request']['trip_name'] = version['title'];
      }
      await txn.update(
        'trips',
        {'payload': jsonEncode(state)},
        where: 'id = ?',
        whereArgs: [id],
      );
    });
  }

  Future<void> installBackup(
    Map<String, dynamic> backup, {
    bool force = false,
    bool dirty = false,
  }) async {
    final state = Map<String, dynamic>.from(
      jsonDecode(jsonEncode(backup['payload'])) as Map,
    );
    final trip = state['trip'] as Map;
    final id = trip['trip_id'] as String;
    final days = state['days'] as List;
    final saved = state['saved'] as List;
    if (!id.startsWith('offline_') ||
        state['request']['request_id'] != id.substring(8) ||
        days.isEmpty ||
        days.length > 30 ||
        days.length != trip['days'] ||
        saved.length > 50 ||
        utf8.encode(jsonEncode(state)).length > 2000000) {
      throw const FormatException('Invalid account trip backup.');
    }
    for (var i = 0; i < days.length; i++) {
      if (days[i]['trip_id'] != id ||
          days[i]['id'] != '$id:day:${i + 1}' ||
          days[i]['day_number'] != i + 1) {
        throw const FormatException('Backup day identity is invalid.');
      }
    }
    for (final place in saved) {
      if (place['trip_id'] != id ||
          (place['assigned_day_id'] != null &&
              !days.any((d) => d['id'] == place['assigned_day_id']))) {
        throw const FormatException('Backup selection identity is invalid.');
      }
    }
    DateTime.parse(trip['start_date'] as String);
    state['_library'] = {
      'revision': backup['revision'],
      'state': backup['state'] ?? 'active',
      'title': backup['title'],
      'dirty': dirty,
    };
    if (backup['title'] != null) {
      trip['trip_name'] = backup['title'];
      state['request']['trip_name'] = backup['title'];
    }
    await (await database()).transaction((txn) async {
      final existing = await txn.query(
        'trips',
        where: 'id = ?',
        whereArgs: [id],
      );
      if (existing.isNotEmpty && !force) {
        final local = jsonDecode(existing.single['payload'] as String) as Map;
        if (local['_library']?['dirty'] != false) {
          throw StateError('This device has changes that are not backed up.');
        }
      }
      await txn.insert('trips', {
        'id': id,
        'payload': jsonEncode(state),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
    if (dirty) changes.add(this);
  }

  Future<String> duplicateDeviceTrip(String id) async {
    final original = await exportTrip(id);
    if (original == null) throw StateError('Device trip not found.');
    final uuid = TripDraft().creationRequestId;
    final newId = 'offline_$uuid';
    dynamic remap(dynamic value) {
      if (value is Map) {
        return {for (final e in value.entries) e.key: remap(e.value)};
      }
      if (value is List) return value.map(remap).toList();
      if (value is String && (value == id || value.startsWith('$id:'))) {
        return newId + value.substring(id.length);
      }
      return value;
    }

    final snapshot = Map<String, dynamic>.from(
      remap(original['payload']) as Map,
    );
    snapshot['request']['request_id'] = uuid;
    snapshot['trip']['request_id'] = uuid;
    snapshot['route'] = null;
    snapshot['stale'] = true;
    final name =
        '${original['title'] ?? snapshot['trip']['city']?['name'] ?? 'Trip'} (copy)';
    await installBackup({
      'payload': snapshot,
      'revision': 0,
      'state': 'active',
      'title': name.length > 160 ? name.substring(0, 160) : name,
    }, dirty: true);
    return newId;
  }

  Future<LocalResponse> handle(
    String id,
    String action,
    String method,
    Map<String, dynamic> body,
    CityPackRepository packs,
  ) async {
    final db = await database();
    var mutated = false;
    final response = await db.transaction((txn) async {
      final rows = await txn.query(
        'trips',
        where: 'id = ?',
        whereArgs: [id],
        limit: 1,
      );
      if (rows.isEmpty) {
        return const LocalResponse({'detail': 'Offline trip not found.'}, 404);
      }
      final state = Map<String, dynamic>.from(
        jsonDecode(rows.single['payload'] as String) as Map,
      );
      final trip = state['trip'] as Map<String, dynamic>;
      if (state['_library']?['state'] == 'deleted') {
        return const LocalResponse({
          'detail': 'Restore this trip from Trash first.',
        }, 404);
      }
      final saved = (state['saved'] as List).cast<Map<String, dynamic>>();
      final days = (state['days'] as List).cast<Map<String, dynamic>>();
      Object? result;
      var status = 200, changed = method != 'GET';
      final packVersion = (await packs.diagnostics(
        trip['city_id'] as String,
      ))['pack_version'];
      final packChanged = state['pack_version'] != packVersion;
      if (packChanged) {
        state['pack_version'] = packVersion;
        if (state['route'] != null) state['stale'] = true;
        changed = true;
      }
      Future<void> refreshPlaces() async {
        for (final selection in saved) {
          selection['place'] =
              await packs.getPlace(
                trip['city_id'] as String,
                selection['place_id'] as String,
              ) ??
              selection['place'];
        }
      }

      if (packChanged) await refreshPlaces();

      String previewToken(Map<String, dynamic> proposed) => sha256
          .convert(
            utf8.encode(
              jsonEncode([
                packVersion,
                trip,
                days,
                saved,
                state['route'],
                body['assistant_change'],
                proposed,
              ]),
            ),
          )
          .toString();

      void assignment(Map<String, dynamic> selection) {
        if (selection['assignment_mode'] == 'LOCKED') {
          final day = days
              .where((d) => d['id'] == selection['assigned_day_id'])
              .firstOrNull;
          if (day == null ||
              day['day_type'] == 'REST' ||
              LocalItineraryPlanner.minute(day['end_time'], 1140) <=
                  LocalItineraryPlanner.minute(day['start_time'], 540)) {
            throw StateError('Choose an active sightseeing day for the lock.');
          }
        } else {
          selection['assigned_day_id'] = null;
        }
      }

      Map<String, dynamic> newSelection(Map<String, dynamic> place) => {
        'id': '$id:${place['id']}',
        'trip_id': id,
        'place_id': place['id'],
        'custom_order': saved.length + 1,
        'priority': 0,
        'is_locked': false,
        'must_visit': false,
        'assignment_mode': 'AUTO',
        'assigned_day_id': null,
        'place': place,
      };

      Future<
        ({Map<String, dynamic> route, List<Map<String, dynamic>> selections})
      >
      propose() async {
        await refreshPlaces();
        final change = body['assistant_change'];
        if (change == null) {
          return (route: LocalItineraryPlanner.plan(state), selections: saved);
        }
        if (change is! Map ||
            change.keys.any(
              (key) => !const {'add', 'remove', 'move', 'day'}.contains(key),
            )) {
          throw const FormatException('Invalid assistant change.');
        }
        final add = change['add'],
            remove = change['remove'],
            move = change['move'];
        final dayNumber = change['day'];
        if ([add, remove, move].any(
              (value) => value != null && (value is! String || value.isEmpty),
            ) ||
            add == null && remove == null && move == null ||
            move != null &&
                (add != null || remove != null || dayNumber == null) ||
            dayNumber != null &&
                (dayNumber is! int || move == null && add == null)) {
          throw const FormatException('Invalid assistant change.');
        }
        final selections = [
          for (final choice in saved) {...choice},
        ];
        final stops = (state['route']?['optimized_places'] as List? ?? [])
            .cast<Map>();
        Map<String, dynamic> editable(String placeId) {
          final selected = selections
              .where((choice) => choice['place_id'] == placeId)
              .firstOrNull;
          if (selected == null ||
              selected['is_locked'] == true ||
              selected['must_visit'] == true ||
              selected['assignment_mode'] == 'LOCKED' ||
              stops.any(
                (stop) =>
                    stop['place_id'] == placeId && stop['status'] != 'PLANNED',
              )) {
            throw StateError(
              'This stop has a protected selection or recorded visit.',
            );
          }
          return selected;
        }

        if (remove is String) selections.remove(editable(remove));
        Map<String, dynamic>? affected;
        if (move is String) affected = editable(move);
        if (add is String) {
          if (saved.any((choice) => choice['place_id'] == add)) {
            throw StateError('This place is already selected.');
          }
          final place = await packs.getPlace(trip['city_id'] as String, add);
          if (place == null) {
            throw StateError(
              'The proposed place is unavailable on this device.',
            );
          }
          affected = newSelection(place);
          selections.add(affected);
        }
        if (dayNumber is int && affected != null) {
          final day = days
              .where((day) => day['day_number'] == dayNumber)
              .firstOrNull;
          if (day == null ||
              const {'REST', 'TRAVEL'}.contains(day['day_type'])) {
            throw StateError('Choose an active sightseeing day.');
          }
          affected.addAll({
            'assignment_mode': 'LOCKED',
            'assigned_day_id': day['id'],
          });
          assignment(affected);
        }
        final route = LocalItineraryPlanner.plan({
          ...state,
          'saved': selections,
        });
        final scheduled = (route['optimized_places'] as List).cast<Map>();
        if (affected != null &&
            !scheduled.any(
              (stop) =>
                  stop['place_id'] == (move ?? add) &&
                  (dayNumber == null || stop['day_number'] == dayNumber),
            )) {
          throw StateError(
            'The proposed visit does not fit the trip’s hours and travel constraints.',
          );
        }
        final protected = saved
            .where(
              (choice) =>
                  choice['is_locked'] == true ||
                  choice['must_visit'] == true ||
                  choice['assignment_mode'] == 'LOCKED',
            )
            .map((choice) => choice['place_id'])
            .toSet();
        if (stops.any(
          (stop) =>
              protected.contains(stop['place_id']) &&
              !scheduled.any(
                (next) =>
                    next['place_id'] == stop['place_id'] &&
                    next['day_number'] == stop['day_number'],
              ),
        )) {
          throw StateError('This change would displace a protected stop.');
        }
        return (route: route, selections: selections);
      }

      if (action.isEmpty) {
        if (method == 'PATCH') {
          if (body['city_id'] != null && body['city_id'] != trip['city_id']) {
            throw StateError(
              'Create a new trip to change its offline destination.',
            );
          }
          final count = body['days'] as int? ?? days.length;
          if (count < 1 || count > 30) {
            throw const FormatException('Invalid trip length');
          }
          if (count < days.length &&
              ((state['route']?['optimized_places'] as List? ?? []).any(
                    (p) => p['day_number'] > count,
                  ) ||
                  saved.any(
                    (s) =>
                        s['assigned_day_id'] != null &&
                        !days
                            .take(count)
                            .any((d) => d['id'] == s['assigned_day_id']),
                  ))) {
            throw StateError(
              'Remove scheduled or locked places before shortening this trip.',
            );
          }
          trip.addAll(body);
          trip['preferences'] = [
            ...?body['preferences'] as List?,
            ...?body['purposes'] as List?,
          ];
          final start = DateTime.parse(trip['start_date'] as String);
          final newDays = [
            for (var i = 0; i < count; i++)
              {
                ...(i < days.length
                    ? days[i]
                    : {
                        'id': '$id:day:${i + 1}',
                        'trip_id': id,
                        'day_number': i + 1,
                        'day_type': 'FULL_DAY',
                        'start_time': '09:00',
                        'end_time': '19:00',
                      }),
                'date': start
                    .add(Duration(days: i))
                    .toIso8601String()
                    .split('T')
                    .first,
              },
          ];
          state['days'] = newDays;
          state['stale'] = true;
        }
        result = trip;
      } else if (action == 'start-location') {
        trip.addAll(body);
        state['stale'] = true;
        result = trip;
      } else if (action == 'days') {
        result = days;
      } else if (action.startsWith('days/')) {
        final number = int.tryParse(action.split('/').last);
        final day = days.where((d) => d['day_number'] == number).firstOrNull;
        if (day == null) {
          return const LocalResponse({'detail': 'Trip day not found.'}, 404);
        }
        final proposed = {...day, ...body};
        if (saved.any((s) => s['assigned_day_id'] == day['id']) &&
            (proposed['day_type'] == 'REST' ||
                LocalItineraryPlanner.minute(proposed['end_time'], 1140) <=
                    LocalItineraryPlanner.minute(
                      proposed['start_time'],
                      540,
                    ))) {
          throw StateError('This day has locked places.');
        }
        day.addAll(body);
        state['stale'] = true;
        result = day;
      } else if (action == 'saved-places' && method == 'POST') {
        if (saved.any((s) => s['place_id'] == body['place_id'])) {
          throw StateError('This place is already saved.');
        }
        final place = await packs.getPlace(
          trip['city_id'] as String,
          body['place_id'] as String,
        );
        if (place == null) {
          return const LocalResponse({
            'detail': 'Offline place not found.',
          }, 404);
        }
        final selection = <String, dynamic>{
          ...newSelection(place),
          ...body,
          'place': place,
        };
        assignment(selection);
        saved.add(selection);
        state['stale'] = true;
        result = selection;
        status = 201;
      } else if (action == 'saved-places') {
        await refreshPlaces();
        result = saved;
      } else if (action == 'saved-places/reorder') {
        for (final item in body['places'] as List) {
          saved.firstWhere(
            (s) => s['place_id'] == item['place_id'],
          )['custom_order'] = item['custom_order'];
        }
        saved.sort(
          (a, b) =>
              (a['custom_order'] as int).compareTo(b['custom_order'] as int),
        );
        state['stale'] = true;
        result = saved;
      } else if (action.startsWith('saved-places/')) {
        final pid = action.split('/').last;
        final selection = saved.where((s) => s['place_id'] == pid).firstOrNull;
        if (selection == null) {
          return const LocalResponse({'detail': 'Saved place not found.'}, 404);
        }
        if (method == 'DELETE') {
          saved.remove(selection);
          status = 204;
        } else {
          final proposed = {...selection, ...body};
          assignment(proposed);
          selection.addAll(proposed);
          result = selection;
        }
        state['stale'] = true;
      } else if (action == 'optimize-route' || action == 'replan-apply') {
        if (body['assistant_change'] != null && action != 'replan-apply') {
          throw const FormatException(
            'Review an assistant change before applying it.',
          );
        }
        final change = await propose();
        final proposed = change.route;
        final reviewed = body['local_preview_token'];
        if (action == 'replan-apply' &&
            (reviewed != null || body['assistant_change'] != null) &&
            reviewed != previewToken(proposed)) {
          return const LocalResponse({
            'detail': 'This itinerary changed. Open a new replan preview before applying it.',
          }, 409);
        }
        state['saved'] = change.selections;
        state['route'] = proposed;
        state['route']['pack_version'] = packVersion;
        state['stale'] = false;
        result = state['route'];
      } else if (action == 'itinerary') {
        result = state['route'] == null
            ? {
                'trip_id': id,
                'optimized_places': [],
                'total_days': days.length,
                'total_distance': 0,
                'total_travel_time_minutes': 0,
              }
            : {
                ...state['route'] as Map,
                'route_geometry': LocalItineraryPlanner.geometry(state),
              };
      } else if (action == 'route-geometry') {
        result = LocalItineraryPlanner.geometry(state);
      } else if (action == 'replan-impact') {
        result = {
          'trip_id': id,
          'is_stale': state['stale'],
          'requires_replan_preview': state['stale'],
          'reasons': [],
          'summary': 'Offline trip uses bundled city data.',
        };
      } else if (action == 'replan-preview') {
        final proposed = (await propose()).route;
        Map<Object?, Map> activeByPlace(Object? route) => {
          for (final stop
              in ((route as Map?)?['optimized_places'] as List? ?? [])
                  .cast<Map>())
            if (!const {'SKIPPED', 'MISSED'}.contains(stop['status']))
              stop['place_id']: stop,
        };
        final previous = activeByPlace(state['route']);
        final next = activeByPlace(proposed);
        result = {
          ...proposed,
          'local_preview_token': previewToken(proposed),
          'is_stale': state['stale'],
          'summary': 'Preview uses approximate local travel times.',
          'added_places': [
            for (final entry in next.entries)
              if (!previous.containsKey(entry.key)) entry.value['name'],
          ],
          'removed_places': [
            for (final entry in previous.entries)
              if (!next.containsKey(entry.key)) entry.value['name'],
          ],
          'moved_places': [
            for (final entry in next.entries)
              if (previous[entry.key] case final old?)
                if (old['day_number'] != entry.value['day_number'] ||
                    old['planned_arrival_time'] !=
                        entry.value['planned_arrival_time'])
                  {
                    'place_id': entry.key,
                    'name': entry.value['name'],
                    'from_day': old['day_number'],
                    'to_day': entry.value['day_number'],
                    'from_time': old['planned_arrival_time'],
                    'to_time': entry.value['planned_arrival_time'],
                  },
          ],
          'travel_time_delta_minutes':
              (proposed['total_travel_time_minutes'] as int) -
              (state['route']?['total_travel_time_minutes'] as int? ?? 0),
          'proposed_itinerary': proposed['optimized_places'],
        };
        changed = packChanged;
      } else if (action.startsWith('itinerary/stops/') ||
          action.startsWith('itinerary/places/')) {
        final stops = (state['route']?['optimized_places'] as List? ?? [])
            .cast<Map<String, dynamic>>();
        final field = action.startsWith('itinerary/stops/') ? 'id' : 'place_id';
        final stop = stops
            .where((p) => p[field] == action.split('/').last)
            .firstOrNull;
        if (stop == null) {
          return const LocalResponse({
            'detail': 'Itinerary stop not found.',
          }, 404);
        }
        if (['COMPLETED', 'SKIPPED'].contains(stop['status']) ||
            !['COMPLETED', 'MISSED', 'SKIPPED'].contains(body['status'])) {
          throw StateError('Invalid stop status transition.');
        }
        if (stop['status'] == 'MISSED' && body['status'] != 'SKIPPED') {
          throw StateError('A missed stop may be skipped or moved.');
        }
        stop['status'] = body['status'];
        result = stop;
      } else if (action == 'itinerary/move-place') {
        final stops = (state['route']?['optimized_places'] as List? ?? [])
            .cast<Map<String, dynamic>>();
        final stop = stops
            .where((p) => p['place_id'] == body['place_id'])
            .firstOrNull;
        final target = days
            .where(
              (d) =>
                  d['id'] == body['target_day_id'] ||
                  d['day_number'] == body['target_day_number'],
            )
            .firstOrNull;
        if (stop == null ||
            target == null ||
            target['day_type'] == 'REST' ||
            ['COMPLETED', 'SKIPPED'].contains(stop['status']) ||
            stop['day_number'] == target['day_number']) {
          throw StateError('Choose a different active day for this place.');
        }
        final draft = Map<String, dynamic>.from(
          jsonDecode(jsonEncode(state)) as Map,
        );
        (draft['route']['optimized_places'] as List).removeWhere(
          (p) => p['place_id'] == body['place_id'],
        );
        final selection = (draft['saved'] as List).firstWhere(
          (s) => s['place_id'] == body['place_id'],
        );
        selection['assignment_mode'] = 'LOCKED';
        selection['assigned_day_id'] = target['id'];
        final proposed = LocalItineraryPlanner.plan(
          draft,
          affectedDays: {
            stop['day_number'] as int,
            target['day_number'] as int,
          },
        );
        final expected =
            stops
                .where(
                  (s) =>
                      [
                        stop['day_number'],
                        target['day_number'],
                      ].contains(s['day_number']) &&
                      s['status'] == 'PLANNED',
                )
                .map((s) => s['place_id'])
                .toSet()
              ..add(body['place_id']);
        final actual = (proposed['optimized_places'] as List)
            .map((s) => s['place_id'])
            .toSet();
        if (!actual.containsAll(expected)) {
          return const LocalResponse({
            'success': false,
            'reason': 'TARGET_DAY_INFEASIBLE',
          });
        }
        state['saved'] = draft['saved'];
        state['route'] = proposed;
        state['route']['pack_version'] = packVersion;
        state['stale'] = false;
        result = {
          'success': true,
          'trip_id': id,
          'place_id': body['place_id'],
          'source_day_number': stop['day_number'],
          'target_day_number': target['day_number'],
          'source_itinerary': (proposed['optimized_places'] as List)
              .where((p) => p['day_number'] == stop['day_number'])
              .toList(),
          'target_itinerary': (proposed['optimized_places'] as List)
              .where((p) => p['day_number'] == target['day_number'])
              .toList(),
          'updated_itinerary': proposed,
        };
      } else if (action == 'weather-advisories') {
        result = {
          'trip_id': id,
          'status': 'weather_unavailable',
          'advisories': [],
        };
      } else if (action == 'ignore-weather') {
        result = {'success': true};
      } else {
        return const LocalResponse({
          'detail': 'This action is unavailable for offline trips.',
        }, 422);
      }
      if (changed) {
        mutated = true;
        state['_library'] = {
          ...?state['_library'] as Map<String, dynamic>?,
          'dirty': true,
        };
        await txn.update(
          'trips',
          {'payload': jsonEncode(state)},
          where: 'id = ?',
          whereArgs: [id],
        );
      }
      return LocalResponse(result, status);
    });
    if (mutated) changes.add(this);
    return response;
  }

  Future<void> close() async {
    if (_opening != null) await (await _opening!).close();
    _opening = null;
  }
}
