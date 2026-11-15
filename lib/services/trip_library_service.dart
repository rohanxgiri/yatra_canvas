import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/auth_controller.dart';
import '../models/trip_draft.dart';
import 'account_library_repository.dart';
import 'city_pack_repository.dart';
import 'local_first_client.dart';

class TripLibraryService {
  TripLibraryService({
    required this.auth,
    AccountLibraryRepository? repository,
    OfflineTripStore? device,
    CityPackRepository? packs,
  }) : repository = repository ?? AccountLibraryRepository(auth: auth),
       device = device ?? OfflineTripStore.forAccount(auth.session?.user.id),
       packs = packs ?? CityPackRepository.shared;
  final AuthController auth;
  final AccountLibraryRepository repository;
  final OfflineTripStore device;
  final CityPackRepository packs;
  String? backupWarning;
  final _copyKeys = <String, String>{};
  bool get canUseDevice => !kIsWeb;
  Future<List<Map<String, dynamic>>> localEntries() async =>
      canUseDevice ? device.libraryEntries() : [];

  static final _uploads = <String, Future<String?>>{};
  Future<void> backUpDeviceTrips() async {
    final key = '${auth.session?.user.id}/${auth.generation}';
    Future<String?> upload() async {
      await _performBackups();
      return backupWarning;
    }

    final work = _uploads.putIfAbsent(key, upload);
    try {
      backupWarning = await work;
    } finally {
      if (identical(_uploads[key], work)) _uploads.remove(key);
    }
  }

  Future<void> _performBackups() async {
    if (!canUseDevice ||
        !auth.signedIn ||
        auth.isAdmin ||
        device.accountId != auth.session?.user.id) {
      return;
    }
    final generation = auth.generation;
    backupWarning = null;
    for (final header in await device.libraryEntries()) {
      if (auth.generation != generation) return;
      if (header['dirty'] != true) continue;
      final snapshot = await device.exportTrip(header['id'] as String);
      if (snapshot == null) continue;
      try {
        final saved = await repository.request(
          'trips/${snapshot['id']}/backup',
          method: 'PUT',
          body: {
            'expected_revision': snapshot['revision'],
            'payload': snapshot['payload'],
          },
        );
        if (auth.generation != generation) return;
        await device.acceptBackup(
          snapshot['id'] as String,
          saved,
          digest: snapshot['digest'] as String,
        );
      } catch (error) {
        backupWarning = '$error';
        // Keep the persisted dirty record for explicit retry or conflict recovery.
      }
    }
  }

  Future<Map<String, dynamic>> page({int offset = 0}) async {
    final result = await repository.request('trips?offset=$offset&limit=25');
    if (canUseDevice) {
      for (final row in result['items'] as List) {
        if (row['kind'] == 'offline') {
          final local = await device.exportTrip(row['id'] as String);
          if (local != null && local['dirty'] != true) {
            await device.acceptBackup(row['id'] as String, {
              'state': row['state'],
              'title': row['title'],
            });
          }
        }
      }
    }
    return result;
  }

  Future<TripDraft> open(
    Map<String, dynamic> header, {
    bool useAccountCopy = false,
  }) async {
    final id = header['id'] as String;
    if (header['kind'] != 'offline') {
      return TripDraft.fromJson({
        ...Map<String, dynamic>.from(header['trip'] as Map),
        'trip_name': header['title'],
      });
    }
    if (!canUseDevice) {
      throw const LibraryFailure(
        'Prepared-city plans currently reopen on the Android app.',
      );
    }
    final local = await device.exportTrip(id);
    if (!useAccountCopy && local != null && local['dirty'] == true) {
      if (local['revision'] != header['revision']) {
        throw const LibraryFailure(
          'This device and your account have different versions. Keep a device copy or download the account version.',
          conflict: true,
        );
      }
      return TripDraft.fromJson({
        ...Map<String, dynamic>.from(local['trip'] as Map),
        'trip_name': local['title'],
      });
    }
    if (!useAccountCopy &&
        local != null &&
        local['revision'] == header['revision']) {
      return TripDraft.fromJson({
        ...Map<String, dynamic>.from(local['trip'] as Map),
        'trip_name': header['title'],
      });
    }
    final snapshot = await repository.request('trips/$id/backup');
    final cityId = snapshot['payload']['trip']['city_id'] as String;
    if (!await packs.hasCityPack(cityId)) {
      throw const LibraryFailure(
        'This plan needs its prepared city pack on this device before it can reopen.',
      );
    }
    await device.installBackup(snapshot, force: useAccountCopy);
    return TripDraft.fromJson({
      ...Map<String, dynamic>.from(snapshot['payload']['trip'] as Map),
      'trip_name':
          snapshot['title'] ?? snapshot['payload']['trip']['trip_name'],
    });
  }

