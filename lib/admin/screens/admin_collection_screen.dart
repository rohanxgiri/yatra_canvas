import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

import '../../theme/yc_style.dart';
import '../data/admin_repository.dart';
import '../widgets/admin_components.dart';

class AdminCollectionScreen extends StatefulWidget {
  const AdminCollectionScreen({
    required this.title,
    required this.path,
    required this.repository,
    required this.onOpen,
    this.query = const {},
    this.initialFilters = const {},
    this.detailBuilder,
    this.filters = const {},
    this.advancedFilters = const {},
    this.titleFor,
    this.subtitleFor,
    this.emptyMessage = 'No records match these filters.',
    super.key,
  });
  final String title, path, emptyMessage;
  final Widget Function(Map<String, dynamic>)? detailBuilder;
  final AdminRepository repository;
  final Map<String, String> query, initialFilters;
  final Map<String, List<String>> filters;
  final Map<String, String> advancedFilters;
  final FutureOr<void> Function(BuildContext, Map<String, dynamic>) onOpen;
  final String Function(Map<String, dynamic>)? titleFor, subtitleFor;
  @override
  State<AdminCollectionScreen> createState() => _AdminCollectionScreenState();
}

class _AdminCollectionScreenState extends State<AdminCollectionScreen> {
  Map<String, dynamic>? _selected;
  bool get _split =>
      MediaQuery.sizeOf(context).width >= 1200 &&
      MediaQuery.textScalerOf(context).scale(14) < 22;
  final _search = TextEditingController();
  final _filters = <String, String>{};
  final _cityNames = <String, String>{};
  final _rows = <Map<String, dynamic>>[];
  Map<String, String> _loadedQuery = {};
  Timer? _debounce;
  bool _loading = true, _more = false, _paging = false;
  bool _failedAppend = false;
  Object? _error;
  int _inventoryProblems = 0;
  int _sequence = 0;
  @override
  void initState() {
    super.initState();
    _filters.addAll(widget.initialFilters);
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load({bool append = false}) async {
    final seq = ++_sequence;
    final query = {
      for (final entry in {
        ...widget.query,
        ..._filters,
        'q': _search.text.trim(),
      }.entries)
        if (entry.value.isNotEmpty) entry.key: entry.value,
    };
    setState(() {
      _error = null;
      if (append) {
        _paging = true;
      } else {
        _loading = true;
        if (!mapEquals(query, _loadedQuery)) _rows.clear();
      }
    });
    try {
      final page = await widget.repository.list(
        widget.path,
        query: query,
        offset: append ? _rows.length : 0,
      );
      if (!mounted || seq != _sequence) return;
      setState(() {
        if (!append) _rows.clear();
        _rows.addAll(page.items);
        _loadedQuery = query;
        _more = page.hasMore;
        _inventoryProblems = page.inventoryProblems;
        _loading = false;
        _paging = false;
      });
    } catch (error) {
      if (mounted && seq == _sequence) {
        setState(() {
          _error = error;
          _failedAppend = append;
          _loading = false;
          _paging = false;
        });
      }
    }
  }

  Future<void> _openRecord(Map<String, dynamic> row) async {
    if (_split && widget.detailBuilder != null) {
      setState(() => _selected = row);
      return;
    }
    await widget.onOpen(context, row);
    if (mounted) await _load();
  }

  Future<void> _editFilters() async {
    final applied = await showModalBottomSheet<Map<String, String>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _CollectionFilters(
        cityNames: _cityNames,
        repository: widget.repository,
        title: widget.title,
        labels: widget.advancedFilters,
        initial: _filters,
      ),
    );
    if (applied != null && mounted) {
      _filters.addAll(applied);
      _load();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.title),
      actions: [
        if (widget.advancedFilters.isNotEmpty)
          IconButton(
            tooltip: 'Filters',
            onPressed: _editFilters,
            icon: const Icon(Icons.filter_alt_outlined),
          ),
        IconButton(
          tooltip: 'Refresh',
          onPressed: () => _load(),
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: Row(
      children: [
        Expanded(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: TextField(
                  controller: _search,
                  decoration: InputDecoration(
                    hintText: 'Search ${widget.title.toLowerCase()}',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _search.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear search',
                            onPressed: () {
                              _debounce?.cancel();
                              _search.clear();
                              _load();
                            },
                            icon: const Icon(Icons.close),
                          ),
                  ),
                  onChanged: (_) {
                    // Invalidate the previous request immediately, including the
                    // debounce interval before the replacement request starts.
                    ++_sequence;
                    _debounce?.cancel();
                    setState(() {});
                    _debounce = Timer(
                      const Duration(milliseconds: 350),
                      () => _load(),
                    );
                  },
                ),
              ),
              if (widget.filters.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      for (final filter in widget.filters.entries)
                        SizedBox(
                          width: (MediaQuery.sizeOf(context).width - 40).clamp(
                            120,
                            260,
                          ),
                          child: DropdownButtonFormField<String>(
                            key: ValueKey(
                              '${filter.key}:${_filters[filter.key] ?? ''}',
                            ),
                            decoration: InputDecoration(
                              labelText: label(filter.key),
                            ),
                            isExpanded: true,
                            menuMaxHeight: 320,
                            initialValue: _filters[filter.key] ?? '',
                            hint: Text(label(filter.key)),
                            items: [
                              DropdownMenuItem(
                                value: '',
                                child: Text(
                                  'All ${label(filter.key)}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              for (final value in filter.value)
                                DropdownMenuItem(
                                  value: value,
                                  child: Text(
                                    label(value),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                            onChanged: (value) {
                              _debounce?.cancel();
                              _filters[filter.key] = value ?? '';
                              _load();
                            },
                          ),
                        ),
                    ],
                  ),
                ),
              if (_inventoryProblems > 0)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: AdminNotice(
                    '$_inventoryProblems release metadata files are unreadable or invalid. This list contains readable releases only.',
                    error: true,
                  ),
                ),
              Expanded(
                child: _loading && _rows.isEmpty
                    ? const Center(child: CircularProgressIndicator())
                    : _error != null && _rows.isEmpty
                    ? AdminError(error: _error!, retry: () => _load())
                    : RefreshIndicator(
                        onRefresh: () => _load(),
                        child: ListView.builder(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          itemCount: _rows.length + 1,
                          itemBuilder: (context, index) {
                            if (index == _rows.length) {
                              if (_error != null) {
                                return AdminError(
                                  error: _error!,
                                  retry: () => _load(append: _failedAppend),
                                );
                              }
                              if (_rows.isEmpty) {
                                return AdminEmpty(widget.emptyMessage);
                              }
                              if (_paging || _loading) {
                                return const Padding(
                                  padding: EdgeInsets.all(20),
                                  child: Center(
                                    child: CircularProgressIndicator(),
                                  ),
                                );
                              }
                              return _more
                                  ? Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 20,
                                      ),
                                      child: OutlinedButton(
                                        onPressed: () => _load(append: true),
                                        child: const Text('Load more'),
                                      ),
                                    )
                                  : const SizedBox(height: 24);
                            }
                            final row = _rows[index];
                            if (MediaQuery.sizeOf(context).width >= 1000 &&
                                MediaQuery.textScalerOf(context).scale(14) <
                                    22) {
                              return Column(
                                children: [
                                  if (index == 0)
                                    const Padding(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: 16,
                                        vertical: 12,
                                      ),
                                      child: Row(
                                        children: [
                                          Expanded(child: Text('Record')),
                                          Expanded(
                                            flex: 2,
                                            child: Text('Details'),
                                          ),
                                          SizedBox(
                                            width: 90,
                                            child: Text('Review'),
                                          ),
                                        ],
                                      ),
                                    ),
                                  Material(
                                    color: index.isEven
                                        ? YCStyle.surface
                                        : YCStyle.surfaceBlue,
                                    child: InkWell(
                                      onTap: () async {
                                        await _openRecord(row);
                                      },
                                      child: Padding(
                                        padding: const EdgeInsets.all(16),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                widget.titleFor?.call(row) ??
                                                    '${row['name'] ?? row['trip_name'] ?? row['id']}',
                                                style: YCStyle.cardTitle,
                                              ),
                                            ),
                                            const SizedBox(width: 16),
                                            Expanded(
                                              flex: 2,
                                              child: Text(
                                                widget.subtitleFor?.call(row) ??
                                                    '${row['status'] ?? row['email'] ?? row['state'] ?? ''}',
                                                style: YCStyle.secondary,
                                              ),
                                            ),
                                            const SizedBox(width: 16),
                                            const SizedBox(
                                              width: 90,
                                              child: Icon(Icons.arrow_forward),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            }
                            return Card(
                              elevation: 0,
                              margin: const EdgeInsets.only(bottom: 10),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                                side: const BorderSide(color: YCStyle.border),
                              ),
                              child: ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                  vertical: 8,
                                ),
                                title: Text(
                                  widget.titleFor?.call(row) ??
                                      '${row['name'] ?? row['trip_name'] ?? row['action'] ?? row['id']}',
                                  style: YCStyle.cardTitle,
                                ),
                                subtitle: Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: Text(
                                    widget.subtitleFor?.call(row) ??
                                        '${row['state'] ?? row['email'] ?? row['status'] ?? ''}',
                                    style: YCStyle.secondary,
                                  ),
                                ),
                                trailing: const Icon(Icons.chevron_right),
                                onTap: () => _openRecord(row),
                              ),
                            );
                          },
                        ),
                      ),
              ),
            ],
          ),
        ),
        if (_selected != null && _split && widget.detailBuilder != null) ...[
          const VerticalDivider(width: 1),
          SizedBox(
            width: (MediaQuery.sizeOf(context).width * .42).clamp(420, 600),
            child: Column(
              children: [
                Align(
                  alignment: Alignment.centerRight,
                  child: IconButton(
                    tooltip: 'Close details',
                    onPressed: () {
                      setState(() => _selected = null);
                      _load();
                    },
                    icon: const Icon(Icons.close),
                  ),
                ),
                Expanded(
                  child: Navigator(
                    key: ValueKey('detail-${_selected!['id']}'),
                    onGenerateRoute: (_) => MaterialPageRoute<void>(
                      builder: (_) => widget.detailBuilder!(_selected!),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    ),
  );
}

class _CollectionFilters extends StatefulWidget {
  const _CollectionFilters({
    required this.cityNames,
    required this.repository,
    required this.title,
    required this.labels,
    required this.initial,
  });
  final String title;
  final AdminRepository repository;
  final Map<String, String> cityNames;
  final Map<String, String> labels, initial;
  @override
  State<_CollectionFilters> createState() => _CollectionFiltersState();
}

class _CollectionFiltersState extends State<_CollectionFilters> {
  Map<String, String> get _cityNames => widget.cityNames;
  late final controllers = {
    for (final key in widget.labels.keys)
      key: TextEditingController(
        text: key == 'since'
            ? (widget.initial[key] ?? '').split('T').first
            : widget.initial[key] ?? '',
      ),
  };
  @override
  void dispose() {
    for (final controller in controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      24,
      24,
      24,
      24 + MediaQuery.viewInsetsOf(context).bottom,
    ),
    child: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('${widget.title} filters', style: YCStyle.sectionTitle),
          const SizedBox(height: 20),
          for (final entry in widget.labels.entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: TextField(
                controller: entry.key == 'city_id'
                    ? null
                    : controllers[entry.key],
                readOnly: entry.key == 'since' || entry.key == 'city_id',
                decoration: InputDecoration(
                  hintText: entry.key == 'city_id'
                      ? _cityNames[controllers[entry.key]!.text] ??
                            'Choose destination'
                      : null,
                  labelText: entry.key == 'city_id'
                      ? 'Destination'
                      : entry.value,
                  helperText: entry.key == 'city_id'
                      ? _cityNames[controllers[entry.key]!.text] ??
                            'Choose a backend destination'
                      : null,
                  suffixIcon: entry.key == 'since'
                      ? const Icon(Icons.calendar_today_outlined)
                      : null,
                ),
                onTap: entry.key == 'city_id'
                    ? () async {
                        final city = await showSearch<Map<String, dynamic>>(
                          context: context,
                          delegate: _DestinationSearch(widget.repository),
                        );
                        if (city != null && city.isNotEmpty && mounted) {
                          setState(() {
                            controllers[entry.key]!.text = '${city['id']}';
                            _cityNames['${city['id']}'] = '${city['name']}';
                          });
                        }
                      }
                    : entry.key == 'since'
                    ? () async {
                        final date = await showDatePicker(
                          context: context,
                          firstDate: DateTime(2000),
                          lastDate: DateTime.now().add(const Duration(days: 1)),
                          initialDate:
                              DateTime.tryParse(controllers[entry.key]!.text) ??
                              DateTime.now(),
                        );
                        if (date != null && mounted) {
                          controllers[entry.key]!.text = date
                              .toIso8601String()
                              .split('T')
                              .first;
                        }
                      }
                    : null,
              ),
            ),
          FilledButton(
            onPressed: () => Navigator.pop(context, {
              for (final entry in controllers.entries)
                entry.key: entry.key == 'since' && entry.value.text.isNotEmpty
                    ? '${entry.value.text}T00:00:00Z'
                    : entry.value.text.trim(),
            }),
            child: const Text('Apply filters'),
          ),
          TextButton(
            onPressed: () {
              for (final controller in controllers.values) {
                controller.clear();
              }
            },
            child: const Text('Clear filters'),
          ),
        ],
      ),
    ),
  );
}

class _DestinationSearch extends SearchDelegate<Map<String, dynamic>> {
  _DestinationSearch(this.repository)
    : super(searchFieldLabel: 'Search destinations');
  final AdminRepository repository;
  Future<AdminPage>? _pending;
  String? _loaded;
  @override
  List<Widget> buildActions(BuildContext context) => [
    IconButton(
      tooltip: 'Clear search',
      onPressed: () => query = '',
      icon: const Icon(Icons.close),
    ),
  ];
  @override
  Widget buildLeading(BuildContext context) => IconButton(
    tooltip: 'Back',
    onPressed: () => close(context, <String, dynamic>{}),
    icon: const Icon(Icons.arrow_back),
  );
  @override
  Widget buildSuggestions(BuildContext context) => _results(context);
  @override
  Widget buildResults(BuildContext context) => _results(context);
  Widget _results(BuildContext context) {
    if (_pending == null || _loaded != query) {
      _loaded = query;
      _pending = repository.list('destinations', query: {'q': query});
    }
    return FutureBuilder<AdminPage>(
      future: _pending,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return AdminError(
            error: snapshot.error!,
            retry: () {
              _pending = null;
              showResults(context);
            },
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.data!.items.isEmpty) {
          return const AdminEmpty('No backend destinations match this search.');
        }
        return ListView(
          children: [
            for (final city in snapshot.data!.items)
              ListTile(
                title: Text('${city['name']}'),
                subtitle: Text(
                  '${city['state'] ?? ''} ${city['country'] ?? ''}',
                ),
                onTap: () => close(context, city),
              ),
          ],
        );
      },
    );
  }
}
