import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

/// Metadata comes from an explicitly selected, trusted release manifest.
class OfflineModelArtifact {
  OfflineModelArtifact({
    required this.id,
    required this.version,
    required this.bytes,
    required this.digest,
  }) {
    final component = RegExp(r'^[A-Za-z0-9][A-Za-z0-9_-]{0,63}$');
    if (!component.hasMatch(id) ||
        !component.hasMatch(version) ||
        !RegExp(r'^[a-f0-9]{64}$').hasMatch(digest) ||
        bytes < 8) {
      throw const FormatException('Invalid offline model metadata');
    }
  }

  final String id;
  final String version;
  final int bytes;
  final String digest;
}

class OfflineModelCancellation extends ChangeNotifier {
  bool _cancelled = false;
  bool get cancelled => _cancelled;

  void cancel() {
    if (_cancelled) return;
    _cancelled = true;
    notifyListeners();
  }

  void check() {
    if (cancelled) throw const OfflineModelCancelled();
  }
}

class OfflineModelCancelled implements Exception {
  const OfflineModelCancelled();
}

/// A native adapter can implement this contract after device validation.
abstract interface class OfflineInferenceRuntime {
  Future<bool> supports(OfflineModelArtifact artifact);
  Future<OfflineInferenceSession> load(File verifiedArtifact);
}

abstract interface class OfflineInferenceSession {
  Future<String> generate(
    String prompt, {
    required int maxNewTokens,
    required OfflineModelCancellation cancellation,
  });
  Future<void> close();
}

/// Stages a caller-provided download and exposes it only after verification.
class OfflineModelStore {
  OfflineModelStore(this.root);

  final Directory root;
  final _installing = <String>{};

  File _file(OfflineModelArtifact artifact) =>
      File('${root.path}/${artifact.id}/${artifact.version}/model.gguf');

  Future<File?> installed(OfflineModelArtifact artifact) async {
    final file = _file(artifact);
    if (!await file.exists() || await file.length() != artifact.bytes) {
      return null;
    }
    final handle = await file.open();
    try {
      final prefix = await handle.read(4);
      if (String.fromCharCodes(prefix) != 'GGUF') return null;
    } finally {
      await handle.close();
    }
    final hash = await sha256.bind(file.openRead()).first;
    return hash.toString() == artifact.digest ? file : null;
  }

  Future<File> install(
    OfflineModelArtifact artifact, {
    required bool optedIn,
    required int availableBytes,
    required Stream<List<int>> Function() download,
    required OfflineModelCancellation cancellation,
  }) async {
    if (!optedIn) throw StateError('Offline model download is disabled');
    cancellation.check();
    final target = _file(artifact);
    if (!_installing.add(target.path)) {
      throw StateError('A download is already active for this model');
    }
    Directory? staging;
    File? partial;
    try {
      if (await installed(artifact) case final existing?) {
        cancellation.check();
        return existing;
      }
      if (availableBytes < artifact.bytes) {
        throw StateError('Insufficient space for the offline model');
      }
      await target.parent.create(recursive: true);
      staging = await target.parent.createTemp('.download-');
      final temporary = File('${staging.path}/model.gguf');
      partial = temporary;
      final output = await temporary.open(mode: FileMode.write);
      StreamIterator<List<int>>? input;
      void cancelInput() {
        final iterator = input;
        if (iterator != null) {
          unawaited(iterator.cancel().catchError((Object _) {}));
        }
      }

      cancellation.addListener(cancelInput);
      try {
        cancellation.check();
        input = StreamIterator(download());
        var written = 0;
        while (await input.moveNext()) {
          cancellation.check();
          final chunk = input.current;
          written += chunk.length;
          if (written > artifact.bytes) {
            throw const FormatException(
              'Model download exceeds its declared size',
            );
          }
          await output.writeFrom(chunk);
        }
        cancellation.check();
        if (written != artifact.bytes) {
          throw const FormatException(
            'Model download ended before its declared size',
          );
        }
        await output.flush();
      } finally {
        cancellation.removeListener(cancelInput);
        try {
          await input?.cancel();
        } finally {
          await output.close();
        }
      }
      final header = await temporary.open();
      try {
        if (String.fromCharCodes(await header.read(4)) != 'GGUF') {
          throw const FormatException('The downloaded file is not GGUF');
        }
      } finally {
        await header.close();
      }
      final hash = await sha256.bind(temporary.openRead()).first;
      if (hash.toString() != artifact.digest) {
        throw const FormatException('Offline model checksum mismatch');
      }
      cancellation.check();
      return await temporary.rename(target.path);
    } finally {
      try {
        if (partial != null && await partial.exists()) await partial.delete();
        if (staging != null) await staging.delete();
      } finally {
        _installing.remove(target.path);
      }
    }
  }

  Future<void> remove(OfflineModelArtifact artifact) async {
    final file = _file(artifact);
    if (!_installing.add(file.path)) {
      throw StateError('A download is already active for this model');
    }
    try {
      if (await file.exists()) await file.delete();
    } finally {
      _installing.remove(file.path);
    }
  }
}
