import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:yatra_canvas/models/library_controller.dart';
import 'package:yatra_canvas/models/yatra_session.dart';
import 'package:yatra_canvas/services/account_library_repository.dart';

import 'support/auth_fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    YatraSession.instance.signOut();
    FlutterSecureStorage.setMockInitialValues({});
  });
  test('guest favorites persist and rapid changes serialize', () async {
    final auth = testAuth()..enterGuest();
    addTearDown(auth.dispose);
    final controller = LibraryController(auth: auth);
    await controller.restore();
    final values = await Future.wait([
      controller.toggleFavorite('Jaipur'),
      controller.toggleFavorite('Udaipur'),
    ]);
    expect(values, [null, null], reason: YatraSession.instance.libraryStatus);
    expect(YatraSession.instance.favorites, {'Jaipur', 'Udaipur'});
    YatraSession.instance.favorites.clear();
    await LibraryController(auth: auth).restore();
    expect(YatraSession.instance.favorites, {'Jaipur', 'Udaipur'});
  });

  test(
    'account preferences restore and failed save retains previous value',
    () async {
      final auth = testAuth();
      addTearDown(auth.dispose);
      await auth.login('email', 'secret');
      var fail = false;
      final repository = AccountLibraryRepository(
        auth: auth,
        client: MockClient((r) async {
          if (fail) return http.Response('{}', 500);
          return http.Response(
            jsonEncode({
              'favorites': ['Jaipur'],
              'interests': ['Nature'],
              'pace': 'Relaxed',
              'revision': 4,
            }),
            200,
          );
        }),
      );
      addTearDown(repository.close);
      final store = MemorySessionStore();
      final controller = LibraryController(
        auth: auth,
        repository: repository,
        stores: (_) => store,
      );
      await controller.restore();
      expect(YatraSession.instance.pace, 'Relaxed');
      expect(YatraSession.instance.interests, {'Nature'});
      expect(jsonDecode(store.value!)['revision'], 4);
      fail = true;
      expect(await controller.update({'pace': 'Packed'}), isNotNull);
      expect(YatraSession.instance.pace, 'Relaxed');
      expect(YatraSession.instance.favorites, {'Jaipur'});
    },
  );

  test(
    'late account response cannot replace preferences after logout',
    () async {
      final auth = testAuth();
      addTearDown(auth.dispose);
      await auth.login('email', 'secret');
      final response = Completer<http.Response>();
      final repository = AccountLibraryRepository(
        auth: auth,
        client: MockClient((_) => response.future),
      );
      addTearDown(repository.close);
      final controller = LibraryController(
        auth: auth,
        repository: repository,
        stores: (_) => MemorySessionStore(),
      );
      final pending = controller.restore();
      await Future<void>.delayed(Duration.zero);
      await auth.logout();
      response.complete(
        http.Response(
          '{"favorites":["Secret city"],"pace":"Packed","revision":1}',
          200,
        ),
      );
      await pending;
      expect(YatraSession.instance.favorites, isEmpty);
      expect(auth.signedIn, isFalse);
    },
  );

  test('refresh waits for an account preference save', () async {
    final auth = testAuth();
    addTearDown(auth.dispose);
    await auth.login('email', 'secret');
    var gets = 0;
    var value = <String, dynamic>{
      'favorites': [],
      'interests': [],
      'pace': 'Balanced',
      'revision': 0,
    };
    final saved = Completer<http.Response>();
    final repo = AccountLibraryRepository(
      auth: auth,
      client: MockClient((request) async {
        if (request.method == 'PATCH') return saved.future;
        gets++;
        return http.Response(jsonEncode(value), 200);
      }),
    );
    addTearDown(repo.close);
    final controller = LibraryController(
      auth: auth,
      repository: repo,
      stores: (_) => MemorySessionStore(),
    );
    await controller.restore();
    final mutation = controller.update({'pace': 'Relaxed'});
    await Future<void>.delayed(Duration.zero);
    final refresh = controller.restore(refresh: true);
    await Future<void>.delayed(Duration.zero);
    expect(gets, 1);
    value = {...value, 'pace': 'Relaxed', 'revision': 1};
    saved.complete(http.Response(jsonEncode(value), 200));
    expect(await mutation, isNull);
    await refresh;
    expect(gets, 2);
    expect(YatraSession.instance.pace, 'Relaxed');
  });
}
