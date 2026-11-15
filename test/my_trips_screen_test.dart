import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yatra_canvas/models/auth_controller.dart';
import 'package:yatra_canvas/screens/account/my_trips_screen.dart';
import 'package:yatra_canvas/services/account_library_repository.dart';
import 'package:yatra_canvas/services/trip_library_service.dart';
import 'package:yatra_canvas/theme/app_theme.dart';

import 'support/auth_fakes.dart';

class LibraryFixture extends TripLibraryService {
  LibraryFixture(AuthController auth) : super(auth: auth);
  final rows = <Map<String, dynamic>>[
    {
      'id': 'one',
      'kind': 'online',
      'title': 'Jaipur with family',
      'state': 'active',
      'revision': 1,
      'trip': {
        'trip_id': 'one',
        'city': {'name': 'Jaipur'},
        'start_date': '2027-12-01',
        'days': 2,
      },
    },
  ];
  bool fail = false;
  Completer<Map<String, dynamic>>? pending;
  int pages = 0;
  int? pageSize;
  @override
  bool get canUseDevice => false;
  @override
  Future<void> backUpDeviceTrips() async {}
  @override
  Future<List<Map<String, dynamic>>> localEntries() async => [];
  @override
  Future<Map<String, dynamic>> page({int offset = 0}) async {
    pages++;
    if (pending != null) return pending!.future;
    if (fail) throw const LibraryFailure('Connection unavailable.');
    final items = rows
        .skip(offset)
        .take(pageSize ?? rows.length)
        .map((r) => {...r})
        .toList();
    return {
      'items': items,
      'next_offset': offset + items.length,
      'has_more': offset + items.length < rows.length,
    };
  }

  @override
  Future<Map<String, dynamic>> change(
    Map<String, dynamic> row,
    Map<String, dynamic> changes,
  ) async {
    final stored = rows.singleWhere((r) => r['id'] == row['id']);
    stored.addAll({...changes, 'revision': (stored['revision'] as int) + 1});
    return {...stored};
  }

  @override
  Future<String> duplicate(Map<String, dynamic> row) async {
    rows.add({
      ...row,
      'id': 'copy',
      'title': '${row['title']} (copy)',
      'revision': 0,
    });
    return 'copy';
  }
}

