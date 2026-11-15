import 'dart:async';
import 'dart:convert';

import '../services/account_library_repository.dart';
import '../services/auth_repository.dart';
import 'auth_controller.dart';
import 'yatra_session.dart';

/// One serialized preference writer; cache keys never cross account boundaries.
class LibraryController {
  LibraryController({
    required this.auth,
    AccountLibraryRepository? repository,
    SessionStore Function(String)? stores,
  }) : repository = repository ?? AccountLibraryRepository(auth: auth),
       stores = stores ?? ((key) => SecureSessionStore(key: key));
  static final instance = LibraryController(auth: AuthController.instance);
  final AuthController auth;
  final AccountLibraryRepository repository;
  final SessionStore Function(String) stores;
  final _cache = <String, SessionStore>{};
  Future<void> _tail = Future.value();
  int _revision = 0;
  int? _loadedGeneration;
  Future<void>? _restoring;
  YatraSession get session => YatraSession.instance;
  String get scope => auth.session?.user.id ?? 'guest';
  SessionStore get store =>
      _cache.putIfAbsent(scope, () => stores('yatracanvas.library.v1.$scope'));
  bool get onlineAccount => auth.signedIn && !auth.isAdmin;

  Future<void> restore({bool refresh = false}) {
    final pending = _tail.then((_) => _ensureRestored(refresh: refresh));
    _tail = pending.catchError((Object _) {});
    return pending;
  }

  Future<void> _ensureRestored({bool refresh = false}) {
    if (_restoring != null) {
      return _restoring!.then(
        (_) => _loadedGeneration == auth.generation
            ? Future<void>.value()
            : _ensureRestored(refresh: refresh),
      );
    }
    if (!refresh && _loadedGeneration == auth.generation) return Future.value();
    _restoring = _restore().whenComplete(() => _restoring = null);
    return _restoring!;
  }

  Future<void> _restore() async {
    final generation = auth.generation;
    final cache = store;
    _revision = 0;
    try {
      final raw = await cache.read();
      if (auth.generation != generation) return;
      if (raw != null) {
        final value = Map<String, dynamic>.from(jsonDecode(raw) as Map);
        _revision = value['revision'] as int? ?? 0;
        session.applyLibrary(
          value,
          status: onlineAccount
              ? 'Showing device cache. Checking your account…'
              : 'Saved on this device.',
        );
      }
    } catch (_) {
      /* A cache failure never blocks guest planning. */
    }
    if (auth.generation != generation) return;
    if (onlineAccount) {
      try {
        final value = await repository.request('preferences');
        if (auth.generation != generation) return;
        _revision = value['revision'] as int;
        session.applyLibrary(value, status: 'Saved to your account.');
        try {
          await cache.write(jsonEncode(value));
        } catch (_) {
          session.libraryStatus =
              'Saved to account. Device cache is unavailable.';
        }
      } catch (error) {
        if (auth.generation == generation) {
          session.applyLibrary(
            session.library,
            status: 'Using device preferences. $error',
          );
        }
      }
    }
    if (auth.generation == generation) _loadedGeneration = generation;
  }

  Future<String?> update(
    Map<String, dynamic> changes, {
    Map<String, dynamic> Function(Map<String, dynamic>)? transform,
  }) {
    final result = Completer<String?>();
    final generation = auth.generation;
    _tail = _tail
        .then((_) async {
          await _ensureRestored();
          if (generation != auth.generation) {
            result.complete('Your account changed. Try again.');
            return;
          }
          final previous = session.library;
          changes = transform?.call(previous) ?? changes;
          final cache = store;
          session.applyLibrary({...previous, ...changes});
          try {
            final value = onlineAccount
                ? await repository.request(
                    'preferences',
                    method: 'PATCH',
                    body: {...changes, 'expected_revision': _revision},
                  )
                : {...session.library, 'revision': 0};
            if (generation != auth.generation) {
              result.complete(null);
              return;
            }
            _revision = value['revision'] as int;
            if (onlineAccount) {
              session.applyLibrary(value, status: 'Saved to your account.');
              try {
                await cache.write(jsonEncode(value));
              } catch (_) {
                session.applyLibrary(
                  value,
                  status: 'Saved to account. Device cache is unavailable.',
                );
              }
            } else {
              await cache.write(jsonEncode(value));
              if (generation == auth.generation) {
                session.applyLibrary(value, status: 'Saved on this device.');
              }
            }
            result.complete(null);
          } catch (error) {
            if (generation == auth.generation) {
              session.applyLibrary(previous, status: '$error');
            }
            result.complete('$error');
          }
        })
        .catchError((Object error) {
          if (!result.isCompleted) result.complete('$error');
        });
    return result.future;
  }

  Future<String?> toggleFavorite(String name) async {
    return update(
      {},
      transform: (previous) {
        final favorites = (previous['favorites'] as List)
            .cast<String>()
            .toSet();
        if (!favorites.add(name)) favorites.remove(name);
        return {'favorites': favorites.toList()..sort()};
      },
    );
  }
}
