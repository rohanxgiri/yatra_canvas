import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:yatra_canvas/models/place_image.dart';
import 'package:yatra_canvas/services/city_pack_repository.dart';
import 'package:yatra_canvas/services/hybrid_city_repository.dart';
import 'package:yatra_canvas/services/local_first_client.dart';
import 'package:yatra_canvas/services/offline_map_repository.dart';
import 'package:yatra_canvas/services/persistent_place_images.dart';

http.Response jsonResponse(Object body, {int status = 200}) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json'},
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  late Directory directory;
  late CityPackRepository packs;
  setUp(() async {
    directory = await Directory.systemTemp.createTemp('yatra-hybrid-');
    packs = CityPackRepository(
      factory: databaseFactoryFfi,
      directory: directory.path,
    );
  });
  tearDown(() async {
    await packs.close();
    await directory.delete(recursive: true);
  });

  test('renders pack first, merges exact identity, retains online additions after restart', () async {
    final base = (await packs.getCityPlaces(
      'jaipur',
      query: 'Hawa Mahal',
      limit: 10,
    )).firstWhere((place) => place['name'] == 'Hawa Mahal Jaipur');
    final requests = <String>[];
    final network = MockClient((request) async {
      requests.add(request.url.path);
      if (request.url.path == '/cities/resolve') {
        return jsonResponse({'id': 'backed-city'});
      }
      if (request.url.path == '/cities/backed-city/recommendations') {
        return jsonResponse([
          {
            'id': 'remote-hawa',
            'name': 'Hawa Mahal',
            'category': base['category'],
            'latitude': base['latitude'],
            'longitude': base['longitude'],
            'description': 'Provider text',
            'image': {'status': 'not_found'},
          },
          {
            'id': 'remote-nearby',
            'name': 'Separate Test Gallery',
            'category': 'heritage',
            'latitude': base['latitude'],
            'longitude': base['longitude'],
            'website': 'https://example.org/gallery',
            'image': {'status': 'not_found'},
          },
        ]);
      }
      return jsonResponse({}, status: 503);
    });
    final client = LocalFirstClient(network: network, packs: packs);
    final uri = Uri.parse('https://test.invalid/cities/jaipur/recommendations');
    final profile = {
      'categories': ['heritage', base['category']],
      'limit': 10,
    };
    final response = await client.post(uri, body: jsonEncode(profile));
    expect(response.statusCode, 200);
    expect(response.body, isNot(contains('Separate Test Gallery')));
    await client.hybrid.refresh(uri.origin, 'jaipur', profile);
    expect(
      requests.where((path) => path == '/cities/backed-city/recommendations'),
      hasLength(1),
    );
    final matches = await client.hybrid.searchLocal('jaipur', 'Hawa Mahal', 10);
    expect(
      matches
          .where((place) => (place['name'] as String).startsWith('Hawa Mahal'))
          .single['id'],
      base['id'],
    );
    final saved = (await packs.runtimePlaces('jaipur')).single;
    expect(saved['name'], 'Separate Test Gallery');
    expect(await packs.getPlace('jaipur', saved['id'] as String), saved);
    expect(
      (await packs.getPlace('jaipur', base['id'] as String))?['description'],
      base['description'] ?? 'Provider text',
    );
    await packs.saveAssistantTurn('guest:jaipur', {
      'question': 'What can I visit?',
      'answer': 'A saved answer',
    });
    await packs.close();
    packs = CityPackRepository(
      factory: databaseFactoryFfi,
      directory: directory.path,
    );
    final offline = HybridCityRepository(
      packs,
      MockClient((_) async => throw StateError('Offline')),
    );
    expect(
      (await offline.searchLocal(
        'jaipur',
        'Separate Test Gallery',
        10,
      )).single['id'],
      saved['id'],
    );
    expect(
      (await packs.assistantHistory('guest:jaipur')).single['answer'],
      'A saved answer',
    );
    expect(await packs.assistantHistory('other-account:jaipur'), isEmpty);
    client.close();
  });

  test(
    'provider errors retain available data and back off repeated requests',
    () async {
      var calls = 0;
      final hybrid = HybridCityRepository(
        packs,
        MockClient((_) async {
          calls++;
          return http.Response('', 429, headers: {'retry-after': '120'});
        }),
      );
      const profile = {
        'categories': ['heritage'],
      };
      await hybrid.refresh('https://test.invalid', 'jaipur', profile);
      await hybrid.refresh('https://test.invalid', 'jaipur', profile);
      expect(calls, 1);
      expect(hybrid.status.value['jaipur'], CitySyncState.providerUnavailable);
      expect(
        (await hybrid.recommendations('jaipur', ['heritage'])).places,
        isNotEmpty,
      );
    },
  );

  test('assistant removal changes neither the selection nor plan until a current preview is confirmed', () async {
    final trips = OfflineTripStore(
      factory: databaseFactoryFfi,
      directory: directory.path,
    );
    addTearDown(trips.close);
    final trip = await trips.create({
      'request_id': 'phase-eight-confirm',
      'city_id': 'jaipur',
      'start_latitude': 26.9239,
      'start_longitude': 75.8267,
      'start_date': '2026-11-24',
      'days': 1,
    }, packs);
    final id = trip['trip_id'] as String;
    final client = LocalFirstClient(
      packs: packs,
      trips: trips,
      network: MockClient((_) async => throw StateError('Offline')),
      allowEnrichment: false,
    );
    addTearDown(client.close);
    Future<http.Response> post(
      String path, [
      Map<String, dynamic> payload = const {},
    ]) => client.post(
      Uri.parse('https://test.invalid/trips/$id/$path'),
      body: jsonEncode(payload),
    );
    Future<List> selected() async => jsonDecode(
      (await client.get(
        Uri.parse('https://test.invalid/trips/$id/saved-places'),
      )).body,
    ) as List;
    final placeId = (await packs.getCityPlaces(
      'jaipur',
      query: 'Jantar Mantar',
    )).first['id'];
    expect((await post('saved-places', {'place_id': placeId})).statusCode, 201);
    expect((await post('optimize-route')).statusCode, 200);
    final body = {
      'assistant_change': {'remove': placeId},
    };
    final preview = await post('replan-preview', body);
    expect(preview.statusCode, 200);
    expect((jsonDecode(preview.body) as Map)['removed_places'], isNotEmpty);
    expect(await selected(), hasLength(1));
    expect((await post('replan-apply', body)).statusCode, 409);
    expect(await selected(), hasLength(1));
    final token = (jsonDecode(preview.body) as Map)['local_preview_token'];
    final confirmed = await post('replan-apply', {
      ...body,
      'local_preview_token': token,
    });
    expect(confirmed.statusCode, 200);
    expect(await selected(), isEmpty);
  });

  test('all six shipped street maps verify and a damaged installation can be restored', () async {
    final maps = OfflineMapRepository(directory: directory);
    final regions = await maps.bundled();
    expect(regions.keys.toSet(), (await packs.index).keys.toSet());
    for (final region in regions.values) {
      final installed = await maps.install(region);
      expect(installed.lines['major'], isNotEmpty);
      expect(
        (await maps.load(region.cityId))?.region.checksum,
        region.checksum,
      );
    }
    final jaipur = regions['jaipur']!;
    final file = File('${directory.path}/${jaipur.fileName}');
    await file.writeAsString('damaged');
    expect((await maps.load('jaipur'))?.region.checksum, jaipur.checksum);
    await maps.remove('jaipur');
    expect(await maps.load('jaipur'), isNull);
    final repaired = await maps.install(jaipur);
    expect(repaired.lines['local'], isNotEmpty);
    expect(await file.length(), jaipur.size);
  });

  test('licensed verified photo stays readable using a new cache without internet', () async {
    const image = PlaceImageData(
      provider: 'wikimedia',
      status: 'resolved',
      url: 'https://upload.wikimedia.org/wikipedia/commons/sample.webp',
      sourceUrl: 'https://commons.wikimedia.org/wiki/File:Sample.webp',
      author: 'Fixture author',
      license: 'CC BY-SA 4.0',
    );
    final data = await File(
      'assets/city_packs/jaipur/images/yc_in_rj_jaipur_hawa_mahal/primary.webp',
    ).readAsBytes();
    var calls = 0;
    final store = PersistentPlaceImages(
      directory: directory,
      client: MockClient((_) async {
        calls++;
        return http.Response.bytes(
          data,
          200,
          headers: {'content-type': 'image/webp'},
        );
      }),
    );
    final downloads = await Future.wait([store.get(image), store.get(image)]);
    expect(downloads.map((file) => file?.path).toSet(), hasLength(1));
    expect(downloads.first, isNotNull);
    expect(calls, 1);
    final offline = PersistentPlaceImages(
      directory: directory,
      client: MockClient((_) async => throw StateError('Offline')),
    );
    expect(await (await offline.get(image))?.length(), data.length);
    expect((await offline.usage()).count, 1);
  });
}
