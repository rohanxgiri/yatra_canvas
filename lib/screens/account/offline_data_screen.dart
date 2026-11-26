import 'package:flutter/material.dart';

import '../../services/android_test_diagnostics.dart';
import '../../services/city_pack_repository.dart';
import '../../services/hybrid_city_repository.dart';
import '../../services/offline_map_repository.dart';
import '../../services/persistent_place_images.dart';

class OfflineDataScreen extends StatefulWidget {
  const OfflineDataScreen({super.key});

  @override
  State<OfflineDataScreen> createState() => _OfflineDataScreenState();
}

class _OfflineDataScreenState extends State<OfflineDataScreen> {
  final _maps = OfflineMapRepository.shared;
  final _packs = CityPackRepository.shared;
  final _progress = <String, double>{};
  late Future<List<_CityData>> _rows = _read();
  bool _checking = false;

  Future<List<_CityData>> _read() async {
    final cities = await _packs.index;
    final available = await _maps.available();
    final bundled = await _maps.bundled();
    return Future.wait([
      for (final entry in cities.entries)
        (() async {
          final installed = await _maps.installed(entry.key);
          final included = bundled[entry.key];
          final active =
              installed ??
              (included?.initial == true && !await _maps.isDisabled(entry.key)
                  ? included
                  : null);
          return _CityData(
            entry.key,
            (entry.value as Map)['name'] as String,
            available[entry.key],
            active,
            installed?.size ?? 0,
            await _packs.lastRuntimeSync(entry.key),
          );
        })(),
    ]);
  }

  void _message(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _check() async {
    setState(() => _checking = true);
    try {
      await _maps.checkForUpdates();
      _message('Map update check complete.');
    } on Object {
      _message(
        'Could not check for updates. Maps on this device are still available.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _checking = false;
          _rows = _read();
        });
      }
    }
  }

  Future<void> _install(OfflineMapRegion region) async {
    setState(() => _progress[region.cityId] = 0);
    try {
      await _maps.install(
        region,
        onProgress: (received) {
          if (mounted) {
            setState(() => _progress[region.cityId] = received / region.size);
          }
        },
      );
      _message('Map ready to use offline.');
    } on Object {
      _message(
        'Map could not be installed. Check storage and connectivity, then try again.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _progress.remove(region.cityId);
          _rows = _read();
        });
      }
    }
  }

  Future<void> _remove(_CityData city) async {
    try {
      await _maps.remove(city.id);
      if (mounted) setState(() => _rows = _read());
    } on Object {
      _message('Map could not be removed. Try again.');
    }
  }

  String _size(int bytes) => '${(bytes / 1024).toStringAsFixed(0)} KB';

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Offline data')),
    body: FutureBuilder<List<_CityData>>(
      future: _rows,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: TextButton(
              onPressed: () => setState(() => _rows = _read()),
              child: const Text('Retry loading offline data'),
            ),
          );
        }
        final rows = snapshot.data;
        if (rows == null) {
          return const Center(child: CircularProgressIndicator());
        }
        final mapBytes = rows.fold(
          0,
          (total, city) => total + city.installedBytes,
        );
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              '${rows.length} city packs included',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Text('${_size(mapBytes)} used by installed map copies'),
            FutureBuilder(
              future: PersistentPlaceImages.shared.usage(),
              builder: (context, snapshot) => Text(
                snapshot.hasData
                    ? '${snapshot.data!.count} cached attraction photos · ${_size(snapshot.data!.bytes)}'
                    : 'Checking cached attraction photos…',
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _checking ? null : _check,
              icon: const Icon(Icons.sync_rounded),
              label: Text(
                _checking ? 'Checking maps…' : 'Check for map updates',
              ),
            ),
            const SizedBox(height: 12),
            for (final city in rows)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        city.name,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        city.active == null
                            ? 'City pack included · street map available separately'
                            : 'Offline street map ready · ${city.active!.version}',
                      ),
                      if (city.lastSync case final synced?)
                        Text(
                          'Last online update ${MaterialLocalizations.of(context).formatShortDate(synced.toLocal())}',
                        ),
                      if (_progress[city.id] case final progress?)
                        LinearProgressIndicator(
                          value: progress,
                          semanticsLabel: 'Installing ${city.name} street map',
                        )
                      else
                        Wrap(
                          spacing: 8,
                          children: [
                            if (city.available case final region?)
                              TextButton(
                                onPressed: () => _install(region),
                                child: Text(
                                  city.active == null
                                      ? '${region.bundled ? 'Install' : 'Download'} map · ${_size(region.size)}'
                                      : city.active!.version != region.version
                                      ? 'Update map · ${_size(region.size)}'
                                      : 'Repair map',
                                ),
                              ),
                            if (city.active != null)
                              TextButton(
                                onPressed: () => _remove(city),
                                child: const Text('Remove map'),
                              ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            if (androidTestDiagnosticsEnabled)
              TextButton.icon(
                icon: const Icon(Icons.bug_report_outlined),
                label: const Text('Developer diagnostics'),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => Scaffold(
                      appBar: AppBar(
                        title: const Text('Developer diagnostics'),
                      ),
                      body: ListView(
                        padding: const EdgeInsets.all(20),
                        children: [
                          for (final entry
                              in HybridCityRepository
                                  .shared
                                  .diagnostics
                                  .entries)
                            ListTile(
                              title: Text(entry.key),
                              trailing: Text('${entry.value}'),
                            ),
                          for (final entry
                              in HybridCityRepository
                                  .shared
                                  .status
                                  .value
                                  .entries)
                            ListTile(
                              title: Text(entry.key),
                              trailing: Text(entry.value.name),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    ),
  );
}

class _CityData {
  const _CityData(
    this.id,
    this.name,
    this.available,
    this.active,
    this.installedBytes,
    this.lastSync,
  );
  final String id;
  final String name;
  final OfflineMapRegion? available;
  final OfflineMapRegion? active;
  final int installedBytes;
  final DateTime? lastSync;
}
