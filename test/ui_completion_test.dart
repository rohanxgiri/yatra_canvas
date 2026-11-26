import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yatra_canvas/admin/admin_app.dart';
import 'package:yatra_canvas/models/city.dart';
import 'package:yatra_canvas/models/trip_draft.dart';
import 'package:yatra_canvas/models/yatra_session.dart';
import 'package:yatra_canvas/models/library_controller.dart';
import 'package:yatra_canvas/models/auth_controller.dart';
import 'package:yatra_canvas/screens/account/account_screens.dart';
import 'package:yatra_canvas/screens/create_trip/destination_selection_screen.dart';
import 'package:yatra_canvas/screens/home/home_screen.dart';
import 'package:yatra_canvas/screens/home/widgets/continue_planning_card.dart';
import 'package:yatra_canvas/screens/home/widgets/home_style.dart';
import 'package:yatra_canvas/theme/app_theme.dart';
import 'package:yatra_canvas/widgets/yatra_bottom_navigation.dart';

import 'support/auth_fakes.dart';

Finder action(String label) =>
    find.byWidgetPredicate((w) => w is HomeAction && w.label == label);

HomeScreen home() => HomeScreen(
  library: LibraryController(
    auth: AuthController.instance,
    stores: (_) => MemorySessionStore(),
  ),
);

void main() {
  setUp(() => YatraSession.instance.signOut());
  tearDown(() {
    YatraSession.instance.clearRecentTrips();
    YatraSession.instance.setName('Traveller');
  });

  for (final width in [320.0, 393.0, 430.0]) {
    testWidgets('guest navigation, saved empty state and profile at $width', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 852);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MediaQuery(
            data: MediaQueryData(
              size: Size(width, 852),
              textScaler: TextScaler.linear(width == 320 ? 1.6 : 1),
            ),
            child: home(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final navigation = find.byType(YatraBottomNavigation);
      expect(
        tester.widget<YatraBottomNavigation>(navigation).onLightSurface,
        isFalse,
      );
      expect(find.text('Mekur'), findsNothing);
      await tester.tap(action('Saved'));
      await tester.pumpAndSettle();
      expect(find.byType(SavedScreen), findsOneWidget);
      expect(navigation, findsOneWidget);
      final savedNavigation = tester.widget<YatraBottomNavigation>(navigation);
      expect(savedNavigation.currentIndex, 3);
      expect(savedNavigation.onLightSurface, isTrue);
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('Back to exploring'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Back to exploring'));
      await tester.pumpAndSettle();
      expect(find.text('Get Inspired to Go'), findsOneWidget);
      await tester.tap(action('Profile'));
      await tester.pumpAndSettle();
      expect(find.byType(ProfileScreen), findsOneWidget);
      expect(
        tester.widget<YatraBottomNavigation>(navigation).onLightSurface,
        isTrue,
      );
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('profile-saved-count')),
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('profile-saved-count')))
            .data,
        '0',
      );
      expect(tester.takeException(), isNull);
      YatraSession.instance.setName('Ananya');
      await tester.pumpAndSettle();
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 800));
      await tester.pumpAndSettle();
      expect(find.text('Ananya'), findsOneWidget);
      await Scrollable.ensureVisible(
        tester.element(find.text('Saved Destinations')),
        alignment: .5,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Saved Destinations'));
      await tester.pumpAndSettle();
      expect(find.byType(SavedScreen), findsOneWidget);
      expect(
        tester
            .widget<YatraBottomNavigation>(find.byType(YatraBottomNavigation))
            .currentIndex,
        3,
      );
      await tester.tap(action('Home'));
      await tester.pumpAndSettle();
      expect(find.text('Ananya'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('real saved trip populates hero and opens its existing ID', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    YatraSession.instance.remember(
      TripDraft(
        tripId: 'saved-session-trip',
        destination: const City(
          id: 'jaipur',
          name: 'Jaipur',
          country: 'India',
          latitude: 26.9,
          longitude: 75.8,
        ),
        startDate: DateTime(2027, 2, 10),
        endDate: DateTime(2027, 2, 12),
      ),
    );
    await tester.pumpWidget(MaterialApp(theme: AppTheme.light, home: home()));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<ContinuePlanningCard>(find.byType(ContinuePlanningCard))
          .trip!
          .tripId,
      'saved-session-trip',
    );
    expect(find.text('72%'), findsNothing);
    await tester.ensureVisible(action('Continue planning'));
    await tester.pumpAndSettle();
    await tester.tap(action('Continue planning'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TripSummaryScreen>(find.byType(TripSummaryScreen))
          .draft
          .tripId,
      'saved-session-trip',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('destination card carries its city into the real search flow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(theme: AppTheme.light, home: home()));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(action('Jaipur, Rajasthan'), 300);
    await tester.pumpAndSettle();
    await tester.tap(action('Jaipur, Rajasthan'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<DestinationSelectionScreen>(
            find.byType(DestinationSelectionScreen),
          )
          .initialQuery,
      'Jaipur',
    );
  });

  testWidgets(
    'legacy admin entry shows onboarding and still requires authentication',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final auth = testAuth();
      addTearDown(auth.dispose);
      await tester.pumpWidget(YatraCanvasAdminApp(auth: auth));
      await tester.pumpAndSettle();
      expect(find.text('Find the place\nthat stays with you.'), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();
      expect(find.text('Welcome back'), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