  Future<Map<String, dynamic>> change(
    Map<String, dynamic> row,
    Map<String, dynamic> changes,
  ) async {
    final local = row['kind'] == 'offline' && canUseDevice
        ? await device.exportTrip(row['id'] as String)
        : null;
    if (local?['dirty'] == true && local?['revision'] != row['revision']) {
      throw const LibraryFailure(
        'Resolve the device and account versions before managing this plan. Open the trip to keep a copy or download the account version.',
        conflict: true,
      );
    }
    final saved = await repository.request(
      'trips/${row['id']}',
      method: 'PATCH',
      body: {...changes, 'expected_revision': row['revision']},
    );
    if (row['kind'] == 'offline' && canUseDevice) {
      // A metadata save must never acknowledge an older device payload.
      // Leave its revision behind so opening downloads the newer account plan.
      final version = {...saved};
      if (local != null && local['revision'] != row['revision']) {
        version.remove('revision');
      }
      await device.acceptBackup(row['id'] as String, version);
    }
    return saved;
  }

  Future<String> duplicate(Map<String, dynamic> row) async {
    if (row['kind'] == 'offline' &&
        canUseDevice &&
        await device.exportTrip(row['id'] as String) != null) {
      final local = (await device.exportTrip(row['id'] as String))!;
      if (local['dirty'] != true && local['revision'] != row['revision']) {
        await open(row);
      }
      final id = await device.duplicateDeviceTrip(row['id'] as String);
      await backUpDeviceTrips();
      return id;
    }
    final key = _copyKeys.putIfAbsent(
      '${row['id']}',
      () => TripDraft().creationRequestId,
    );
    final result = await repository.request(
      'trips/${row['id']}/duplicate',
      method: 'POST',
      body: {'request_id': key},
    );
    _copyKeys.remove('${row['id']}');
    return result['trip_id'] as String;
  }

  void close() => repository.close();
}

/// Coalesces local changes; durable dirty flags survive process death or no network.
class AccountTripBackupWorker {
  static final instance = AccountTripBackupWorker();
  StreamSubscription<OfflineTripStore>? _subscription;
  Timer? _timer;
  Future<void>? _pending;
  bool _again = false;
  void start() {
    _subscription ??= OfflineTripStore.changes.stream.listen((store) {
      final auth = AuthController.instance;
      if (store.accountId == null ||
          store.accountId != auth.session?.user.id ||
          auth.isAdmin) {
        return;
      }
      _timer?.cancel();
      _timer = Timer(const Duration(milliseconds: 600), sync);
    });
    unawaited(sync());
  }

  Future<void> sync() async {
    if (_pending != null) {
      _again = true;
      return _pending;
    }
    final auth = AuthController.instance;
    if (!auth.signedIn || auth.isAdmin) return;
    final service = TripLibraryService(auth: auth);
    _pending = service
        .backUpDeviceTrips()
        .catchError((Object _) {})
        .whenComplete(() {
          service.close();
          _pending = null;
          if (_again) {
            _again = false;
            _timer?.cancel();
            _timer = Timer(const Duration(milliseconds: 600), sync);
          }
        });
    await _pending;
  }
}
