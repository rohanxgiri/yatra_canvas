import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

import '../../data/popular_destinations.dart';
import '../../models/yatra_session.dart';
import '../../models/auth_controller.dart';
import '../../models/library_controller.dart';
import '../../services/trip_library_service.dart';
import '../../services/offline_travel_assistant.dart';
import '../../theme/yc_motion.dart';
import '../../widgets/yatra_bottom_navigation.dart';
import '../account/account_screens.dart';
import '../create_trip/destination_selection_screen.dart';
import '../explore/explore_page.dart';
import '../place_discovery/assistant_screen.dart';
import 'widgets/continue_planning_card.dart';
import 'widgets/home_background.dart';
import 'widgets/home_destination_card.dart';
import 'widgets/home_header.dart';
import 'widgets/home_search_bar.dart';
import 'widgets/home_style.dart';
import 'widgets/where_next_card.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({this.library, super.key});
  final LibraryController? library;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  final _scrollController = ScrollController();
  // Guest favorites are intentionally empty until the traveller chooses one.
  final Set<String> _favorites = YatraSession.instance.favorites;
  int _selectedDestination = 0;
  bool _hasChangedDestination = false;
  LibraryController get _library =>
      widget.library ?? LibraryController.instance;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _library.restore();
    AccountTripBackupWorker.instance.start();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _library.restore(refresh: true);
      AccountTripBackupWorker.instance.sync();
    }
  }

  void _toggleFavorite(String name) async {
    final error = await _library.toggleFavorite(name);
    if (mounted && error != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error)));
    }
  }

  void _openCreateTrip({String? destination}) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DestinationSelectionScreen(initialQuery: destination),
      ),
    );
  }

  void _continueTrip() {
    final trips = YatraSession.instance.trips;
    if (trips.isEmpty) {
      if (AuthController.instance.signedIn) {
        Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const TripHistoryScreen()),
        );
        return;
      }
      _openCreateTrip();
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TripSummaryScreen(draft: trips.first),
      ),
    );
  }

  void _selectDestination(int index) {
    if (index == 2) {
      _openCreateTrip();
      return;
    }
    if (index == _selectedDestination) {
      if (index == 0 && _scrollController.hasClients) {
        if (MediaQuery.disableAnimationsOf(context)) {
          _scrollController.jumpTo(0);
        } else {
          _scrollController.animateTo(
            0,
            duration: YCMotion.component,
            curve: YCMotion.standard,
          );
        }
      }
      return;
    }
    setState(() {
      _selectedDestination = index;
      _hasChangedDestination = true;
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: YatraSession.instance,
    builder: (context, _) => PopScope(
      canPop: _selectedDestination == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _selectedDestination != 0) _selectDestination(0);
      },
      child: Scaffold(
        body: LayoutBuilder(
          builder: (context, constraints) {
            final width = math.min(constraints.maxWidth, 700.0);
            final padding = (width * .057143).clamp(20.0, 40.0);
            final contentWidth = width - 2 * padding;
            // Individual design details scale; the screen is not transformed.
            // Cards receive actual available width through LayoutBuilder / Expanded.
            final s = contentWidth / 620;
            return Center(
              child: SizedBox(
                width: width,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: YCContentEntrance(
                        key: ValueKey(_selectedDestination),
                        enabled: _hasChangedDestination,
                        initialOpacity: .90,
                        travel: 0,
                        child: switch (_selectedDestination) {
                          0 => KeyedSubtree(
                            key: const PageStorageKey('home-page'),
                            child: _buildHomePage(padding, s),
                          ),
                          1 => ExplorePage(
                            key: const PageStorageKey('explore-page'),
                            favorites: _favorites,
                            onFavorite: _toggleFavorite,
                            onOpenTripCreation: _openCreateTrip,
                            onOpenDestination: (name) =>
                                _openCreateTrip(destination: name),
                          ),
                          3 => SavedScreen(
                            favorites: _favorites,
                            onFavorite: _toggleFavorite,
                            embedded: true,
                            onExplore: () => _selectDestination(1),
                          ),
                          _ => ProfileScreen(
                            favorites: _favorites,
                            onFavorite: _toggleFavorite,
                            embedded: true,
                            onOpenSaved: () => _selectDestination(3),
                          ),
                        },
                      ),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: SafeArea(
                        top: false,
                        child: Padding(
                          padding: EdgeInsets.only(bottom: 36 * s),
                          child: Center(
                            child: YatraBottomNavigation(
                              scale: s,
                              currentIndex: _selectedDestination,
                              onLightSurface: _selectedDestination >= 3,
                              onDestinationSelected: _selectDestination,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    ),
  );

  Widget _buildHomePage(double padding, double scale) => Stack(
    children: [
      const Positioned.fill(
        child: RepaintBoundary(
          child: FittedBox(
            fit: BoxFit.fill,
            child: SizedBox(
              width: HomeStyle.designWidth,
              height: HomeStyle.designHeight,
              child: HomeBackground(scale: 1),
            ),
          ),
        ),
      ),
      SafeArea(
        child: CustomScrollView(
          key: const ValueKey('home-scroll'),
          controller: _scrollController,
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                padding,
                22 * scale,
                padding,
                math.max(120, 173 * scale),
              ),
              sliver: SliverList.list(
                children: [
                  HomeHeader(
                    scale: scale,
                    name: YatraSession.instance.name,
                    onProfile: () => _selectDestination(4),
                    onAssistant: !kIsWeb && offlineAssistantEnabled
                        ? () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const AssistantScreen(),
                              ),
                            );
                          }
                        : null,
                  ),
                  SizedBox(height: 41 * scale),
                  HomeSearchBar(scale: scale, onSearch: _openCreateTrip),
                  SizedBox(height: 41 * scale),
                  Text(
                    YatraSession.instance.trips.isEmpty
                        ? 'Your next journey'
                        : 'Continue planning',
                    style: HomeStyle.text(24 * scale),
                  ),
                  SizedBox(height: 14 * scale),
                  ContinuePlanningCard(
                    trip: YatraSession.instance.trips.firstOrNull,
                    browseLibrary:
                        AuthController.instance.signedIn &&
                        !AuthController.instance.isAdmin &&
                        YatraSession.instance.trips.isEmpty,
                    onContinue: _continueTrip,
                  ),
                  SizedBox(height: 30 * scale),
                  WhereNextCard(onCreateTrip: _openCreateTrip),
                  SizedBox(height: 27 * scale),
                  Text(
                    'Popular Destinations',
                    style: HomeStyle.text(24 * scale),
                  ),
                  SizedBox(height: 14 * scale),
                  for (var i = 0; i < _popularDestinations.length; i += 2) ...[
                    if (i > 0) SizedBox(height: 20 * scale),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: HomeDestinationCard(
                            name: _popularDestinations[i].name,
                            region: _popularDestinations[i].region,
                            image: _popularDestinations[i].image,
                            favorite: _favorites.contains(
                              _popularDestinations[i].name,
                            ),
                            onTap: () => _openCreateTrip(
                              destination: _popularDestinations[i].name,
                            ),
                            onFavorite: () =>
                                _toggleFavorite(_popularDestinations[i].name),
                          ),
                        ),
                        SizedBox(width: 20 * scale),
                        Expanded(
                          child: HomeDestinationCard(
                            name: _popularDestinations[i + 1].name,
                            region: _popularDestinations[i + 1].region,
                            image: _popularDestinations[i + 1].image,
                            favorite: _favorites.contains(
                              _popularDestinations[i + 1].name,
                            ),
                            onTap: () => _openCreateTrip(
                              destination: _popularDestinations[i + 1].name,
                            ),
                            onFavorite: () => _toggleFavorite(
                              _popularDestinations[i + 1].name,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

const _popularDestinations = popularDestinations;
