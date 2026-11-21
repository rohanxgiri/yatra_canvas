import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yatra_canvas/services/offline_model_store.dart';

void main() {
  final model = ascii.encode('GGUF fake checkpoint fixture');
  final spec = OfflineModelArtifact(
    id: 'qwen',
    version: 'fixture',
    bytes: model.length,
    digest: sha256.convert(model).toString(),
  );
  late Directory root;
  late OfflineModelStore store;
  late OfflineModelCancellation cancellation;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('offline-model-test-');
    store = OfflineModelStore(root);
    cancellation = OfflineModelCancellation();
  });
  tearDown(() async {
    cancellation.dispose();
    await root.delete(recursive: true);
  });

  test(
    'requires opt-in, validates a streaming install, and removes it',
    () async {
      var downloads = 0;
      Stream<List<int>> download() async* {
        downloads++;
        yield model.take(5).toList();
        yield model.skip(5).toList();
      }

      Future<File> install({required bool optedIn, required int bytes}) =>
          store.install(
            spec,
            optedIn: optedIn,
            availableBytes: bytes,
            download: download,
            cancellation: cancellation,
          );

      await expectLater(install(optedIn: false, bytes: 100), throwsStateError);
      await expectLater(install(optedIn: true, bytes: 0), throwsStateError);
      expect(downloads, 0);
      final file = await install(optedIn: true, bytes: 100);
      expect(await file.readAsBytes(), model);
      expect((await install(optedIn: true, bytes: 0)).path, file.path);
      expect(downloads, 1);
      await store.remove(spec);
      expect(await store.installed(spec), isNull);
    },
  );

  test('checksum failures and cancellation never expose a model', () async {
    await expectLater(
      store.install(
        spec,
        optedIn: true,
        availableBytes: 100,
        download: () => Stream.value([...model.take(model.length - 1), 0]),
        cancellation: cancellation,
      ),
      throwsFormatException,
    );
    expect(await store.installed(spec), isNull);

    final listening = Completer<void>();
    final stopped = Completer<void>();
    final stream = StreamController<List<int>>(
      onListen: listening.complete,
      onCancel: stopped.complete,
    );
    final result = store.install(
      spec,
      optedIn: true,
      availableBytes: 100,
      download: () => stream.stream,
      cancellation: cancellation,
    );
    final rejected = expectLater(result, throwsA(isA<OfflineModelCancelled>()));
    await listening.future;
    stream.add(model.take(10).toList());
    cancellation.cancel();
    await stopped.future;
    await rejected;
    await stream.close();
    expect(await store.installed(spec), isNull);
    expect(
      await root.list(recursive: true).where((entry) => entry is File).toList(),
      isEmpty,
    );
  });
}
