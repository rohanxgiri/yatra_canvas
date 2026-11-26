import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:sqflite/sqflite.dart';

import '../config/api_config.dart';

class OfflineMapRegion {
  OfflineMapRegion(
    this.cityId,
    Map<String, dynamic> json, {
    required this.bundled,
  }) : version = json['version'] as String,
       size = json['bytes'] as int,
       checksum = json['sha256'] as String,
       initial = bundled && json['initial'] == true,
       bounds = (json['bounds'] as List)
           .cast<num>()
           .map((n) => n.toDouble())
           .toList() {
    if (!RegExp(r'^[a-z0-9_]+$').hasMatch(cityId) ||
        !RegExp(r'^[0-9]{8}(?:-[a-z0-9]+)?$').hasMatch(version) ||
        size < 1 ||
        size > 5000000 ||
        !RegExp(r'^[a-f0-9]{64}$').hasMatch(checksum) ||
        bounds.length != 4 ||
        bounds.any((n) => !n.isFinite) ||
        bounds[0] >= bounds[2] ||
        bounds[1] >= bounds[3] ||
        json['license'] != 'ODbL-1.0') {
      throw const FormatException('Invalid offline map metadata');
    }
  }

  final String cityId;
  final String version;
  final int size;
  final String checksum;
  final bool bundled;
  final bool initial;
  final List<double> bounds;
  String get fileName => '$cityId-$version.json';
}

class OfflineStreetMap {
  const OfflineStreetMap(this.region, this.lines);
  final OfflineMapRegion region;
  final Map<String, List<List<LatLng>>> lines;

  static Map<String, List<List<LatLng>>> decode(
    Uint8List bytes,
    OfflineMapRegion region,
  ) {
    if (bytes.length != region.size ||
        sha256.convert(bytes).toString() != region.checksum) {
      throw const FormatException('Offline map checksum mismatch');
    }
    final json = jsonDecode(utf8.decode(bytes)) as Map;
    if (json['schema'] != 1 ||
        json['city_id'] != region.cityId ||
        json['version'] != region.version) {
      throw const FormatException('Offline map version mismatch');
    }
    final layers = json['lines'] as Map;
    return {
      for (final layer in ['major', 'local', 'water'])
        layer: [
          for (final line in (layers[layer] as List))
            [
              for (final point in (line as List))
                LatLng(
                  (point[0] as num).toDouble(),
                  (point[1] as num).toDouble(),
                ),
            ],
        ],
    };
  }
}

class OfflineMapRepository {
  OfflineMapRepository({
    AssetBundle? bundle,
    http.Client? client,
    this.directory,
    String? origin,
  }) : _bundle = bundle ?? rootBundle,
       _client = client ?? http.Client(),
       _origin = origin ?? ApiConfig.baseUrl;

  static final shared = OfflineMapRepository();
  static const assetPath = 'backend/map_regions';
  final AssetBundle _bundle;
  final http.Client _client;
  final String _origin;
  final Directory? directory;
  Future<Map<String, OfflineMapRegion>>? _bundled;
  final _updates = <String, OfflineMapRegion>{};
  final _busy = <String, Future<OfflineStreetMap>>{};
  final changes = ValueNotifier<int>(0);

  Future<Map<String, OfflineMapRegion>> bundled() => _bundled ??= _bundle
      .loadString('$assetPath/index.json')
      .then((source) => _catalog(source, bundled: true));

  Future<Map<String, OfflineMapRegion>> available() async => {
    ...await bundled(),
    ..._updates,
  };

  static Map<String, OfflineMapRegion> _catalog(
    String source, {
    required bool bundled,
  }) {
    final decoded = jsonDecode(source) as Map<String, dynamic>;
    return {
      for (final entry in decoded.entries)
        entry.key: OfflineMapRegion(
          entry.key,
          entry.value as Map<String, dynamic>,
          bundled: bundled,
        ),
    };
  }

  Future<void> checkForUpdates() async {
    final response = await _client
        .get(Uri.parse('$_origin/offline-maps'))
        .timeout(const Duration(seconds: 12));
    if (response.statusCode != 200 || response.bodyBytes.length > 65536) {
      throw const FormatException('Offline map catalog unavailable');
    }
    final shipped = await bundled();
    for (final entry in _catalog(response.body, bundled: false).entries) {
      final previous = _updates[entry.key] ?? shipped[entry.key];
      if (previous == null ||
          entry.value.version.compareTo(previous.version) > 0) {
        _updates[entry.key] = entry.value;
      }
    }
    changes.value++;
  }

  Future<Directory> _directory() async =>
      directory ?? Directory('${await getDatabasesPath()}/offline_maps');

