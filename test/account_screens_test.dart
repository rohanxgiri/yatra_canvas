import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yatra_canvas/models/trip_draft.dart';
import 'package:yatra_canvas/models/yatra_session.dart';
import 'package:yatra_canvas/screens/account/account_screens.dart';
import 'package:yatra_canvas/theme/app_theme.dart';
import 'package:yatra_canvas/models/trip_day.dart';
import 'package:yatra_canvas/models/saved_place.dart';
import 'package:yatra_canvas/services/trip_service.dart';
import 'package:yatra_canvas/services/saved_place_service.dart';
import 'package:yatra_canvas/screens/home/widgets/home_style.dart';
import 'package:yatra_canvas/screens/home/widgets/home_destination_card.dart';
import 'package:yatra_canvas/widgets/selection_chip.dart';

class _SummaryTrips extends TripService {
  bool fail = true;
  @override
  Future<List<TripDay>> getTripDays(String tripId) async {
    if (fail) throw Exception('offline');
    return [];
  }
}

Future<List<TripDraft>> _emptyOfflineHistory() async => [];

class _SummaryPlaces extends SavedPlaceService {
  @override
  Future<List<SavedPlace>> getSavedPlaces(String tripId) async => [];
}

void main() {
  testWidgets('removing a saved destination updates profile count', (
    tester,
  ) async {
    final favorites = <String>{'Jaipur'};
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ProfileScreen(favorites: favorites, onFavorite: favorites.remove),
      ),
    );
    await tester.scrollUntilVisible(
      find.text('Saved Destinations'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Saved Destinations'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Saved Destinations'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byWidgetPredicate(
        (widget) => widget is HomeAction && widget.label == 'Favorite Jaipur',
      ),
    );
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 600));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('profile-saved-count')))
          .data,
      '0',
    );
  });

  testWidgets('history opens the ongoing category when a trip is active', (
    tester,
  ) async {
    YatraSession.instance.remember(TripDraft(tripId: 'active-trip'));
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const TripHistoryScreen(loadOfflineTrips: _emptyOfflineHistory),
      ),
    );
    final chip = tester.widget<SelectionChip>(
      find.widgetWithText(SelectionChip, 'Ongoing'),
    );
    expect(chip.selected, isTrue);
  });

  testWidgets('saved collection retains destinations without bundled artwork', (
    tester,
  ) async {
    final favorites = {'Jaipur', 'Goa', 'Kochi'};
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: SavedScreen(favorites: favorites, onFavorite: favorites.remove),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('3 destinations in your collection'), findsOneWidget);
    final unknown = find.byKey(const ValueKey('Kochi'));
    expect(tester.widget<HomeDestinationCard>(unknown).image, isNull);
    await tester.ensureVisible(unknown);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(
      find.byWidgetPredicate(
        (widget) => widget is HomeAction && widget.label == 'Favorite Kochi',
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('2 destinations in your collection'), findsOneWidget);
    expect(find.text('Kochi'), findsNothing);
  });

  testWidgets('signed-in profile shows identity and account controls', (
    tester,
  ) async {
    final session = YatraSession.instance;
    session.markSignedIn(
      email: 'traveller@example.test',
      displayName: 'Ananya Rao',
    );
    addTearDown(session.enterAsGuest);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ProfileScreen(favorites: const {}, onFavorite: (_) {}),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Ananya Rao'), findsOneWidget);
    expect(find.text('traveller@example.test'), findsOneWidget);
    expect(find.byTooltip('Edit profile'), findsOneWidget);
    expect(find.text('Create account'), findsNothing);
    await tester.scrollUntilVisible(
      find.text('Sign out'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Sign out'), findsOneWidget);
  });
  tearDown(() {
    YatraSession.instance.clearRecentTrips();
    YatraSession.instance.setName('Traveller');
    YatraSession.instance.setPace('Balanced');
  });

  test(
    'session remembers only saved snapshots and updates without duplicates',
    () {
      final session = YatraSession.instance;
      session.remember(TripDraft());
      expect(session.trips, isEmpty);
      final draft = TripDraft(tripId: 'saved-trip', purposes: {'Food'});
      session.remember(draft);
      draft.purposes.add('Nature');
      draft.durationDays = 7;
      expect(session.trips.single.purposes, {'Food'});
      expect(session.trips.single.durationDays, 2);
      session.remember(draft);
      expect(session.trips, hasLength(1));
      expect(session.trips.single.durationDays, 7);
    },
  );

  testWidgets('trip summary preserves partial results and retry recovers', (
    tester,
  ) async {
    final trips = _SummaryTrips();
    final places = _SummaryPlaces();
    addTearDown(trips.close);
    addTearDown(places.close);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: TripSummaryScreen(
          draft: TripDraft(tripId: 'saved-trip'),
          tripService: trips,
          savedPlaceService: places,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Could not refresh everything'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('0 selected places'),
      160,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('0 selected places'), findsOneWidget);
    trips.fail = false;
    await tester.ensureVisible(find.text('Retry'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Could not refresh everything'), findsNothing);
    await tester.scrollUntilVisible(
      find.text('0 rest days'),
      160,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('0 rest days'), findsOneWidget);
  });

  testWidgets('account screens fit narrow phones and enlarged text', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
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
    for (final width in [393.0, 320.0]) {
      tester.view.physicalSize = Size(width, 852);
      tester.view.devicePixelRatio = 1;
      final favorites = <String>{'Jaipur'};
      for (final entry in <String, Widget>{
        'profile': ProfileScreen(
          favorites: favorites,
          onFavorite: favorites.remove,
        ),
        'saved': SavedScreen(
          favorites: favorites,
          onFavorite: favorites.remove,
        ),
        'history': const TripHistoryScreen(
          loadOfflineTrips: _emptyOfflineHistory,
        ),
        'settings': const SettingsScreen(),
      }.entries) {
        await tester.pumpWidget(
          MaterialApp(
            key: UniqueKey(),
            theme: AppTheme.light,
            home: MediaQuery(
              data: MediaQueryData(
                size: Size(width, 852),
                textScaler: TextScaler.linear(width == 320 ? 1.6 : 1),
                padding: const EdgeInsets.only(top: 28, bottom: 24),
              ),
              child: RepaintBoundary(
                key: const ValueKey('account-review'),
                child: entry.value,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          for (final image in tester.widgetList<Image>(find.byType(Image))) {
            await precacheImage(
              image.image,
              tester.element(find.byType(Image).first),
            );
          }
        });
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: '${entry.key} at $width',
        );
        if (width == 393) {
          await expectLater(
            find.byKey(const ValueKey('account-review')),
            matchesGoldenFile('goldens/account_${entry.key}.png'),
          );
        }
        await tester.drag(
          find.byType(Scrollable).first,
          const Offset(0, -1400),
        );
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: '${entry.key} scrolled at $width',
        );
      }
    }
  });
}
