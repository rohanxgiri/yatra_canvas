import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:yatra_canvas/admin/admin_theme.dart';
import 'package:yatra_canvas/admin/data/admin_repository.dart';
import 'package:yatra_canvas/admin/screens/admin_dashboard_screen.dart';
import 'package:yatra_canvas/admin/screens/catalog_screens.dart';
import 'package:yatra_canvas/admin/screens/operational_screens.dart';
import 'package:yatra_canvas/admin/screens/people_trip_screens.dart';
import 'package:yatra_canvas/models/auth_session.dart';

import 'admin_panel_test.dart' show adminResponse;
import 'support/auth_fakes.dart';

void main() {
  testWidgets('desktop detail preserves list and refreshes on close', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final auth = testAuth(
      repository: FakeAuthRepository()..role = UserRole.admin,
    );
    addTearDown(auth.dispose);
    await auth.login('email', 'secret');
    var lists = 0;
    final record = {
      'id': 'other',
      'name': 'Asha',
      'email': 'asha@example.org',
      'role': 'USER',
      'is_active': true,
      'trip_count': 2,
    };
    final repo = AdminRepository(
      auth: auth,
      client: MockClient((r) async {
        final detail = r.url.path.endsWith('/other');
        if (!detail) lists++;
        return http.Response(jsonEncode(detail ? record : [record]), 200);
      }),
    );
    addTearDown(repo.close);
    await tester.pumpWidget(
      MaterialApp(home: UserListScreen(repository: repo)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Asha'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Close details'), findsOneWidget);
    expect(find.text('Asha'), findsNWidgets(2));
    await tester.tap(find.byTooltip('Close details'));
    await tester.pumpAndSettle();
    expect(lists, 2);
    expect(find.text('Asha'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await auth.logout();
  });

  testWidgets('destination picker sends ID selected by city name', (
    tester,
  ) async {
    final auth = testAuth(
      repository: FakeAuthRepository()..role = UserRole.admin,
    );
    addTearDown(auth.dispose);
    await auth.login('email', 'secret');
    final requests = <Uri>[];
    final repo = AdminRepository(
      auth: auth,
      client: MockClient((r) async {
        requests.add(r.url);
        return http.Response(
          r.url.path.endsWith('destinations')
              ? '[{"id":"city-1","name":"Jaipur","state":"Rajasthan","country":"India"}]'
              : '[]',
          200,
        );
      }),
    );
    addTearDown(repo.close);
    await tester.pumpWidget(
      MaterialApp(home: ReportListScreen(repository: repo)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Filters'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextField, 'Destination'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Jaipur'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apply filters'));
    await tester.pumpAndSettle();
    expect(requests.last.queryParameters['city_id'], 'city-1');
    expect(tester.takeException(), isNull);
    await auth.logout();
  });
  setUpAll(() async {
    final font = FontLoader('HomeInter')
      ..addFont(rootBundle.load('lib/assets/fonts/Inter.ttf'));
    await font.load();
    final icons = File(
      'build/unit_test_assets/fonts/MaterialIcons-Regular.otf',
    );
    if (icons.existsSync()) {
      await (FontLoader('MaterialIcons')..addFont(
            Future.value(ByteData.view(icons.readAsBytesSync().buffer)),
          ))
          .load();
    }
  });
  for (final width in [320.0, 393.0, 1440.0]) {
    testWidgets('action first dashboard at $width', (tester) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final auth = testAuth(
        repository: FakeAuthRepository()..role = UserRole.admin,
      );
      addTearDown(auth.dispose);
      await auth.login('email', 'secret');
      final repo = AdminRepository(
        auth: auth,
        client: MockClient((request) async {
          final response = await adminResponse(request);
          final value = jsonDecode(response.body);
          if (request.url.path.endsWith('dashboard')) {
            value['open_reports_count'] = 3;
          }
          if (request.url.path.endsWith('system-health')) {
            value['jobs'] = {'failed': 2};
          }
          return http.Response(jsonEncode(value), 200);
        }),
      );
      addTearDown(repo.close);
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Theme(
              data: AdminTheme.of(context),
              child: MediaQuery(
                data: MediaQueryData(
                  size: Size(width, 900),
                  textScaler: TextScaler.linear(width == 320 ? 1.6 : 1),
                ),
                child: RepaintBoundary(
                  key: const ValueKey('dashboard-preview'),
                  child: AdminDashboardScreen(
                    repository: repo,
                    now: () => DateTime(2026, 11, 15, 9, 30),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Refresh jobs require attention'), findsOneWidget);
      if (width == 320) {
        await tester.scrollUntilVisible(
          find.text('Review traveler reports'),
          150,
          scrollable: find.byType(Scrollable).first,
        );
      }
      expect(find.text('Review traveler reports'), findsOneWidget);
      expect(tester.takeException(), isNull);
      if (width != 320) {
        await expectLater(
          find.byKey(const ValueKey('dashboard-preview')),
          matchesGoldenFile('goldens/admin_dashboard_${width.toInt()}.png'),
        );
      }
      await auth.logout();
    });
  }

  testWidgets('queue shortcuts load explicit visible filters', (tester) async {
    final auth = testAuth(
      repository: FakeAuthRepository()..role = UserRole.admin,
    );
    addTearDown(auth.dispose);
    await auth.login('email', 'secret');
    final requests = <Uri>[];
    final repo = AdminRepository(
      auth: auth,
      client: MockClient((r) async {
        requests.add(r.url);
        return http.Response('[]', 200);
      }),
    );
    addTearDown(repo.close);
    await tester.pumpWidget(
      MaterialApp(
        home: ReportListScreen(repository: repo, initialStatus: 'UNRESOLVED'),
      ),
    );
    await tester.pumpAndSettle();
    expect(requests.last.queryParameters['status'], 'UNRESOLVED');
    expect(find.text('Unresolved'), findsOneWidget);
    await tester.pumpWidget(
      MaterialApp(
        home: RefreshJobListScreen(repository: repo, initialState: 'failed'),
      ),
    );
    await tester.pumpAndSettle();
    expect(requests.last.queryParameters['state'], 'failed');
    expect(find.text('Failed'), findsOneWidget);
    await auth.logout();
  });

  testWidgets('account change requires operator reason before mutation', (
    tester,
  ) async {
    final auth = testAuth(
      repository: FakeAuthRepository()..role = UserRole.admin,
    );
    addTearDown(auth.dispose);
    await auth.login('email', 'secret');
    Map? mutation;
    final repo = AdminRepository(
      auth: auth,
      client: MockClient((request) async {
          if (request.method == 'PATCH') {
          mutation = jsonDecode(request.body) as Map;
          }
        return http.Response(
          jsonEncode({
            'id': 'other',
            'name': 'Asha',
            'email': 'asha@example.org',
            'role': 'USER',
            'is_active': true,
            'trip_count': 2,
          }),
          200,
        );
      }),
    );
    addTearDown(repo.close);
    await tester.pumpWidget(
      MaterialApp(
        home: UserDetailScreen(repository: repo, userId: 'other'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Grant administrator access'),
      180,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Grant administrator access'));
    await tester.pumpAndSettle();
    expect(find.text('Asha: USER to ADMIN'), findsOneWidget);
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(mutation, isNull);
    expect(find.text('Enter a reason.'), findsOneWidget);
    await tester.enterText(
      find.byType(TextFormField),
      'Approved operations access',
    );
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(mutation?['role'], 'ADMIN');
    expect(mutation?['reason'], 'Approved operations access');
    await auth.logout();
  });
}
