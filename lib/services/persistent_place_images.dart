import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:sqflite/sqflite.dart';

import '../models/place_image.dart';

/// Device cache for identified Commons photos with item-level reuse metadata.
class PersistentPlaceImages {
  PersistentPlaceImages({http.Client? client, this.directory})
    : _client = client ?? http.Client();
  static final shared = PersistentPlaceImages();
  static const _maximumImageBytes = 2000000;
  static const _maximumCacheBytes = 24000000;
  final Directory? directory;
  final http.Client _client;
  final _pending = <String, Future<File?>>{};
  final _retryAt = <String, DateTime>{};

  static bool canStore(PlaceImageData? image) {
    final uri = Uri.tryParse(image?.bestUrl ?? '');
    final source = Uri.tryParse(image?.sourceUrl ?? '');
    final license = image?.license?.toUpperCase() ?? '';
    return image?.provider == 'wikimedia' &&
        uri?.scheme == 'https' &&
        const {
          'upload.wikimedia.org',
          'thumb.wikimedia.org',
        }.contains(uri?.host) &&
        source?.host == 'commons.wikimedia.org' &&
        (image?.author?.trim().isNotEmpty == true ||
            image?.attribution?.trim().isNotEmpty == true) &&
        (RegExp(r'^CC (BY(?:-SA)? [1-4]\.0|0 1\.0)').hasMatch(license) ||
            license.contains('CC0') ||
            license.contains('PUBLIC DOMAIN'));
  }

  Future<Directory> _root() async =>
      directory ??
      Directory('${await getDatabasesPath()}/licensed_place_images');

  Future<File?> get(PlaceImageData image) async {
    if (!canStore(image)) return null;
    final url = image.bestUrl!;
    final key = sha256.convert(utf8.encode(url)).toString();
    final root = await _root();
    final file = File('${root.path}/$key.image');
    if (await file.exists() && await file.length() > 0) return file;
    if (_pending[key] case final pending?) return pending;
    final now = DateTime.now();
    if (_pending.length >= 3 || _retryAt[key]?.isAfter(now) == true) {
      return null;
    }
    if (_retryAt.length > 100) {
      _retryAt.removeWhere((_, deadline) => deadline.isBefore(now));
    }
    return _pending[key] = _fetch(url, root, file).whenComplete(() {
      _pending.remove(key);
    });
  }

  Future<File?> _fetch(String url, Directory root, File file) async {
    final key = file.uri.pathSegments.last.split('.').first;
    final abort = Completer<void>();
    final request =
        http.AbortableRequest('GET', Uri.parse(url), abortTrigger: abort.future)
          ..followRedirects = false
          ..headers['User-Agent'] =
              'YatraCanvas/0.1 (https://yatra-canvas.onrender.com)';
    final stage = File('${file.path}.part');
    try {
      final data = await (() async {
        final response = await _client.send(request);
        if (response.statusCode == 429) {
          final seconds =
              int.tryParse(response.headers['retry-after'] ?? '') ?? 900;
          _retryAt[key] = DateTime.now().add(
            Duration(seconds: seconds.clamp(60, 86400)),
          );
        }
        if (response.statusCode != 200 ||
            response.headers['content-type']?.startsWith('image/') != true ||
            (response.contentLength ?? 0) > _maximumImageBytes) {
          throw const FormatException('Invalid image response');
        }
        final bytes = BytesBuilder(copy: false);
        await for (final chunk in response.stream) {
          if (bytes.length + chunk.length > _maximumImageBytes) {
            throw const FormatException('Image is too large');
          }
          bytes.add(chunk);
        }
        return bytes.takeBytes();
      })().timeout(const Duration(seconds: 12));
      if (!_hasImageSignature(data)) {
        throw const FormatException('Invalid image payload');
      }
      await _checkDimensions(data);
      return await _writeVerified(root, stage, file, data);
    } on Object {
      _retryAt.putIfAbsent(
        key,
        () => DateTime.now().add(const Duration(minutes: 2)),
      );
      return null;
    } finally {
      abort.complete();
      if (await stage.exists()) await stage.delete();
    }
  }

  static bool _hasImageSignature(Uint8List data) {
    if (data.length < 20) return false;
    final header = ByteData.sublistView(data);
    if (header.getUint16(0) == 0xffd8) {
      return data[2] == 0xff && header.getUint16(data.length - 2) == 0xffd9;
    }
    if (header.getUint32(0) == 0x52494646 &&
        header.getUint32(8) == 0x57454250) {
      return header.getUint32(4, Endian.little) + 8 == data.length;
    }
    return header.getUint32(0) == 0x89504e47 &&
        header.getUint32(4) == 0x0d0a1a0a &&
        header.getUint32(data.length - 8) == 0x49454e44;
  }

  static Future<void> _checkDimensions(Uint8List data) async {
    final buffer = await ui.ImmutableBuffer.fromUint8List(data);
    try {
      final descriptor = await ui.ImageDescriptor.encoded(buffer);
      try {
        if (descriptor.width < 1 ||
            descriptor.height < 1 ||
            descriptor.width * descriptor.height > 10000000) {
          throw const FormatException('Invalid image dimensions');
        }
      } finally {
        descriptor.dispose();
      }
    } finally {
      buffer.dispose();
    }
  }

  Future<File> _writeVerified(
    Directory root,
    File stage,
    File file,
    List<int> bytes,
  ) async {
    await root.create(recursive: true);
    await stage.writeAsBytes(bytes, flush: true);
    await stage.rename(file.path);
    final files = await _files(root);
    var total = files.fold(0, (sum, item) => sum + item.stat.size);
    for (final item in files) {
      if (total <= _maximumCacheBytes) break;
      if (item.file.path == file.path) continue;
      try {
        await item.file.delete();
        total -= item.stat.size;
      } on FileSystemException {
        /* Concurrent read or eviction. */
      }
    }
    return file;
  }

  Future<List<({File file, FileStat stat})>> _files(Directory root) async {
    if (!await root.exists()) return [];
    final result = <({File file, FileStat stat})>[];
    await for (final path in root.list()) {
      if (path is File && path.path.endsWith('.image')) {
        result.add((file: path, stat: await path.stat()));
      }
    }
    return result..sort((a, b) => a.stat.modified.compareTo(b.stat.modified));
  }

  Future<({int count, int bytes})> usage() async {
    final files = await _files(await _root());
    return (
      count: files.length,
      bytes: files.fold(0, (total, item) => total + item.stat.size),
    );
  }
}