  Future<File> _metadata(String cityId) async =>
      File('${(await _directory()).path}/$cityId.current');

  Future<OfflineMapRegion?> installed(String cityId) async {
    final metadata = await _metadata(cityId);
    if (!await metadata.exists()) return null;
    try {
      return OfflineMapRegion(
        cityId,
        jsonDecode(await metadata.readAsString()) as Map<String, dynamic>,
        bundled: false,
      );
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
  }

  Future<OfflineStreetMap?> load(String cityId) async {
    final root = await _directory();
    final installedRegion = await installed(cityId);
    if (installedRegion != null) {
      try {
        final file = File('${root.path}/${installedRegion.fileName}');
        if (await file.length() != installedRegion.size) {
          throw const FormatException('Wrong map size');
        }
        return await _decode(await file.readAsBytes(), installedRegion);
      } on Object {
        // A corrupt update may still have a valid bundled replacement.
      }
    }
    final bundledRegion = (await bundled())[cityId];
    final removed = await File('${root.path}/$cityId.disabled').exists();
    if (bundledRegion == null || !bundledRegion.initial || removed) return null;
    return _decode(await _assetBytes(bundledRegion), bundledRegion);
  }

  Future<Uint8List> _assetBytes(OfflineMapRegion region) async {
    final asset = await _bundle.load('$assetPath/${region.fileName}');
    return asset.buffer.asUint8List(asset.offsetInBytes, asset.lengthInBytes);
  }

  static Future<OfflineStreetMap> _decode(
    Uint8List bytes,
    OfflineMapRegion region,
  ) async => OfflineStreetMap(
    region,
    await compute((value) => OfflineStreetMap.decode(value, region), bytes),
  );

  Future<OfflineStreetMap> install(
    OfflineMapRegion region, {
    ValueChanged<int>? onProgress,
  }) {
    return _busy.putIfAbsent(region.cityId, () async {
      try {
        final bytes = region.bundled
            ? await _assetBytes(region)
            : await _download(region, onProgress);
        final map = await _decode(bytes, region);
        final root = await _directory();
        await root.create(recursive: true);
        final previous = await installed(region.cityId);
        final stage = File('${root.path}/${region.fileName}.part');
        await stage.writeAsBytes(bytes, flush: true);
        await stage.rename('${root.path}/${region.fileName}');
        final metadata = await _metadata(region.cityId);
        await File('${metadata.path}.part').writeAsString(
          jsonEncode({
            'version': region.version,
            'bytes': region.size,
            'sha256': region.checksum,
            'bounds': region.bounds,
            'license': 'ODbL-1.0',
          }),
          flush: true,
        );
        await File('${metadata.path}.part').rename(metadata.path);
        if (previous != null && previous.version != region.version) {
          final old = File('${root.path}/${previous.fileName}');
          if (await old.exists()) await old.delete();
        }
        final disabled = File('${root.path}/${region.cityId}.disabled');
        if (await disabled.exists()) await disabled.delete();
        onProgress?.call(region.size);
        changes.value++;
        return map;
      } finally {
        _busy.remove(region.cityId);
      }
    });
  }

  Future<Uint8List> _download(
    OfflineMapRegion region,
    ValueChanged<int>? onProgress,
  ) async {
    final abort = Completer<void>();
    final request = http.AbortableRequest(
      'GET',
      Uri.parse('$_origin/offline-maps/${region.cityId}/${region.version}'),
      abortTrigger: abort.future,
    );
    try {
      return await (() async {
        final response = await _client.send(request);
        if (response.statusCode != 200 ||
            response.contentLength != null &&
                response.contentLength != region.size) {
          throw const FormatException('Offline map download unavailable');
        }
        final result = BytesBuilder(copy: false);
        await for (final chunk in response.stream) {
          result.add(chunk);
          if (result.length > region.size) {
            throw const FormatException(
              'Map download exceeded its declared size',
            );
          }
          onProgress?.call(result.length);
        }
        return result.takeBytes();
      })().timeout(const Duration(seconds: 30));
    } finally {
      abort.complete();
    }
  }

  Future<void> remove(String cityId) async {
    if (_busy.containsKey(cityId)) return;
    final root = await _directory();
    final installedRegion = await installed(cityId);
    await root.create(recursive: true);
    await File('${root.path}/$cityId.disabled')
        .writeAsString('disabled', flush: true);
    final metadata = await _metadata(cityId);
    if (await metadata.exists()) await metadata.delete();
    if (installedRegion != null) {
      final file = File('${root.path}/${installedRegion.fileName}');
      if (await file.exists()) await file.delete();
    }
    changes.value++;
  }

  Future<bool> isDisabled(String cityId) async =>
      File('${(await _directory()).path}/$cityId.disabled').exists();
}
