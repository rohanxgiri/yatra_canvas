import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:yatra_canvas/models/trip_draft.dart';
import 'package:yatra_canvas/services/account_library_repository.dart';
import 'package:yatra_canvas/services/city_pack_repository.dart';
import 'package:yatra_canvas/services/local_first_client.dart';
import 'package:yatra_canvas/services/trip_library_service.dart';

import 'offline_city_pack_test.dart' show FileAssets;
import 'support/auth_fakes.dart';

class BackupServer {
  final rows = <String, Map<String, dynamic>>{};
  int writes = 0;
  Future<http.Response> request(http.Request request) async {
    final segments = request.url.pathSegments;
    if (segments.last == 'backup') {
      final id = segments[segments.length - 2];
      if (request.method == 'PUT') {
        final body = jsonDecode(request.body) as Map;
        if ((rows[id]?['revision'] ?? 0) != body['expected_revision']) {
          return http.Response('{}', 409);
        }
        writes++;
        rows[id] = {
          'payload': body['payload'],
          'revision': (rows[id]?['revision'] as int? ?? 0) + 1,
          'state': rows[id]?['state'] ?? 'active',
          'title': rows[id]?['title'],
        };
        return http.Response(
          jsonEncode({...rows[id]!}..remove('payload')),
          200,
        );
      }
      return http.Response(
        jsonEncode(rows[id]),
        rows.containsKey(id) ? 200 : 404,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    }
    if (request.method == 'PATCH') {
      final row = rows[segments.last]!;
      final body = jsonDecode(request.body) as Map;
      if (row['revision'] != body['expected_revision']) {
        return http.Response('{}', 409);
      }
      row.addAll({...body}..remove('expected_revision'));
      row['revision'] = (row['revision'] as int) + 1;
      return http.Response(jsonEncode({...row}..remove('payload')), 200);
    }
    return http.Response(
      jsonEncode({
        'items': [
          for (final row in rows.entries)
            {
              'id': row.key,
              'kind': 'offline',
              'trip': row.value['payload']['trip'],
              'revision': row.value['revision'],
              'state': row.value['state'],
              'title': row.value['title'],
            },
        ],
        'has_more': false,
        'next_offset': rows.length,
      }),
      200,
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  late Directory root;
  late CityPackRepository packs;
  late OfflineTripStore first, second;
  setUp(() async {
    root = await Directory.systemTemp.createTemp('yatra-library-');
    await Directory('${root.path}/second').create();
    packs = CityPackRepository(
      bundle: FileAssets(),
      factory: databaseFactoryFfi,
      directory: root.path,
    );
    first = OfflineTripStore(
      factory: databaseFactoryFfi,
      directory: root.path,
      accountId: 'test-USER',
    );
    second = OfflineTripStore(
      factory: databaseFactoryFfi,
      directory: '${root.path}/second',
      accountId: 'test-USER',
    );
  });
  tearDown(() async {
    await first.close();
    await second.close();
    await packs.close();
    await root.delete(recursive: true);
  });

  Future<String> create(OfflineTripStore store) async {
    final city = (await packs.searchCities('Jaipur')).single;
    final response = await store.create({
      'request_id': TripDraft().creationRequestId,
      'city_id': city['id'],
      'trip_name': 'Family Jaipur plan',
      'start_date': '2026-12-01',
      'end_date': '2026-12-01',
      'days': 1,
      'arrival_place': 'Hotel',
      'start_location_type': 'hotel',
      'start_location_name': 'Hotel',
      'start_latitude': 26.9,
      'start_longitude': 75.8,
      'purposes': ['Nature'],
      'preferences': ['Balanced'],
    }, packs);
    final id = response['trip_id'] as String;
    final places = await packs.getCityPlaces(city['id'] as String, limit: 1);
    await store.handle(id, 'saved-places', 'POST', {
      'place_id': places.first['id'],
      'notes': 'Original note',
      'assignment_mode': 'LOCKED',
      'assigned_day_id': '$id:day:1',
    }, packs);
    await store.handle(id, 'optimize-route', 'POST', {}, packs);
    return id;
  }

  test('device plan backs up and reopens on another SQLite store', () async {
    final auth = testAuth();
    addTearDown(auth.dispose);
    await auth.login('email', 'secret');
    final server = BackupServer();
    final a = TripLibraryService(
      auth: auth,
      device: first,
      packs: packs,
      repository: AccountLibraryRepository(
        auth: auth,
        client: MockClient(server.request),
      ),
    );
    final b = TripLibraryService(
      auth: auth,
      device: second,
      packs: packs,
      repository: AccountLibraryRepository(
        auth: auth,
        client: MockClient(server.request),
      ),
    );
    addTearDown(a.close);
    addTearDown(b.close);
    final id = await create(first);
    final original = await first.exportTrip(id);
    expect(original!['dirty'], isTrue);
    await a.backUpDeviceTrips();
    expect(a.backupWarning, isNull);
    expect((await first.exportTrip(id))!['dirty'], isFalse);
    final row = (await b.page())['items'][0] as Map<String, dynamic>;
    final restored = await b.open(row);
    expect(restored.tripId, id);
    expect(restored.title, 'Family Jaipur plan');
    final imported = await second.exportTrip(id);
    expect(imported!['payload']['days'], original['payload']['days']);
    expect(imported['payload']['saved'], original['payload']['saved']);
    expect(imported['payload']['route'], original['payload']['route']);
    expect(imported['dirty'], isFalse);
    final placeId = original['payload']['saved'][0]['place_id'];
    await first.handle(id, 'saved-places/$placeId', 'PATCH', {
      'notes': 'New account note',
    }, packs);
    await a.backUpDeviceTrips();
    final latest = (await b.page())['items'][0] as Map<String, dynamic>;
    await b.change(latest, {'title': 'Renamed on another device'});
    expect(
      (await second.exportTrip(id))!['revision'],
      1,
      reason: 'A header rename must not acknowledge a stale snapshot',
    );
    await b.open((await b.page())['items'][0] as Map<String, dynamic>);
    expect(
      (await second.exportTrip(id))!['payload']['saved'][0]['notes'],
      'New account note',
    );
    await second.close();
    second = OfflineTripStore(
      factory: databaseFactoryFfi,
      directory: '${root.path}/second',
      accountId: 'test-USER',
    );
    expect((await second.listTrips()).single.tripId, id);
  });

  test(
    'competing device changes keep both versions and allow explicit recovery',
    () async {
      final auth = testAuth();
      addTearDown(auth.dispose);
      await auth.login('email', 'secret');
      final server = BackupServer();
      final a = TripLibraryService(
        auth: auth,
        device: first,
        packs: packs,
        repository: AccountLibraryRepository(
          auth: auth,
          client: MockClient(server.request),
        ),
      );
      final b = TripLibraryService(
        auth: auth,
        device: second,
        packs: packs,
        repository: AccountLibraryRepository(
          auth: auth,
          client: MockClient(server.request),
        ),
      );
      addTearDown(a.close);
      addTearDown(b.close);
      final id = await create(first);
      await a.backUpDeviceTrips();
      await b.open((await b.page())['items'][0] as Map<String, dynamic>);
      final placeId = (await first.exportTrip(
        id,
      ))!['payload']['saved'][0]['place_id'];
      await first.handle(id, 'saved-places/$placeId', 'PATCH', {
        'notes': 'Account change',
      }, packs);
      await second.handle(id, 'saved-places/$placeId', 'PATCH', {
        'notes': 'Second device change',
      }, packs);
      await a.backUpDeviceTrips();
      await b.backUpDeviceTrips();
      expect(b.backupWarning, contains('newer account version'));
      expect((await second.exportTrip(id))!['dirty'], isTrue);
      final row = (await b.page())['items'][0] as Map<String, dynamic>;
      await expectLater(
        b.change(row, {'title': 'Conflicting rename'}),
        throwsA(
          isA<LibraryFailure>().having((e) => e.conflict, 'conflict', isTrue),
        ),
      );
      await expectLater(
        b.open(row),
        throwsA(
          isA<LibraryFailure>().having((e) => e.conflict, 'conflict', isTrue),
        ),
      );
      final copy = await b.duplicate(row);
      final copyState = await second.exportTrip(copy);
      expect(
        copyState!['payload']['saved'][0]['notes'],
        'Second device change',
      );
      expect(
        copyState['payload']['saved'][0]['assigned_day_id'],
        '$copy:day:1',
      );
      expect(copyState['payload']['route'], isNull);
      await b.open(row, useAccountCopy: true);
      expect(
        (await second.exportTrip(id))!['payload']['saved'][0]['notes'],
        'Account change',
      );
      expect(
        (await second.exportTrip(copy))!['payload']['saved'][0]['notes'],
        'Second device change',
      );
    },
  );

  test('guest records are never adopted into the signed in account', () async {
    final auth = testAuth();
    addTearDown(auth.dispose);
    await auth.login('email', 'secret');
    final guest = OfflineTripStore(
      factory: databaseFactoryFfi,
      directory: root.path,
    );
    addTearDown(guest.close);
    final id = await create(guest);
    final server = BackupServer();
    final service = TripLibraryService(
      auth: auth,
      device: guest,
      packs: packs,
      repository: AccountLibraryRepository(
        auth: auth,
        client: MockClient(server.request),
      ),
    );
    addTearDown(service.close);
    await service.backUpDeviceTrips();
    expect(server.writes, 0);
    expect((await guest.exportTrip(id))!['dirty'], isTrue);
  });
}