void main() {
  late AuthController auth;
  late LibraryFixture service;
  late MemorySessionStore cache;

  Future<void> mount(
    WidgetTester tester, {
    Size size = const Size(393, 852),
  }) async {
    await (FontLoader(
      'HomeInter',
    )..addFont(rootBundle.load('lib/assets/fonts/Inter.ttf'))).load();
    final icons = File(
      'build/unit_test_assets/fonts/MaterialIcons-Regular.otf',
    );
    if (icons.existsSync()) {
      await (FontLoader('MaterialIcons')..addFont(
            Future.value(ByteData.view(icons.readAsBytesSync().buffer)),
          ))
          .load();
    }
    auth = testAuth();
    await auth.login('email', 'secret');
    service = LibraryFixture(auth);
    cache = MemorySessionStore();
    addTearDown(() {
      service.close();
      auth.dispose();
    });
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: RepaintBoundary(
          key: const ValueKey('library'),
          child: MyTripsScreen(auth: auth, service: service, cache: cache),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> menu(WidgetTester tester, String title, String action) async {
    await tester.ensureVisible(find.byTooltip('Manage $title'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Manage $title'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(action).last);
    await tester.pumpAndSettle();
  }

  Future<void> finish(WidgetTester tester) async {
    await auth.logout();
    await tester.pumpWidget(const SizedBox());
  }

  testWidgets('rename, archive and restore from Trash preserve the trip', (
    tester,
  ) async {
    await mount(tester);
    await menu(tester, 'Jaipur with family', 'Rename');
    await tester.enterText(find.byType(TextFormField), 'Winter in Jaipur');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Winter in Jaipur'), findsOneWidget);
    await menu(tester, 'Winter in Jaipur', 'Archive');
    expect(find.text('Winter in Jaipur'), findsNothing);
    await tester.tap(find.text('Archived'));
    await tester.pumpAndSettle();
    expect(find.text('Winter in Jaipur'), findsOneWidget);
    await menu(tester, 'Winter in Jaipur', 'Move to Trash');
    await tester.tap(find.widgetWithText(FilledButton, 'Move to Trash'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Trash'));
    await tester.pumpAndSettle();
    await menu(tester, 'Winter in Jaipur', 'Restore trip');
    await tester.tap(find.text('Your trips'));
    await tester.pumpAndSettle();
    expect(find.text('Winter in Jaipur'), findsOneWidget);
    expect(service.rows.single['id'], 'one');
    expect(tester.takeException(), isNull);
    await finish(tester);
  });

  testWidgets('failed refresh retains cached plans and retry recovers', (
    tester,
  ) async {
    await mount(tester);
    service.fail = true;
    await tester.tap(find.byTooltip('Refresh account trips'));
    await tester.pumpAndSettle();
    expect(find.text('Jaipur with family'), findsOneWidget);
    expect(find.text('Connection unavailable.'), findsOneWidget);
    service.fail = false;
    await tester.tap(find.text('Retry sync'));
    await tester.pumpAndSettle();
    expect(find.text('Connection unavailable.'), findsNothing);
    await finish(tester);
  });

  testWidgets('account change clears headers and rejects a late page', (
    tester,
  ) async {
    await mount(tester);
    service.pending = Completer<Map<String, dynamic>>();
    await tester.tap(find.byTooltip('Refresh account trips'));
    await tester.pump();
    await auth.logout();
    await tester.pump();
    expect(find.text('Jaipur with family'), findsNothing);
    service.pending!.complete({
      'items': service.rows,
      'next_offset': 1,
      'has_more': false,
    });
    await tester.pumpAndSettle();
    expect(find.text('Jaipur with family'), findsNothing);
    expect(
      find.text('Your account changed. Open My Trips again.'),
      findsOneWidget,
    );
    expect(find.byType(LinearProgressIndicator), findsNothing);
    await finish(tester);
  });

  testWidgets(
    'duplicates keep original plan and mobile layout fits large text',
    (tester) async {
      await mount(tester, size: const Size(320, 780));
      await menu(tester, 'Jaipur with family', 'Duplicate');
      expect(service.rows.map((r) => r['id']), ['one', 'copy']);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MediaQuery(
            data: const MediaQueryData(
              textScaler: TextScaler.linear(1.6),
              size: Size(320, 780),
            ),
            child: MyTripsScreen(auth: auth, service: service, cache: cache),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await finish(tester);
    },
  );

  testWidgets('pagination appends plans without replacing the first page', (
    tester,
  ) async {
    await mount(tester);
    service.rows.add({
      ...service.rows.first,
      'id': 'second',
      'title': 'Another journey',
    });
    service.pageSize = 1;
    await tester.tap(find.byTooltip('Refresh account trips'));
    await tester.pumpAndSettle();
    expect(find.text('Another journey'), findsNothing);
    await tester.ensureVisible(find.text('Load more trips'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Load more trips'));
    await tester.pumpAndSettle();
    expect(find.text('Another journey'), findsOneWidget);
    expect(find.text('Jaipur with family'), findsOneWidget);
    expect(find.text('Load more trips'), findsNothing);
    await finish(tester);
  });

  testWidgets('phone library visual baseline', (tester) async {
    final fonts = FontLoader('HomeInter')
      ..addFont(rootBundle.load('lib/assets/fonts/Inter.ttf'));
    await fonts.load();
    await mount(tester);
    await expectLater(
      find.byKey(const ValueKey('library')),
      matchesGoldenFile('goldens/my_trips_393.png'),
    );
    await finish(tester);
  });
}
