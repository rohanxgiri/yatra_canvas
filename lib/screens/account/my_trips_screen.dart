import 'dart:convert';

import 'package:flutter/material.dart';

import '../../models/auth_controller.dart';
import '../../models/yatra_session.dart';
import '../../services/account_library_repository.dart';
import '../../services/auth_repository.dart';
import '../../services/trip_library_service.dart';
import '../../theme/yc_style.dart';
import '../../widgets/selection_chip.dart';
import '../create_trip/destination_selection_screen.dart';
import 'account_screens.dart' show TripSummaryScreen;

class MyTripsScreen extends StatefulWidget {
  const MyTripsScreen({
    required this.auth,
    this.service,
    this.cache,
    super.key,
  });
  final AuthController auth;
  final TripLibraryService? service;
  final SessionStore? cache;
  @override
  State<MyTripsScreen> createState() => _MyTripsScreenState();
}

class _MyTripsScreenState extends State<MyTripsScreen> {
  late final _service = widget.service ?? TripLibraryService(auth: widget.auth);
  late final _cache =
      widget.cache ??
      SecureSessionStore(
        key: 'yatracanvas.history.v1.${widget.auth.session?.user.id}',
      );
  late final _generation = widget.auth.generation;
  final _remote = <String, Map<String, dynamic>>{};
  List<Map<String, dynamic>> _local = [];
  bool _busy = false, _more = false;
  int _offset = 0;
  String _state = 'active', _dates = 'All';
  String? _error, _opening;
  bool get _current => mounted && _generation == widget.auth.generation;
  List<Map<String, dynamic>> get _rows {
    final local = {for (final row in _local) row['id'] as String: row};
    final result = <Map<String, dynamic>>[];
    for (final remote in _remote.values) {
      final device = local.remove(remote['id']);
      result.add({
        ...remote,
        if (device != null) 'dirty': device['dirty'],
        if (device?['dirty'] == true) 'trip': device!['trip'],
      });
    }
    return [...result, ...local.values];
  }

  @override
  void initState() {
    super.initState();
    widget.auth.addListener(_identityChanged);
    _load();
  }

  void _identityChanged() {
    if (_current) return;
    if (mounted) {
      setState(() {
        _remote.clear();
        _local = [];
        _busy = false;
        _more = false;
        _opening = null;
        _error = 'Your account changed. Open My Trips again.';
      });
    }
  }

  @override
  void dispose() {
    widget.auth.removeListener(_identityChanged);
    if (widget.service == null) _service.close();
    super.dispose();
  }

  Future<void> _load({bool append = false}) async {
    if (!_current || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_remote.isEmpty && !append) {
        try {
          final raw = await _cache.read();
          if (!mounted || !_current) return;
          if (raw != null) {
            for (final row in (jsonDecode(raw) as List).cast<Map>()) {
              _remote['${row['id']}'] = Map<String, dynamic>.from(row);
            }
          }
        } catch (_) {
          /* Server/local records can still load without a cache. */
        }
      }
      try {
        _local = await _service.localEntries();
      } catch (_) {
        _local = [];
      }
      if (!mounted || !_current) return;
      setState(() {});
      await _service.backUpDeviceTrips();
      final page = await _service.page(offset: append ? _offset : 0);
      if (!mounted || !_current) return;
      if (!append) _remote.clear();
      for (final row in (page['items'] as List).cast<Map>()) {
        _remote['${row['id']}'] = Map<String, dynamic>.from(row);
        if (row['state'] != 'active') {
          YatraSession.instance.forgetTrip('${row['id']}');
        }
      }
      _offset = page['next_offset'] as int;
      _more = page['has_more'] == true;
      try {
        _local = await _service.localEntries();
      } catch (_) {
        /* Retain previous device results. */
      }
      if (!mounted || !_current) return;
      _error = _service.backupWarning;
      try {
        await _cache.write(jsonEncode(_remote.values.toList()));
      } catch (_) {
        /* Account reads remain authoritative. */
      }
    } catch (error) {
      if (_current) _error = '$error';
    } finally {
      if (_current) setState(() => _busy = false);
    }
  }

  String _dateState(Map row) {
    final start = DateTime.tryParse('${row['trip']['start_date']}');
    if (start == null) return 'Undated';
    final end =
        DateTime.tryParse('${row['trip']['end_date']}') ??
        start.add(
          Duration(days: (row['trip']['days'] as num? ?? 1).toInt() - 1),
        );
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return start.isAfter(today)
        ? 'Upcoming'
        : end.isBefore(today)
        ? 'Past'
        : 'Ongoing';
  }

  String _title(Map row) =>
      '${row['title'] ?? row['trip']['trip_name'] ?? row['trip']['city']?['name'] ?? 'Your trip'}';
  String _dateLabel(Map row) {
    final start = DateTime.tryParse('${row['trip']['start_date']}');
    final count = (row['trip']['days'] as num? ?? 1).toInt();
    if (start == null) return 'Dates to be confirmed';
    return '${MaterialLocalizations.of(context).formatMediumDate(start)} · $count ${count == 1 ? 'day' : 'days'}';
  }

  void _notice(String message) {
    if (mounted && _current) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _open(
    Map<String, dynamic> row, {
    bool accountCopy = false,
  }) async {
    if (!_current || _opening != null) return;
    setState(() => _opening = row['id'] as String);
    try {
      final draft = await _service.open(row, useAccountCopy: accountCopy);
      if (!mounted || !_current) return;
      YatraSession.instance.remember(draft);
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => row['trip']['incomplete'] == true
              ? DestinationSelectionScreen(draft: draft)
              : TripSummaryScreen(draft: draft),
        ),
      );
    } on LibraryFailure catch (error) {
      if (!mounted || !_current) return;
      if (error.conflict) {
        try {
          final choice = await showDialog<String>(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Two versions of this plan'),
              content: const Text(
                'This device has changes that differ from the account version. Copy the device plan to preserve both, or replace it with the saved account version.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context, 'copy'),
                  child: const Text('Copy device plan'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(context, 'download'),
                  child: const Text('Replace with account version'),
                ),
              ],
            ),
          );
          if (!mounted || !_current) return;
          if (choice == 'copy') {
            await _service.duplicate(row);
            _notice('Device plan copied. Your original versions are kept.');
          } else if (choice == 'download') {
            final draft = await _service.open(row, useAccountCopy: true);
            if (!mounted || !_current) return;
            YatraSession.instance.remember(draft);
            await Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => TripSummaryScreen(draft: draft),
              ),
            );
          }
        } catch (recoveryError) {
          _notice('$recoveryError');
        }
      } else {
        _notice(error.message);
      }
    } catch (error) {
      _notice('$error');
    } finally {
      if (_current) {
        setState(() => _opening = null);
        await _load();
      }
    }
  }

  Future<void> _manage(Map<String, dynamic> row, String action) async {
    if (!_current || _opening != null || _busy) return;
    Map<String, dynamic> changes = {};
    if (action == 'rename') {
      final title = await showDialog<String>(
        context: context,
        builder: (_) => _TripNameDialog(initial: _title(row)),
      );
      if (title == null || !_current) return;
      changes = {'title': title};
    } else if (action == 'deleted') {
      final accepted = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Move trip to Trash?'),
          content: const Text(
            'You can restore this plan from Trash. It will be hidden from your active trips.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Move to Trash'),
            ),
          ],
        ),
      );
      if (accepted != true || !_current) return;
      changes = {'state': action};
    } else if (action != 'duplicate') {
      changes = {'state': action};
    }
    setState(() => _opening = '${row['id']}');
    try {
      if (action == 'duplicate') {
        await _service.duplicate(row);
        _notice('Trip copied. Review dates and generate a fresh itinerary.');
      } else {
        final result = await _service.change(row, changes);
        if (!mounted || !_current) return;
        _remote['${row['id']}'] = {...row, ...result};
        if (changes['state'] != null && changes['state'] != 'active') {
          YatraSession.instance.forgetTrip('${row['id']}');
        }
        _notice(action == 'rename' ? 'Trip renamed' : 'Trip updated');
      }
    } catch (error) {
      _notice('$error');
    } finally {
      if (_current) {
        setState(() => _opening = null);
        await _load();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows
        .where(
          (r) =>
              r['state'] == _state &&
              (_dates == 'All' || _dateState(r) == _dates),
        )
        .toList();
    return Scaffold(
      backgroundColor: YCStyle.background,
      appBar: AppBar(
        title: const Text('My Trips'),
        actions: [
          IconButton(
            tooltip: 'Refresh account trips',
            onPressed: _busy ? null : _load,
            icon: const Icon(Icons.sync),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(24),
          children: [
            Text('Your plans, ready when you are.', style: YCStyle.title),
            const SizedBox(height: 12),
            Text(
              'Account trips and device plans. Prepared-city changes back up when connected.',
              style: YCStyle.secondary,
            ),
            const SizedBox(height: 20),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final value in ['active', 'archived', 'deleted'])
                  SelectionChip(
                    label: switch (value) {
                      'active' => 'Your trips',
                      'archived' => 'Archived',
                      _ => 'Trash',
                    },
                    selected: _state == value,
                    onSelected: (_) => setState(() => _state = value),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final value in [
                  'All',
                  'Upcoming',
                  'Ongoing',
                  'Past',
                  'Undated',
                ])
                  SelectionChip(
                    label: value,
                    selected: _dates == value,
                    onSelected: (_) => setState(() => _dates = value),
                  ),
              ],
            ),
            if (_busy)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: LinearProgressIndicator(
                  semanticsLabel: 'Synchronizing trip library',
                ),
              ),
            if (_error != null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_error!, style: YCStyle.secondary),
                      TextButton(
                        onPressed: _busy ? null : _load,
                        child: const Text('Retry sync'),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 20),
            if (rows.isEmpty && !_busy)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Column(
                  children: [
                    const Icon(Icons.luggage_outlined, size: 48),
                    const SizedBox(height: 16),
                    Text(
                      _state == 'deleted'
                          ? 'Trash is empty'
                          : 'Room for your next journey',
                      style: YCStyle.sectionTitle,
                    ),
                    const SizedBox(height: 8),
                    Text('No trips match this view.', style: YCStyle.secondary),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const DestinationSelectionScreen(),
                        ),
                      ),
                      child: const Text('Plan a trip'),
                    ),
                  ],
                ),
              ),
            for (final row in rows)
              Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ListTile(
                        leading: Icon(
                          row['kind'] == 'offline'
                              ? Icons.offline_pin_outlined
                              : Icons.cloud_outlined,
                        ),
                        title: Text(_title(row), style: YCStyle.cardTitle),
                        subtitle: Text(
                          '${row['trip']['city']?['name'] ?? 'Destination'} · ${_dateState(row)}\n${_dateLabel(row)}\n${row['dirty'] == true
                              ? 'Device changes awaiting backup'
                              : row['kind'] == 'offline'
                              ? 'Prepared-city account backup'
                              : 'Account trip'}',
                        ),
                        onTap: row['state'] == 'deleted' || _opening != null
                            ? null
                            : () => _open(row),
                        trailing: _opening == row['id']
                            ? const SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : PopupMenuButton<String>(
                                tooltip: 'Manage ${_title(row)}',
                                enabled: !_busy && _opening == null && _current,
                                onSelected: (action) => _manage(row, action),
                                itemBuilder: (_) => [
                                  if (row['state'] != 'deleted') ...[
                                    const PopupMenuItem(
                                      value: 'rename',
                                      child: Text('Rename'),
                                    ),
                                    const PopupMenuItem(
                                      value: 'duplicate',
                                      child: Text('Duplicate'),
                                    ),
                                    PopupMenuItem(
                                      value: row['state'] == 'archived'
                                          ? 'active'
                                          : 'archived',
                                      child: Text(
                                        row['state'] == 'archived'
                                            ? 'Unarchive'
                                            : 'Archive',
                                      ),
                                    ),
                                    const PopupMenuItem(
                                      value: 'deleted',
                                      child: Text('Move to Trash'),
                                    ),
                                  ] else
                                    const PopupMenuItem(
                                      value: 'active',
                                      child: Text('Restore trip'),
                                    ),
                                ],
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            if (_more)
              OutlinedButton(
                onPressed: _busy ? null : () => _load(append: true),
                child: const Text('Load more trips'),
              ),
          ],
        ),
      ),
    );
  }
}

class _TripNameDialog extends StatefulWidget {
  const _TripNameDialog({required this.initial});
  final String initial;
  @override
  State<_TripNameDialog> createState() => _TripNameDialogState();
}

class _TripNameDialogState extends State<_TripNameDialog> {
  late final _name = TextEditingController(text: widget.initial);
  final _form = GlobalKey<FormState>();
  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Rename trip'),
    content: Form(
      key: _form,
      child: TextFormField(
        controller: _name,
        maxLength: 160,
        autofocus: true,
        decoration: const InputDecoration(labelText: 'Trip name'),
        validator: (value) =>
            value == null || value.trim().isEmpty ? 'Enter a trip name.' : null,
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () {
          if (_form.currentState!.validate()) {
            Navigator.pop(context, _name.text.trim());
          }
        },
        child: const Text('Save'),
      ),
    ],
  );
}
