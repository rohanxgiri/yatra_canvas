import '../../widgets/yc_scaffold.dart';

import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

import '../../models/city.dart';
import '../../models/optimized_route.dart';
import '../../models/place.dart';
import '../../models/recommendation.dart';
import '../../models/saved_place.dart';
import '../../models/trip_start_location.dart';
import '../../services/place_service.dart';
import '../../services/city_pack_repository.dart';
import '../../config/api_config.dart';
import '../../services/hybrid_city_repository.dart';
import '../../services/internet_connectivity.dart';
import '../../services/offline_travel_assistant.dart';
import '../../services/place_image_prefetch_service.dart';
import '../../services/recommendation_cache.dart';
import '../../services/recommendation_service.dart';
import '../../services/request_correlation.dart';
import '../../services/route_optimization_service.dart';
import '../../services/saved_place_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../theme/yc_motion.dart';
import '../../models/weather_advisory.dart';
import '../../models/smart_replanning.dart';
import '../../services/weather_advisory_service.dart';
import '../../services/smart_replanning_service.dart';
import '../../models/itinerary_stop_status.dart';
import '../../models/trip_day.dart';
import '../../services/trip_service.dart';
import '../create_trip/plan_days_screen.dart';
import '../../widgets/place_card.dart';
import '../../widgets/place_image.dart';
import '../../widgets/selection_chip.dart';
import '../../widgets/yc_skeleton.dart';
import '../trip_map/trip_map_screen.dart';
import 'widgets/weather_advisory_card.dart';
import 'widgets/offline_assistant_sheet.dart';
import '../../services/offline_trip_context.dart';

enum _RecommendationDataState { cold, cached, partial, complete }

class _RecommendationRequestOutcome {
  const _RecommendationRequestOutcome.success(this.recommendations)
    : error = null,
      stackTrace = null;

  const _RecommendationRequestOutcome.failure(this.error, this.stackTrace)
    : recommendations = null;

  final List<Recommendation>? recommendations;
  final Object? error;
  final StackTrace? stackTrace;
}

class PlaceDiscoveryScreen extends StatefulWidget {
  const PlaceDiscoveryScreen({
    required this.city,
    this.requestId,
    this.tripId,
    this.tripPurposes = const <String>{},
    this.routeStartReady,
    this.durationDays,
    this.budget,
    this.startLocation,
    this.recommendationService,
    this.savedPlaceService,
    this.routeOptimizationService,
    this.weatherAdvisoryService,
    this.smartReplanningService,
    this.placeService,
    this.placeImagePrefetchService,
    this.recommendationCache,
    this.tripService,
    this.emptyRefreshPollDelay = const Duration(seconds: 2),
    this.maxEmptyRefreshPollAttempts = 3,
    super.key,
  }) : assert(maxEmptyRefreshPollAttempts >= 0);

  final City city;
  final String? requestId;
  final String? tripId;
  final Set<String> tripPurposes;
  final bool? routeStartReady;
  final int? durationDays;
  final String? budget;
  final TripStartLocation? startLocation;
  final RecommendationService? recommendationService;
  final SavedPlaceService? savedPlaceService;
  final RouteOptimizationService? routeOptimizationService;
  final WeatherAdvisoryService? weatherAdvisoryService;
  final SmartReplanningService? smartReplanningService;
  final PlaceService? placeService;
  final PlaceImagePrefetchService? placeImagePrefetchService;
  final RecommendationCache? recommendationCache;
  final TripService? tripService;
  final Duration emptyRefreshPollDelay;
  final int maxEmptyRefreshPollAttempts;

  @override
  State<PlaceDiscoveryScreen> createState() => _PlaceDiscoveryScreenState();
}

class _PlaceDiscoveryScreenState extends State<PlaceDiscoveryScreen>
    with WidgetsBindingObserver {
  late final RecommendationService _recommendationService;
  late final String _requestId;
  late final bool _ownsRecommendationService;
  late final SavedPlaceService _savedPlaceService;
  late final bool _ownsSavedPlaceService;
  late final RouteOptimizationService _routeOptimizationService;
  late final bool _ownsRouteOptimizationService;
  late final WeatherAdvisoryService _weatherAdvisoryService;
  late final bool _ownsWeatherAdvisoryService;
  late final SmartReplanningService _smartReplanningService;
  late final bool _ownsSmartReplanningService;
  late final PlaceService _placeService;
  late final bool _ownsPlaceService;
  late final PlaceImagePrefetchService _placeImagePrefetchService;
  late final RecommendationCache _recommendationCache;
  late final TripService _tripService;
  late final bool _ownsTripService;

  late final Set<PlaceCategory> _purposeCategories;
  final Set<PlaceCategory> _refinementCategories = {};
  PlaceCategory? _activeCategoryFilter;
  List<Recommendation> _recommendations = const [];
  List<SavedPlace> _savedPlaces = const [];
  List<TripDay> _tripDays = const [];
  bool _isLoadingTripDays = false;
  final Set<String> _updatingStopIds = {};
  List<WeatherAdvisory> _weatherAdvisories = const [];
  final Set<String> _dismissedAdvisoryIds = {};
  OptimizedRoute? _optimizedRoute;
  TripReplanImpact? _replanImpact;
  bool _isLoadingReplanPreview = false;
  final Set<String> _mutatingPlaceIds = {};
  String? _error;
  String? _savedError;
  String? _routeError;
  bool _isLoading = false;
  bool _isLoadingSavedPlaces = false;
  bool _isReordering = false;
  bool _isOptimizingRoute = false;
  final _selectionKey = GlobalKey();
  bool _hasRequested = false;
  bool _showRefinements = false;
  bool _refinementsDirty = false;
  int _requestGeneration = 0;
  String? _activeRecommendationProfileKey;
  String? _nextRecommendationCursor;
  bool _isLoadingMore = false;
  _RecommendationDataState _recommendationDataState =
      _RecommendationDataState.cold;
  RecommendationRefreshState _recommendationRefreshState =
      RecommendationRefreshState.idle;
  Timer? _emptyRefreshTimer;
  int _emptyRefreshPollCount = 0;
  bool _appIsActive = true;
  bool _preparedCity = false;
  Timer? _hybridRetry;
  StreamSubscription<bool>? _internetSubscription;
  bool? _internetAvailable;

  // Manual place search state
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounceTimer;
  bool _isSearchOpen = false;
  bool _isSearching = false;
  String? _searchError;
  List<PlaceSearchResult> _searchResults = const [];
  final Set<String> _resolvingResultIds = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _purposeCategories = _categoriesForPurposes(widget.tripPurposes);
    _showRefinements = _purposeCategories.isEmpty;
    _ownsRecommendationService = widget.recommendationService == null;
    _requestId = RequestCorrelation.resolve(widget.requestId ?? widget.tripId);
    _recommendationService =
        widget.recommendationService ??
        RecommendationService(requestId: _requestId);
    _ownsSavedPlaceService = widget.savedPlaceService == null;
    _savedPlaceService = widget.savedPlaceService ?? SavedPlaceService();
    _ownsRouteOptimizationService = widget.routeOptimizationService == null;
    _routeOptimizationService =
        widget.routeOptimizationService ?? RouteOptimizationService();
    _ownsWeatherAdvisoryService = widget.weatherAdvisoryService == null;
    _weatherAdvisoryService =
        widget.weatherAdvisoryService ?? WeatherAdvisoryService();
    _ownsSmartReplanningService = widget.smartReplanningService == null;
    _smartReplanningService =
        widget.smartReplanningService ?? SmartReplanningService();
    _ownsPlaceService = widget.placeService == null;
    _placeService = widget.placeService ?? PlaceService();
    _placeImagePrefetchService =
        widget.placeImagePrefetchService ?? PlaceImagePrefetchService();
    _recommendationCache = widget.recommendationCache ?? RecommendationCache();
    _ownsTripService = widget.tripService == null;
    _tripService = widget.tripService ?? TripService();
    if (_ownsRecommendationService && !kIsWeb && widget.city.id != null) {
      unawaited(_listenForEnrichment(widget.city.id!));
    }
    if (_tripId != null) {
      _loadSavedPlaces();
      _loadWeatherAdvisories();
      _loadTripDays();
    }
    if (_purposeCategories.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadRecommendations();
      });
    }
  }

  static Set<PlaceCategory> _categoriesForPurposes(Set<String> purposes) {
    final categories = <PlaceCategory>{};
    for (final purpose in purposes) {
      switch (purpose) {
        case 'Religious / Spiritual':
          categories.add(PlaceCategory.religious);
          break;
        case 'Culture & Heritage':
          categories.add(PlaceCategory.heritage);
          break;
        case 'Food Exploration':
          categories.add(PlaceCategory.food);
          break;
        case 'Photography':
          categories.addAll([PlaceCategory.tourism, PlaceCategory.heritage]);
          break;
        case 'Mixed Trip':
          categories.addAll(PlaceCategory.values);
          break;
        case 'Nature':
          categories.add(PlaceCategory.nature);
          break;
        case 'Shopping':
          categories.add(PlaceCategory.markets);
          break;
        case 'Sightseeing':
        case 'Relaxation':
        case 'Family Trip':
          categories.add(PlaceCategory.tourism);
          break;
      }
    }
    return categories;
  }

  Set<PlaceCategory> get _effectiveCategories =>
      _preparedCity &&
          _purposeCategories.isEmpty &&
          _refinementCategories.isEmpty
      ? PlaceCategory.values.toSet()
      : {..._purposeCategories, ..._refinementCategories};

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_internetSubscription?.cancel());
    _emptyRefreshTimer?.cancel();
    _hybridRetry?.cancel();
    CityPackRepository.shared.runtimeChanges.removeListener(
      _onRuntimePlacesChanged,
    );
    _searchDebounceTimer?.cancel();
    _searchController.dispose();
    if (_ownsPlaceService) _placeService.close();
    if (_ownsRecommendationService) _recommendationService.close();
    if (_ownsSavedPlaceService) _savedPlaceService.close();
    if (_ownsRouteOptimizationService) _routeOptimizationService.close();
    if (_ownsWeatherAdvisoryService) _weatherAdvisoryService.close();
    if (_ownsSmartReplanningService) _smartReplanningService.dispose();
    if (_ownsTripService) _tripService.close();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appIsActive = state == AppLifecycleState.resumed;
    if (!_appIsActive) {
      _emptyRefreshTimer?.cancel();
      _hybridRetry?.cancel();
      return;
    }
    if (_preparedCity) _startHybridRetry();
    if (_recommendations.isEmpty && _recommendationRefreshState.isActive) {
      _scheduleEmptyRefreshPoll(_requestGeneration);
    }
  }

  Future<void> _listenForEnrichment(String cityId) async {
    if (!await CityPackRepository.shared.hasCityPack(cityId) || !mounted) {
      return;
    }
    setState(() => _preparedCity = true);
    CityPackRepository.shared.runtimeChanges.addListener(
      _onRuntimePlacesChanged,
    );
    _internetSubscription = InternetConnectivity.changes.listen((available) {
      if (!mounted || _internetAvailable == available) return;
      final reconnect = _internetAvailable == false && available;
      setState(() => _internetAvailable = available);
      if (reconnect && _appIsActive) {
        HybridCityRepository.shared.retryAfterReconnect();
        _refreshHybrid();
      }
    }, onError: (Object _) {});
    if (_appIsActive) _startHybridRetry();
    if (!_hasRequested && _purposeCategories.isEmpty) {
      unawaited(_loadRecommendations());
    }
  }

  void _startHybridRetry() {
    _hybridRetry?.cancel();
    _refreshHybrid();
    _hybridRetry = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _refreshHybrid(),
    );
  }

  Iterable<String> get _hybridCategories => _activeCategoryFilter == null
      ? _effectiveCategories.map((category) => category.apiValue)
      : [_activeCategoryFilter!.apiValue];

  void _refreshHybrid() {
    final cityId = widget.city.id;
    if (cityId == null) return;
    final repository = HybridCityRepository.shared;
    if (_hasRequested) {
      unawaited(
        repository.refresh(ApiConfig.baseUrl, cityId, {
          'categories': _hybridCategories.toList(),
          'category_filter': _activeCategoryFilter?.apiValue,
          'purposes': widget.tripPurposes.toList(),
          'interests': _refinementCategories
              .map((category) => category.apiValue)
              .toList(),
        }, requestId: _requestId),
      );
    }
    final query = _searchController.text.trim();
    if (_isSearchOpen && query.isNotEmpty) {
      unawaited(repository.search(ApiConfig.baseUrl, cityId, query));
    }
  }

  void _onRuntimePlacesChanged() {
    final cityId = widget.city.id;
    if (cityId != null &&
        CityPackRepository.shared.runtimeChanges.value == cityId) {
      unawaited(_readRuntimePlaces(cityId));
    }
  }

  Future<void> _readRuntimePlaces(String cityId) async {
    final generation = _requestGeneration;
    final query = _searchController.text.trim();
    final repository = HybridCityRepository.shared;
    try {
      if (_hasRequested && _hybridCategories.isNotEmpty) {
        final snapshot = await repository.recommendations(
          cityId,
          _hybridCategories,
          limit: 10,
        );
        if (!mounted || generation != _requestGeneration) return;
        final updated = snapshot.places
            .map(
              (place) => Recommendation.fromJson(
                HybridCityRepository.recommendationRow(place),
              ),
            )
            .toList();
        setState(
          () => _recommendations = _mergeRecommendations(
            _recommendations,
            updated,
          ),
        );
      }
      if (_isSearchOpen && query.isNotEmpty) {
        final places = await repository.searchLocal(cityId, query, 10);
        if (!mounted ||
            !_isSearchOpen ||
            _searchController.text.trim() != query) {
          return;
        }
        setState(
          () => _searchResults = places
              .map(
                (place) => PlaceSearchResult.fromJson(
                  HybridCityRepository.searchRow(place),
                ),
              )
              .toList(),
        );
      }
    } on Object {
      // Existing visible data stays available if a cache refresh fails.
    }
  }

  String? get _tripId {
    final value = widget.tripId?.trim();
    return value == null || value.isEmpty ? null : value;
  }

  Future<void> _loadRecommendations({bool fromRefreshPoll = false}) async {
    if (!fromRefreshPoll) {
      _emptyRefreshTimer?.cancel();
      _emptyRefreshPollCount = 0;
    }
    final cityId = widget.city.id;
    if (cityId == null || cityId.isEmpty) {
      setState(() {
        _isLoading = false;
        _recommendationDataState = _RecommendationDataState.cold;
        _recommendationRefreshState = RecommendationRefreshState.refreshFailed;
        _error = 'Resolve this city before discovering nearby places.';
      });
      return;
    }

    final requestGeneration = ++_requestGeneration;
    final categories = PlaceCategory.values
        .where(_effectiveCategories.contains)
        .toList(growable: false);
    if (categories.isEmpty) {
      setState(() {
        _isLoading = false;
        _hasRequested = false;
        _recommendationDataState = _RecommendationDataState.cold;
        _recommendationRefreshState = RecommendationRefreshState.idle;
        _error = 'Choose at least one interest to discover places.';
      });
      return;
    }
    final cacheKey = _recommendationCache.profileKey(
      cityId: cityId,
      purposes: widget.tripPurposes,
      categories: categories,
      categoryFilter: _activeCategoryFilter,
    );
    final sameProfile = _activeRecommendationProfileKey == cacheKey;
    setState(() {
      _isLoading = true;
      _hasRequested = true;
      _error = null;
    });

    final syncStopwatch = Stopwatch()..start();
    final backendRequest = _recommendationService
        .getRecommendations(
          cityId,
          categories,
          limit: 10,
          tripId: _tripId,
          purposes: widget.tripPurposes,
          interests: _refinementCategories.map((c) => c.apiValue),
          categoryFilter: _activeCategoryFilter,
        )
        .then(
          _RecommendationRequestOutcome.success,
          onError: (Object error, StackTrace stackTrace) =>
              _RecommendationRequestOutcome.failure(error, stackTrace),
        );

    var renderedLocalSnapshot = false;
    final localStopwatch = Stopwatch()..start();
    final snapshot = await _recommendationCache.read(cacheKey);
    if (!mounted || requestGeneration != _requestGeneration) return;
    if (snapshot != null &&
        snapshot.isUsable &&
        snapshot.recommendations.isNotEmpty) {
      renderedLocalSnapshot = true;
      setState(() {
        _recommendations = snapshot.recommendations;
        _activeRecommendationProfileKey = cacheKey;
        _recommendationDataState = _RecommendationDataState.cached;
        _recommendationRefreshState = RecommendationRefreshState.refreshing;
      });
      developer.log(
        '[DISCOVER LOCAL RENDER] requestId=$_requestId '
        'count=${snapshot.recommendations.length} '
        'elapsedMs=${localStopwatch.elapsedMilliseconds} '
        'freshness=${snapshot.freshness.name}',
        name: 'PlaceDiscoveryScreen',
      );
    }

    try {
      developer.log(
        '[DISCOVER SYNC START] requestId=$_requestId city=$cityId '
        'localCacheCount='
        '${snapshot?.recommendations.length ?? 0}',
        name: 'PlaceDiscoveryScreen',
      );
      final backendOutcome = await backendRequest;
      if (backendOutcome.error case final error?) {
        Error.throwWithStackTrace(error, backendOutcome.stackTrace!);
      }
      final recommendations = backendOutcome.recommendations!;
      if (!mounted || requestGeneration != _requestGeneration) return;
      final refreshState = _recommendationService.lastRefreshState;
      final visibleRecommendations = sameProfile || renderedLocalSnapshot
          ? _mergeRecommendations(_recommendations, recommendations)
          : recommendations;
      final nextCursor = _recommendationService.nextCursor;
      final retainedCachedOnly =
          renderedLocalSnapshot && recommendations.isEmpty;
      final dataState = visibleRecommendations.isEmpty
          ? _RecommendationDataState.cold
          : retainedCachedOnly
          ? _RecommendationDataState.cached
          : refreshState.isActive ||
                refreshState == RecommendationRefreshState.refreshFailed ||
                nextCursor != null
          ? _RecommendationDataState.partial
          : _RecommendationDataState.complete;
      setState(() {
        _recommendations = visibleRecommendations;
        _activeRecommendationProfileKey = cacheKey;
        _nextRecommendationCursor = nextCursor;
        _recommendationDataState = dataState;
        _recommendationRefreshState = refreshState;
        _isLoading = false;
        _refinementsDirty = false;
        if (_purposeCategories.isNotEmpty) _showRefinements = false;
      });
      if (recommendations.isNotEmpty) {
        unawaited(
          _recommendationCache.write(cacheKey, cityId, visibleRecommendations),
        );
      }
      if (visibleRecommendations.isEmpty && refreshState.isActive) {
        _scheduleEmptyRefreshPoll(requestGeneration);
      } else {
        _emptyRefreshTimer?.cancel();
      }
      developer.log(
        '[DISCOVER SYNC SUCCESS] requestId=$_requestId '
        'count=${recommendations.length} '
        'elapsedMs=${syncStopwatch.elapsedMilliseconds}',
        name: 'PlaceDiscoveryScreen',
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || requestGeneration != _requestGeneration) return;
        unawaited(
          _placeImagePrefetchService.prefetchRecommendations(
            context,
            recommendations,
            requestId: _requestId,
          ),
        );
      });
    } on Object catch (error) {
      if (!mounted || requestGeneration != _requestGeneration) return;
      developer.log(
        '[DISCOVER SYNC FAILED] requestId=$_requestId '
        'runtimeType=${error.runtimeType}',
        name: 'PlaceDiscoveryScreen',
      );
      final friendlyMsg = _friendlyError(error);
      final hasVisibleRecommendations = _recommendations.isNotEmpty;
      setState(() {
        _recommendationRefreshState = RecommendationRefreshState.refreshFailed;
        if (_recommendations.isEmpty) {
          _recommendationDataState = _RecommendationDataState.cold;
          _error = friendlyMsg;
        }
        _isLoading = false;
      });
      if (hasVisibleRecommendations) {
        _showSavedMessage(friendlyMsg, isError: true);
      }
    }
  }

  void _scheduleEmptyRefreshPoll(int requestGeneration) {
    if (!mounted ||
        !_appIsActive ||
        _recommendations.isNotEmpty ||
        !_recommendationRefreshState.isActive ||
        _emptyRefreshPollCount >= widget.maxEmptyRefreshPollAttempts ||
        (_emptyRefreshTimer?.isActive ?? false)) {
      return;
    }
    _emptyRefreshTimer = Timer(widget.emptyRefreshPollDelay, () {
      if (!mounted ||
          !_appIsActive ||
          requestGeneration != _requestGeneration ||
          _recommendations.isNotEmpty ||
          !_recommendationRefreshState.isActive) {
        return;
      }
      _emptyRefreshPollCount++;
      unawaited(_loadRecommendations(fromRefreshPoll: true));
    });
  }

  Future<void> _loadMoreRecommendations() async {
    final cityId = widget.city.id;
    final cursor = _nextRecommendationCursor;
    if (cityId == null || cityId.isEmpty || cursor == null || _isLoadingMore) {
      return;
    }
    final categories = PlaceCategory.values
        .where(_effectiveCategories.contains)
        .toList(growable: false);
    final cacheKey = _activeRecommendationProfileKey;
    setState(() => _isLoadingMore = true);
    try {
      final additional = await _recommendationService.getRecommendations(
        cityId,
        categories,
        limit: 10,
        cursor: cursor,
        tripId: _tripId,
        purposes: widget.tripPurposes,
        interests: _refinementCategories.map((c) => c.apiValue),
        categoryFilter: _activeCategoryFilter,
      );
      if (!mounted) return;
      final merged = _mergeRecommendations(_recommendations, additional);
      setState(() {
        _recommendations = merged;
        _nextRecommendationCursor = _recommendationService.nextCursor;
        _recommendationRefreshState = _recommendationService.lastRefreshState;
        _recommendationDataState =
            _nextRecommendationCursor != null ||
                _recommendationRefreshState.isActive ||
                _recommendationRefreshState ==
                    RecommendationRefreshState.refreshFailed
            ? _RecommendationDataState.partial
            : _RecommendationDataState.complete;
        _isLoadingMore = false;
      });
      if (cacheKey != null) {
        unawaited(_recommendationCache.write(cacheKey, cityId, merged));
      }
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _isLoadingMore = false);
      _showSavedMessage(_friendlyError(error), isError: true);
    }
  }

  static List<Recommendation> _mergeRecommendations(
    List<Recommendation> visible,
    List<Recommendation> updated,
  ) {
    final updatedById = {for (final item in updated) item.id: item};
    final merged = <Recommendation>[];
    final seen = <String>{};
    for (final item in visible) {
      merged.add(updatedById[item.id] ?? item);
      seen.add(item.id);
    }
    for (final item in updated) {
      if (seen.add(item.id)) merged.add(item);
    }
    return merged;
  }

  void _setCategoryFilter(PlaceCategory? category) {
    setState(() {
      if (_activeCategoryFilter == category) {
        _activeCategoryFilter = null;
      } else {
        _activeCategoryFilter = category;
      }
    });
    _loadRecommendations();
  }

  void _toggleCategory(PlaceCategory category) {
    setState(() {
      if (_refinementCategories.contains(category)) {
        _refinementCategories.remove(category);
      } else {
        _refinementCategories.add(category);
      }
      _refinementsDirty = true;
      _error = null;
    });
  }

  Future<void> _loadSavedPlaces() async {
    final tripId = _tripId;
    if (tripId == null) return;
    setState(() {
      _isLoadingSavedPlaces = true;
      _savedError = null;
    });
    try {
      final savedPlaces = await _savedPlaceService.getSavedPlaces(tripId);
      if (!mounted) return;
      setState(() {
        _savedPlaces = savedPlaces;
        _isLoadingSavedPlaces = false;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoadingSavedPlaces = false;
        _savedError = _savedPlaceError(error);
      });
    }
  }

  Future<void> _loadWeatherAdvisories() async {
    final tripId = _tripId;
    if (tripId == null) return;
    try {
      final res = await _weatherAdvisoryService.getAdvisories(tripId);
      if (!mounted || res == null) return;
      setState(() {
        _weatherAdvisories = res.advisories;
      });
    } catch (_) {
      // Safe degradation: never block trip planning on weather errors
    }
  }

  Future<void> _loadTripDays() async {
    final tripId = _tripId;
    if (tripId == null) return;
    setState(() => _isLoadingTripDays = true);
    try {
      final days = await _tripService.getTripDays(tripId);
      if (!mounted) return;
      setState(() {
        _tripDays = days;
        _isLoadingTripDays = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoadingTripDays = false);
    }
  }

  Future<void> _showScheduleSheet(SavedPlace savedPlace) async {
    final tripId = _tripId;
    if (tripId == null) return;

    final validDays = _tripDays
        .where(
          (d) =>
              d.dayType != DayType.rest &&
              d.startTime != null &&
              d.endTime != null &&
              d.endTime != d.startTime,
        )
        .toList();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: AppColors.border,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Text(
                    'Schedule ${savedPlace.place.name}',
                    style: AppTextStyles.sectionTitle,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Choose when you would like to visit this place.',
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  ListTile(
                    leading: const Icon(
                      Icons.auto_awesome_rounded,
                      color: AppColors.teal,
                    ),
                    title: const Text('Let YatraCanvas decide'),
                    subtitle: const Text(
                      'Auto schedule on the best active day',
                    ),
                    trailing: savedPlace.assignmentMode == AssignmentMode.auto
                        ? const Icon(Icons.check_rounded, color: AppColors.teal)
                        : null,
                    onTap: () async {
                      Navigator.pop(sheetCtx);
                      await _updatePlaceAssignment(
                        savedPlace,
                        mode: AssignmentMode.auto,
                        assignedDayId: null,
                      );
                    },
                  ),
                  const Divider(),
                  if (validDays.isEmpty) ...[
                    const Padding(
                      padding: EdgeInsets.all(12),
                      child: Text(
                        'No active sightseeing days available. Configure trip days first.',
                        style: AppTextStyles.caption,
                      ),
                    ),
                  ] else ...[
                    for (final d in validDays) ...[
                      ListTile(
                        leading: const Icon(
                          Icons.calendar_today_rounded,
                          color: AppColors.teal,
                        ),
                        title: Text('Day ${d.dayNumber} · ${d.dayType.label}'),
                        subtitle: Text(
                          '${PlanDaysScreen.formatTimeDisplay(d.startTime)} – ${PlanDaysScreen.formatTimeDisplay(d.endTime)}',
                        ),
                        trailing:
                            savedPlace.assignmentMode ==
                                    AssignmentMode.locked &&
                                savedPlace.assignedDayId == d.id
                            ? const Icon(
                                Icons.check_rounded,
                                color: AppColors.teal,
                              )
                            : null,
                        onTap: () async {
                          Navigator.pop(sheetCtx);
                          await _updatePlaceAssignment(
                            savedPlace,
                            mode: AssignmentMode.locked,
                            assignedDayId: d.id,
                          );
                        },
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _updatePlaceAssignment(
    SavedPlace savedPlace, {
    required AssignmentMode mode,
    required String? assignedDayId,
  }) async {
    final tripId = _tripId;
    if (tripId == null) return;
    if (_mutatingPlaceIds.contains(savedPlace.placeId)) return;

    setState(() {
      _mutatingPlaceIds.add(savedPlace.placeId);
      _savedError = null;
    });

    try {
      final updated = await _savedPlaceService.updateAssignment(
        tripId,
        savedPlace.placeId,
        assignmentMode: mode,
        assignedDayId: assignedDayId,
      );
      if (!mounted) return;
      setState(() {
        _savedPlaces = [
          for (final sp in _savedPlaces)
            if (sp.placeId == savedPlace.placeId) updated else sp,
        ];
        _optimizedRoute = null;
      });
      final dayLabel = mode == AssignmentMode.auto
          ? 'Auto schedule'
          : 'Day ${_tripDays.where((d) => d.id == assignedDayId).firstOrNull?.dayNumber ?? ''}';
      _showSavedMessage('${savedPlace.place.name} set to $dayLabel.');
      await _checkReplanImpact();
    } on Object catch (error) {
      if (!mounted) return;
      final msg = _savedPlaceError(error);
      _showSavedMessage(msg, isError: true);
    } finally {
      if (mounted) {
        setState(() => _mutatingPlaceIds.remove(savedPlace.placeId));
      }
    }
  }

  Future<void> _updateStopStatus(
    OptimizedRoutePlace place,
    ItineraryStopStatus newStatus,
  ) async {
    final tripId = _tripId;
    if (tripId == null) return;
    final stopKey = place.id ?? place.placeId;
    if (_updatingStopIds.contains(stopKey)) return;

    setState(() => _updatingStopIds.add(stopKey));

    try {
      final updatedStop = await _smartReplanningService.updateStopStatus(
        tripId: tripId,
        stopOrPlaceId: place.id ?? place.placeId,
        isPlaceId: place.id == null,
        status: newStatus,
      );

      if (!mounted) return;

      if (_optimizedRoute != null) {
        final updatedPlaces = _optimizedRoute!.places.map((p) {
          if (p.placeId == place.placeId) {
            return OptimizedRoutePlace(
              id: updatedStop.id ?? p.id,
              placeId: p.placeId,
              name: p.name,
              dayNumber: p.dayNumber,
              visitOrder: p.visitOrder,
              distanceFromPrevious: p.distanceFromPrevious,
              travelTimeMinutes: p.travelTimeMinutes,
              plannedArrivalTime: p.plannedArrivalTime,
              plannedDepartureTime: p.plannedDepartureTime,
              visitDurationMinutes: p.visitDurationMinutes,
              isOpeningHoursKnown: p.isOpeningHoursKnown,
              status: updatedStop.status,
              category: updatedStop.category == 'other'
                  ? p.category
                  : updatedStop.category,
              normalizedCategory: updatedStop.normalizedCategory == 'other'
                  ? p.normalizedCategory
                  : updatedStop.normalizedCategory,
              image: updatedStop.image ?? p.image,
            );
          }
          return p;
        }).toList();

        setState(() {
          _optimizedRoute = OptimizedRoute(
            tripId: _optimizedRoute!.tripId,
            places: updatedPlaces,
            totalDistance: _optimizedRoute!.totalDistance,
            totalTravelTimeMinutes: _optimizedRoute!.totalTravelTimeMinutes,
            totalDays: _optimizedRoute!.totalDays,
            breaks: _optimizedRoute!.breaks,
            conflicts: _optimizedRoute!.conflicts,
            unscheduledPlaces: _optimizedRoute!.unscheduledPlaces,
            routeGeometry: _optimizedRoute!.routeGeometry,
          );
        });
      }

      _showSavedMessage('Marked ${place.name} as ${newStatus.name}.');
    } on Object catch (error) {
      if (!mounted) return;
      _showSavedMessage(
        error is SmartReplanningException
            ? error.message
            : 'Could not update stop status.',
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() => _updatingStopIds.remove(stopKey));
      }
    }
  }

  Future<void> _showMovePlaceSheet(OptimizedRoutePlace place) async {
    final tripId = _tripId;
    if (tripId == null) return;

    final candidateDays = _tripDays
        .where(
          (d) =>
              d.dayNumber != place.dayNumber &&
              d.dayType != DayType.rest &&
              d.startTime != null &&
              d.endTime != null &&
              d.endTime != d.startTime,
        )
        .toList();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: AppColors.border,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Text(
                    'Move ${place.name} to:',
                    style: AppTextStyles.sectionTitle,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Select an active sightseeing day to reschedule this stop.',
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (candidateDays.isEmpty) ...[
                    const Padding(
                      padding: EdgeInsets.all(12),
                      child: Text(
                        'No other sightseeing days available for moving.',
                        style: AppTextStyles.caption,
                      ),
                    ),
                  ] else ...[
                    for (final d in candidateDays) ...[
                      ListTile(
                        leading: const Icon(
                          Icons.calendar_today_rounded,
                          color: AppColors.teal,
                        ),
                        title: Text('Day ${d.dayNumber} · ${d.dayType.label}'),
                        subtitle: Text(
                          '${PlanDaysScreen.formatTimeDisplay(d.startTime)} – ${PlanDaysScreen.formatTimeDisplay(d.endTime)}',
                        ),
                        onTap: () async {
                          Navigator.pop(sheetCtx);
                          await _movePlaceToDay(place, d);
                        },
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _movePlaceToDay(
    OptimizedRoutePlace place,
    TripDay targetDay,
  ) async {
    final tripId = _tripId;
    if (tripId == null) return;
    final stopKey = place.id ?? place.placeId;
    if (_updatingStopIds.contains(stopKey)) return;

    setState(() => _updatingStopIds.add(stopKey));

    try {
      final response = await _smartReplanningService.movePlaceToDay(
        tripId: tripId,
        placeId: place.placeId,
        targetDayNumber: targetDay.dayNumber,
      );

      if (!mounted) return;

      if (!response.success) {
        setState(() => _updatingStopIds.remove(stopKey));
        if (response.reason == 'TARGET_DAY_INFEASIBLE') {
          await showDialog<void>(
            context: context,
            builder: (dialogCtx) => AlertDialog(
              title: const Text('Cannot Move Place'),
              content: Text(
                "This place doesn't fit into Day ${targetDay.dayNumber} with your current plan.",
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogCtx),
                  child: const Text('Cancel'),
                ),
                FilledButton.tonal(
                  onPressed: () {
                    Navigator.pop(dialogCtx);
                    _showMovePlaceSheet(place);
                  },
                  child: const Text('Choose another day'),
                ),
              ],
            ),
          );
        } else {
          _showSavedMessage(
            'Cannot move place: ${response.reason ?? 'Unknown reason'}',
            isError: true,
          );
        }
        return;
      }

      try {
        final freshRoute = await _smartReplanningService.getItinerary(tripId);
        if (!mounted) return;
        setState(() {
          _optimizedRoute = freshRoute;
        });
      } catch (_) {
        _loadSavedPlaces();
      }

      _showSavedMessage('Moved ${place.name} to Day ${targetDay.dayNumber}.');
    } on Object catch (error) {
      if (!mounted) return;
      _showSavedMessage(
        error is SmartReplanningException
            ? error.message
            : 'Could not move place.',
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() => _updatingStopIds.remove(stopKey));
      }
    }
  }

  Future<void> _checkReplanImpact() async {
    final tripId = _tripId;
    if (tripId == null || _optimizedRoute == null) return;
    try {
      final impact = await _smartReplanningService.getReplanImpact(tripId);
      if (!mounted) return;
      setState(() {
        _replanImpact = impact.isStale ? impact : null;
      });
    } catch (_) {
      // Safe degradation: never block trip planning
    }
  }

  Future<void> _showReplanPreviewDialog({OfflineTripChange? change}) async {
    final tripId = _tripId;
    if (tripId == null) return;
    setState(() => _isLoadingReplanPreview = true);

    try {
      final preview = await _smartReplanningService.getReplanPreview(
        tripId,
        change: change,
      );
      if (!mounted) return;
      setState(() => _isLoadingReplanPreview = false);
      if (preview.tripId != _tripId) return;

      await showDialog<void>(
        context: context,
        builder: (dialogCtx) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.auto_fix_high_rounded, color: AppColors.teal),
              SizedBox(width: 8),
              Expanded(child: Text('Proposed Re-plan')),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  preview.summary,
                  style: AppTextStyles.label.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (preview.addedPlaces.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Added to itinerary:',
                    style: AppTextStyles.caption.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  for (final place in preview.addedPlaces)
                    Padding(
                      padding: const EdgeInsets.only(left: 8, top: 2),
                      child: Text(
                        '• $place',
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.tealDark,
                        ),
                      ),
                    ),
                ],
                if (preview.removedPlaces.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Removed from itinerary:',
                    style: AppTextStyles.caption.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  for (final place in preview.removedPlaces)
                    Padding(
                      padding: const EdgeInsets.only(left: 8, top: 2),
                      child: Text(
                        '• $place',
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.error,
                        ),
                      ),
                    ),
                ],
                if (preview.movedPlaces.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Rescheduled stops:',
                    style: AppTextStyles.caption.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  for (final moved in preview.movedPlaces)
                    Padding(
                      padding: const EdgeInsets.only(left: 8, top: 2),
                      child: Text(
                        '• ${moved.name}: ${moved.moveDescription}',
                        style: AppTextStyles.caption,
                      ),
                    ),
                ],
                if (preview.travelTimeDeltaMinutes != 0) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceSoft,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.timelapse_rounded,
                          size: 16,
                          color: AppColors.textSecondary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Estimated travel change: ${preview.travelTimeDeltaMinutes > 0 ? "+${preview.travelTimeDeltaMinutes}" : "${preview.travelTimeDeltaMinutes}"} min',
                          style: AppTextStyles.caption.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (preview.conflicts.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.amber.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.amber.shade300),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Planning Advisory',
                          style: AppTextStyles.caption.copyWith(
                            color: Colors.amber.shade900,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        for (final conflict in preview.conflicts)
                          Text('• $conflict', style: AppTextStyles.caption),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogCtx).pop();
                setState(() => _replanImpact = null);
              },
              child: const Text('Keep current plan'),
            ),
            FilledButton(
              onPressed: () async {
                Navigator.of(dialogCtx).pop();
                if (_tripId != tripId) return;
                try {
                  final applied = await _smartReplanningService.applyReplan(
                    tripId,
                    localPreviewToken: preview.localPreviewToken,
                    change: change,
                  );
                  if (!mounted) return;
                  setState(() {
                    _optimizedRoute = applied;
                    _replanImpact = null;
                  });
                  _showSavedMessage('New itinerary applied.');
                  if (change != null) _loadSavedPlaces();
                  _loadWeatherAdvisories();
                } catch (e) {
                  _showSavedMessage(
                    'Failed to apply re-plan: $e',
                    isError: true,
                  );
                }
              },
              child: const Text('Apply new plan'),
            ),
          ],
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _isLoadingReplanPreview = false);
      _showSavedMessage(
        'Could not generate re-plan preview: $error',
        isError: true,
      );
    }
  }

  SavedPlace? _savedPlaceFor(String placeId) {
    for (final savedPlace in _savedPlaces) {
      if (savedPlace.placeId == placeId) return savedPlace;
    }
    return null;
  }

  Future<void> _toggleSavedPlace(Recommendation recommendation) async {
    final tripId = _tripId;
    if (tripId == null || _mutatingPlaceIds.contains(recommendation.id)) {
      return;
    }
    final existing = _savedPlaceFor(recommendation.id);
    setState(() {
      _mutatingPlaceIds.add(recommendation.id);
      _savedError = null;
      _routeError = null;
    });
    try {
      if (existing == null) {
        final savedPlace = await _savedPlaceService.addSavedPlace(
          tripId,
          recommendation.id,
          customOrder: _savedPlaces.length + 1,
        );
        if (!mounted) return;
        setState(() {
          _savedPlaces = [..._savedPlaces, savedPlace];
          _optimizedRoute = null;
        });
        _showSavedMessage('${recommendation.name} added to your trip.');
      } else {
        await _savedPlaceService.removeSavedPlace(tripId, recommendation.id);
        if (!mounted) return;
        setState(() {
          _optimizedRoute = null;
        });
        await _loadSavedPlaces();
        if (!mounted) return;
        _showSavedMessage('${recommendation.name} removed from your trip.');
      }
      await _checkReplanImpact();
    } on Object catch (error) {
      if (!mounted) return;
      if (existing == null &&
          error is SavedPlaceServiceException &&
          error.isConflict) {
        try {
          final authoritative = await _savedPlaceService.getSavedPlaces(tripId);
          if (!mounted) return;
          final isSaved = authoritative.any(
            (item) => item.placeId == recommendation.id,
          );
          if (isSaved) {
            setState(() {
              _savedPlaces = authoritative;
              _savedError = null;
            });
            _showSavedMessage('${recommendation.name} is already saved.');
            return;
          }
        } on Object {
          // Keep the original conflict as the actionable error.
        }
      }
      final message = _savedPlaceError(error);
      setState(() => _savedError = message);
      _showSavedMessage(message, isError: true);
    } finally {
      if (mounted) {
        setState(() => _mutatingPlaceIds.remove(recommendation.id));
      }
    }
  }

  Future<void> _removeSavedPlace(SavedPlace savedPlace) async {
    final tripId = _tripId;
    if (tripId == null || _mutatingPlaceIds.contains(savedPlace.placeId)) {
      return;
    }
    setState(() {
      _mutatingPlaceIds.add(savedPlace.placeId);
      _routeError = null;
    });
    try {
      await _savedPlaceService.removeSavedPlace(tripId, savedPlace.placeId);
      if (!mounted) return;
      setState(() {
        _savedPlaces = [
          for (final item in _savedPlaces)
            if (item.placeId != savedPlace.placeId) item,
        ];
        _optimizedRoute = null;
        _savedError = null;
      });
      await _loadSavedPlaces();
      await _checkReplanImpact();
    } on Object catch (error) {
      if (!mounted) return;
      final message = _savedPlaceError(error);
      setState(() => _savedError = message);
      _showSavedMessage(message, isError: true);
    } finally {
      if (mounted) {
        setState(() => _mutatingPlaceIds.remove(savedPlace.placeId));
      }
    }
  }

  void _onSearchChanged(String query) {
    _searchDebounceTimer?.cancel();
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      setState(() {
        _searchResults = const [];
        _searchError = null;
        _isSearching = false;
      });
      return;
    }
    _searchDebounceTimer = Timer(const Duration(milliseconds: 350), () {
      _performSearch(trimmed);
    });
  }

  Future<void> _performSearch(String query) async {
    final cityId = widget.city.id;
    if (cityId == null) return;
    setState(() {
      _isSearching = true;
      _searchError = null;
    });
    try {
      final results = await _placeService.searchPlaces(cityId, query);
      if (!mounted || _searchController.text.trim() != query) return;
      setState(() {
        _searchResults = results;
        _isSearching = false;
      });
    } on Object catch (error) {
      if (!mounted || _searchController.text.trim() != query) return;
      setState(() {
        _isSearching = false;
        _searchError = error is PlaceServiceException
            ? error.message
            : 'Could not search places. Please try again.';
      });
    }
  }

  Future<void> _addManualPlace(PlaceSearchResult result) async {
    final tripId = _tripId;
    if (tripId == null) return;
    final cityId = widget.city.id;
    if (cityId == null) return;

    final resultKey = result.externalPlaceId ?? result.placeId ?? result.name;
    if (_resolvingResultIds.contains(resultKey)) return;

    // Fast client-side duplicate check
    final alreadySaved = _savedPlaces.any(
      (sp) =>
          (result.placeId != null && sp.placeId == result.placeId) ||
          sp.place.name.trim().toLowerCase() ==
              result.name.trim().toLowerCase(),
    );
    if (alreadySaved) {
      _showSavedMessage('${result.name} is already in your selected places.');
      return;
    }

    setState(() {
      _resolvingResultIds.add(resultKey);
      _savedError = null;
      _routeError = null;
    });

    try {
      final place = await _placeService.resolvePlace(cityId, result);
      if (!mounted) return;

      if (_savedPlaces.any((sp) => sp.placeId == place.id)) {
        _showSavedMessage('${place.name} is already in your selected places.');
        return;
      }

      final savedPlace = await _savedPlaceService.addSavedPlace(
        tripId,
        place.id,
        customOrder: _savedPlaces.length + 1,
      );
      if (!mounted) return;

      setState(() {
        _savedPlaces = [..._savedPlaces, savedPlace];
        _optimizedRoute = null;
      });
      _showSavedMessage('${place.name} added to your trip.');
      await _checkReplanImpact();
    } on Object catch (error) {
      if (!mounted) return;
      final message = _savedPlaceError(error);
      setState(() => _savedError = message);
      _showSavedMessage(message, isError: true);
    } finally {
      if (mounted) {
        setState(() => _resolvingResultIds.remove(resultKey));
      }
    }
  }

  Widget _buildSearchResultTile(PlaceSearchResult result) {
    final isAlreadySaved = _savedPlaces.any(
      (sp) =>
          (result.placeId != null && sp.placeId == result.placeId) ||
          sp.place.name.trim().toLowerCase() ==
              result.name.trim().toLowerCase(),
    );
    final resultKey = result.externalPlaceId ?? result.placeId ?? result.name;
    final isAdding = _resolvingResultIds.contains(resultKey);

    return ListTile(
      dense: true,
      title: Text(result.name, style: AppTextStyles.cardTitle),
      subtitle: Text(
        [
          result.category,
          if (result.distanceMeters != null)
            '${(result.distanceMeters! / 1000).toStringAsFixed(1)} km away',
          if (result.address != null && result.address!.isNotEmpty)
            result.address!,
        ].join(' · '),
        style: AppTextStyles.caption,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: isAlreadySaved
          ? const Tooltip(
              message: 'Already in trip',
              child: Icon(Icons.check_circle_rounded, color: AppColors.success),
            )
          : isAdding
          ? const SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : FilledButton.tonal(
              key: ValueKey(
                'add-search-result-${result.placeId ?? result.externalPlaceId ?? result.name}',
              ),
              onPressed: _tripId == null ? null : () => _addManualPlace(result),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                visualDensity: VisualDensity.compact,
              ),
              child: const Text('Add to trip'),
            ),
    );
  }

  Future<void> _editSavedPlace(SavedPlace savedPlace) async {
    var draftNotes = savedPlace.notes ?? '';
    var priority = savedPlace.priority;
    var isLocked = savedPlace.isLocked;
    var mustVisit = savedPlace.mustVisit;
    final settings =
        await showDialog<
          ({String notes, int priority, bool isLocked, bool mustVisit})
        >(
          context: context,
          builder: (context) => StatefulBuilder(
            builder: (context, setDialogState) => AlertDialog(
              title: Text('Customize ${savedPlace.place.name}'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextFormField(
                      initialValue: draftNotes,
                      autofocus: true,
                      maxLength: 1000,
                      maxLines: 3,
                      onChanged: (value) => draftNotes = value,
                      decoration: const InputDecoration(
                        labelText: 'Notes',
                        hintText: 'Opening hours, must-try food, or a reminder',
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text('Priority $priority', style: AppTextStyles.label),
                    Slider(
                      value: priority.toDouble(),
                      min: 0,
                      max: 10,
                      divisions: 10,
                      label: '$priority',
                      onChanged: (value) =>
                          setDialogState(() => priority = value.round()),
                    ),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Must visit'),
                      subtitle: const Text(
                        'Keep this place in the final route',
                      ),
                      value: mustVisit,
                      onChanged: (value) =>
                          setDialogState(() => mustVisit = value),
                    ),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Lock this position'),
                      subtitle: Text(
                        'Keep it at position ${savedPlace.customOrder}',
                      ),
                      value: isLocked,
                      onChanged: (value) =>
                          setDialogState(() => isLocked = value),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop((
                    notes: draftNotes,
                    priority: priority,
                    isLocked: isLocked,
                    mustVisit: mustVisit,
                  )),
                  child: const Text('Save preferences'),
                ),
              ],
            ),
          ),
        );
    if (settings == null || !mounted || _tripId == null) return;

    setState(() {
      _mutatingPlaceIds.add(savedPlace.placeId);
      _routeError = null;
    });
    try {
      final updated = await _savedPlaceService.updateSettings(
        _tripId!,
        savedPlace.placeId,
        notes: settings.notes,
        priority: settings.priority,
        isLocked: settings.isLocked,
        mustVisit: settings.mustVisit,
        customOrder: savedPlace.customOrder,
      );
      if (!mounted) return;
      setState(() {
        _savedPlaces = [
          for (final item in _savedPlaces)
            if (item.placeId == updated.placeId) updated else item,
        ];
      });
      final constraintsChanged =
          settings.priority != savedPlace.priority ||
          settings.isLocked != savedPlace.isLocked ||
          settings.mustVisit != savedPlace.mustVisit;
      if (constraintsChanged) {
        await _checkReplanImpact();
      }
    } on Object catch (error) {
      if (!mounted) return;
      final message = _savedPlaceError(error);
      setState(() => _savedError = message);
      _showSavedMessage(message, isError: true);
    } finally {
      if (mounted) {
        setState(() => _mutatingPlaceIds.remove(savedPlace.placeId));
      }
    }
  }

  Future<void> _reorderSavedPlaces(int oldIndex, int newIndex) async {
    final tripId = _tripId;
    if (tripId == null || _isReordering) return;
    if (newIndex == oldIndex) return;

    final previous = List<SavedPlace>.of(_savedPlaces);
    final reordered = List<SavedPlace>.of(_savedPlaces);
    final moved = reordered.removeAt(oldIndex);
    reordered.insert(newIndex, moved);
    setState(() {
      _savedPlaces = reordered;
      _isReordering = true;
      _savedError = null;
      _routeError = null;
    });

    try {
      final saved = await _savedPlaceService.reorderSavedPlaces(
        tripId,
        reordered.map((item) => item.placeId).toList(growable: false),
      );
      if (!mounted) return;
      setState(() => _savedPlaces = saved);
      await _checkReplanImpact();
    } on Object catch (error) {
      if (!mounted) return;
      final message = _savedPlaceError(error);
      try {
        final authoritative = await _savedPlaceService.getSavedPlaces(tripId);
        if (!mounted) return;
        setState(() {
          _savedPlaces = authoritative;
          _savedError = message;
        });
      } on Object {
        if (!mounted) return;
        setState(() {
          _savedPlaces = previous;
          _savedError = message;
        });
      }
      _showSavedMessage(message, isError: true);
    } finally {
      if (mounted) setState(() => _isReordering = false);
    }
  }

  Future<void> _optimizeRoute() async {
    final tripId = _tripId;
    if (tripId == null || _savedPlaces.isEmpty || _isOptimizingRoute) {
      return;
    }
    setState(() {
      _isOptimizingRoute = true;
      _routeError = null;
    });
    try {
      final route = await _routeOptimizationService.optimizeRoute(tripId);
      if (!mounted) return;
      setState(() {
        _optimizedRoute = route;
        _replanImpact = null;
      });
      _loadWeatherAdvisories();
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _routeError = _routeOptimizationError(error));
    } finally {
      if (mounted) setState(() => _isOptimizingRoute = false);
    }
  }

  String _routeOptimizationError(Object error) {
    if (error is TimeoutException) {
      return 'Route optimization took too long. Please try again.';
    }
    if (error is RouteOptimizationServiceException) return error.message;
    return 'Could not optimize this route. Please try again.';
  }

  String _savedPlaceError(Object error) {
    if (error is TimeoutException) {
      return 'Saving places took too long. Please try again.';
    }
    if (error is SavedPlaceServiceException) return error.message;
    return 'Could not update your selected places.';
  }

  void _showSavedMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppColors.error : AppColors.charcoal,
      ),
    );
  }

  String _friendlyError(Object error) {
    if (error is TimeoutException) {
      return 'Place data took longer than expected. Your trip choices are safe—try again.';
    }
    if (error is RecommendationServiceException) return error.message;
    return 'Could not load nearby places. Check your connection and try again.';
  }

  @override
  Widget build(BuildContext context) {
    final assistantCityId = widget.city.id;
    return YCScaffold(
      appBar: AppBar(
        title: const Text('Discover places'),
        actions: [
          if (offlineAssistantEnabled && !kIsWeb && assistantCityId != null)
            FutureBuilder<bool>(
              future: CityPackRepository.shared.hasCityPack(assistantCityId),
              builder: (context, snapshot) => snapshot.data == true
                  ? IconButton(
                      tooltip: 'Ask about ${widget.city.name}',
                      icon: const Icon(Icons.question_answer_outlined),
                      onPressed: () => showOfflineAssistant(
                        context,
                        cityId: assistantCityId,
                        cityName: widget.city.name,
                        tripId: _tripId,
                        preferences: _effectiveCategories,
                        itinerary: _optimizedRoute,
                        trip: OfflineTripContext(
                          days: _tripDays,
                          selections: _savedPlaces,
                          startLocation: widget.startLocation,
                          budget: widget.budget,
                        ),
                        reviewReplan: _tripId == null
                            ? null
                            : _showReplanPreviewDialog,
                        reviewChange: _tripId?.startsWith('offline_') == true
                            ? (change) =>
                                  _showReplanPreviewDialog(change: change)
                            : null,
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
        ],
      ),
      bottomNavigationBar: _tripId == null
          ? null
          : SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
                child: FilledButton(
                  onPressed: () {
                    final target = _selectionKey.currentContext;
                    if (target != null) {
                      Scrollable.ensureVisible(
                        target,
                        duration: const Duration(milliseconds: 280),
                      );
                    }
                  },
                  child: Text(
                    'Review ${_savedPlaces.length} selected ${_savedPlaces.length == 1 ? 'place' : 'places'}',
                  ),
                ),
              ),
            ),
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          onRefresh: _hasRequested ? _loadRecommendations : () async {},
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _CityContext(city: widget.city),
                const SizedBox(height: 24),
                if (_purposeCategories.isNotEmpty) ...[
                  Text(
                    'Recommended for your trip',
                    style: AppTextStyles.sectionTitle,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Based on why you chose to visit ${widget.city.name}.',
                    style: AppTextStyles.bodyMuted,
                  ),
                  const SizedBox(height: 12),
                  _TripPreferenceContext(purposes: widget.tripPurposes),
                ] else ...[
                  Text(
                    'Choose what you’d like to see',
                    style: AppTextStyles.sectionTitle,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Select one or more interests for ${widget.city.name}.',
                    style: AppTextStyles.bodyMuted,
                  ),
                ],
                if (_purposeCategories.length <
                    PlaceCategory.values.length) ...[
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: _isLoading
                          ? null
                          : () => setState(
                              () => _showRefinements = !_showRefinements,
                            ),
                      icon: Icon(
                        _showRefinements
                            ? Icons.expand_less_rounded
                            : Icons.tune_rounded,
                      ),
                      label: Text(
                        _showRefinements
                            ? 'Hide extra interests'
                            : _refinementCategories.isEmpty
                            ? 'Add another interest'
                            : '${_refinementCategories.length} extra ${_refinementCategories.length == 1 ? 'interest' : 'interests'}',
                      ),
                    ),
                  ),
                ],
                if (_showRefinements) ...[
                  const SizedBox(height: 4),
                  _RefinementPanel(
                    categories: PlaceCategory.values
                        .where(
                          (category) => !_purposeCategories.contains(category),
                        )
                        .toList(growable: false),
                    selectedCategories: _refinementCategories,
                    enabled: !_isLoading,
                    onToggle: _toggleCategory,
                    onApply:
                        _effectiveCategories.isEmpty ||
                            _isLoading ||
                            (_hasRequested && !_refinementsDirty)
                        ? null
                        : _loadRecommendations,
                    applyLabel: _hasRequested
                        ? 'Update recommendations'
                        : 'Show matching places',
                  ),
                ],
                if (_hasRequested && _effectiveCategories.length > 1) ...[
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _CategoryFilterChip(
                        label: 'All',
                        selected: _activeCategoryFilter == null,
                        enabled: !_isLoading,
                        onSelected: () => _setCategoryFilter(null),
                      ),
                      for (final cat in _effectiveCategories)
                        _CategoryFilterChip(
                          key: ValueKey('filter_${cat.apiValue}'),
                          label: cat.label,
                          selected: _activeCategoryFilter == cat,
                          enabled: !_isLoading,
                          onSelected: () => _setCategoryFilter(cat),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 22),
                _buildAnimatedResults(),
                const SizedBox(height: 24),
                _buildSavedPlacesSection(),
                const SizedBox(height: 12),
                Text(
                  'Place data © OpenStreetMap contributors • ODbL\n'
                  'https://www.openstreetmap.org/copyright',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.caption,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSavedPlacesSection() {
    return Container(
      key: _selectionKey,
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A000000),
            blurRadius: 16,
            offset: Offset(0, 4),
          ),
        ],
        border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Selected places',
                  style: AppTextStyles.sectionTitle,
                ),
              ),
              if (_tripId != null)
                Text(
                  '${_savedPlaces.length} saved',
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.success,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
          if (_tripId != null && _savedPlaces.isNotEmpty) ...[
            const SizedBox(height: 10),
            InkWell(
              key: const ValueKey('plan-your-days-button'),
              borderRadius: BorderRadius.circular(10),
              onTap: () async {
                await Navigator.push(
                  context,
                  YCRoutes.standard<void>(
                    builder: (_) => PlanDaysScreen(
                      tripId: _tripId!,
                      tripService: _tripService,
                    ),
                  ),
                );
                _loadTripDays();
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surfaceSoft,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.calendar_month_rounded,
                      size: 16,
                      color: AppColors.teal,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Plan your days (Full, Half, Rest, Travel)',
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.charcoal,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (_isLoadingTripDays)
                      const SizedBox.square(
                        dimension: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    else
                      const Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: AppColors.textTertiary,
                      ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 4),
          Text(
            _tripId == null
                ? 'Create a trip to keep these places in your plan.'
                : 'Changes save automatically. Drag the handle to reorder.',
            style: AppTextStyles.bodyMuted,
          ),
          const SizedBox(height: 16),
          if (!_isSearchOpen)
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                key: const ValueKey('open-place-search-button'),
                onPressed: () => setState(() => _isSearchOpen = true),
                icon: const Icon(Icons.search_rounded),
                label: const Text('Search another place'),
              ),
            )
          else ...[
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const ValueKey('manual-place-search-field'),
                    controller: _searchController,
                    autofocus: true,
                    onChanged: _onSearchChanged,
                    decoration: InputDecoration(
                      hintText: 'Search places in ${widget.city.name}…',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _isSearching
                          ? const Padding(
                              padding: EdgeInsets.all(12),
                              child: SizedBox.square(
                                dimension: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                            )
                          : _searchController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear_rounded),
                              onPressed: () {
                                _searchController.clear();
                                _onSearchChanged('');
                              },
                            )
                          : null,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  key: const ValueKey('close-place-search-button'),
                  icon: const Icon(Icons.close_rounded),
                  tooltip: 'Close search',
                  onPressed: () {
                    setState(() {
                      _isSearchOpen = false;
                      _searchController.clear();
                      _searchResults = const [];
                      _searchError = null;
                      _isSearching = false;
                    });
                  },
                ),
              ],
            ),
            if (_searchError != null) ...[
              const SizedBox(height: 8),
              Text(
                _searchError!,
                style: AppTextStyles.caption.copyWith(color: AppColors.error),
              ),
            ],
            if (_searchResults.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest
                      .withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  children: [
                    for (var i = 0; i < _searchResults.length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      _buildSearchResultTile(_searchResults[i]),
                    ],
                  ],
                ),
              ),
            ] else if (_searchController.text.trim().isNotEmpty &&
                !_isSearching) ...[
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  'No matching places found near ${widget.city.name}.',
                  style: AppTextStyles.caption,
                ),
              ),
            ],
          ],
          const SizedBox(height: 16),
          if (_tripId == null)
            const _PersistenceNotice()
          else if (_isLoadingSavedPlaces && _savedPlaces.isEmpty)
            const LinearProgressIndicator(minHeight: 3)
          else if (_savedError != null && _savedPlaces.isEmpty)
            _InlineSavedError(message: _savedError!, onRetry: _loadSavedPlaces)
          else if (_savedPlaces.isEmpty)
            const _EmptySavedPlaces()
          else
            ReorderableListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: false,
              itemCount: _savedPlaces.length,
              onReorderItem: _reorderSavedPlaces,
              proxyDecorator: (child, _, animation) => AnimatedBuilder(
                animation: animation,
                child: child,
                builder: (context, child) => Material(
                  color: Colors.transparent,
                  elevation: 3 * animation.value,
                  borderRadius: BorderRadius.circular(16),
                  child: child,
                ),
              ),
              itemBuilder: (context, index) {
                final savedPlace = _savedPlaces[index];
                return Padding(
                  key: ValueKey(savedPlace.placeId),
                  padding: EdgeInsets.only(
                    bottom: index == _savedPlaces.length - 1 ? 0 : 9,
                  ),
                  child: _SavedPlaceTile(
                    savedPlace: savedPlace,
                    index: index,
                    busy: _mutatingPlaceIds.contains(savedPlace.placeId),
                    dragEnabled: !_isReordering,
                    tripDays: _tripDays,
                    onSchedule: () => _showScheduleSheet(savedPlace),
                    onNotes: () => _editSavedPlace(savedPlace),
                    onRemove: () => _removeSavedPlace(savedPlace),
                  ),
                );
              },
            ),
          if (_tripId != null) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed:
                    _savedPlaces.isEmpty ||
                        widget.routeStartReady == false ||
                        _isLoadingSavedPlaces ||
                        _isReordering ||
                        _mutatingPlaceIds.isNotEmpty ||
                        _isOptimizingRoute
                    ? null
                    : _optimizeRoute,
                icon: _isOptimizingRoute
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.alt_route_rounded),
                label: Text(
                  _isOptimizingRoute ? 'Optimizing…' : 'Optimize Route',
                ),
              ),
            ),
            if (_isOptimizingRoute && _optimizedRoute == null)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: _ItinerarySkeleton(
                  dayCount:
                      (_tripDays.isNotEmpty
                              ? _tripDays
                                    .where((day) => day.dayType != DayType.rest)
                                    .length
                              : widget.durationDays ?? 2)
                          .clamp(1, 3)
                          .toInt(),
                ),
              ),
            const SizedBox(height: 7),
            Text(
              'Travel times and distances are approximate.',
              style: AppTextStyles.caption,
            ),
            if (_savedPlaces.isEmpty) ...[
              const SizedBox(height: 7),
              Text(
                'Add a place to calculate a practical route.',
                style: AppTextStyles.caption,
              ),
            ],
            if (widget.routeStartReady == false) ...[
              const SizedBox(height: 7),
              Text(
                'Choose a precise trip start location before optimizing.',
                style: AppTextStyles.caption.copyWith(color: AppColors.error),
              ),
            ],
            if (_routeError case final routeError?) ...[
              const SizedBox(height: 10),
              _RouteError(message: routeError, onRetry: _optimizeRoute),
            ],
            if (_weatherAdvisories.isNotEmpty && _tripId != null) ...[
              for (final advisory in _weatherAdvisories)
                if (!_dismissedAdvisoryIds.contains(advisory.id)) ...[
                  const SizedBox(height: 12),
                  WeatherAdvisoryCard(
                    tripId: _tripId!,
                    advisory: advisory,
                    weatherService: _weatherAdvisoryService,
                    onDismiss: () {
                      setState(() {
                        _dismissedAdvisoryIds.add(advisory.id);
                      });
                    },
                    onApplied: () {
                      _loadSavedPlaces();
                      _optimizeRoute();
                      _loadWeatherAdvisories();
                    },
                  ),
                ],
            ],
            if (_replanImpact case final impact?) ...[
              const SizedBox(height: 12),
              _ReplanAdvisoryCard(
                impact: impact,
                isLoading: _isLoadingReplanPreview,
                onReview: _showReplanPreviewDialog,
                onDismiss: () => setState(() => _replanImpact = null),
              ),
            ],
            if (_optimizedRoute case final route?) ...[
              const SizedBox(height: 12),
              _OptimizedRouteCard(
                route: route,
                cityName: widget.city.name,
                tripDays: _tripDays,
                onUpdateStopStatus: _updateStopStatus,
                onMovePlace: _showMovePlaceSheet,
                updatingStopIds: _updatingStopIds,
              ),
            ],
            const SizedBox(height: 12),
            if (_tripId != null)
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      YCRoutes.detail<void>(
                        builder: (_) => TripMapScreen(
                          tripId: _tripId!,
                          cityId: widget.city.id,
                          initialStartLocation: widget.startLocation,
                          initialSavedPlaces: _savedPlaces,
                          initialOptimizedRoute: _optimizedRoute,
                          initialRouteGeometry: _optimizedRoute?.routeGeometry,
                          initialDurationDays:
                              widget.durationDays ?? _optimizedRoute?.totalDays,
                          initialTripDays: _tripDays,
                          onItineraryChanged: (route) {
                            if (mounted) {
                              setState(() => _optimizedRoute = route);
                            }
                          },
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.map_rounded),
                  label: const Text('Open Interactive Map'),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildAnimatedResults() {
    final results = _buildResults();
    return YCContentEntrance(key: ValueKey(results.key), child: results);
  }

  Widget _buildResults() {
    if (_recommendations.isEmpty &&
        _hasRequested &&
        _recommendationRefreshState.isActive) {
      return _PlacePreparationState(
        key: const ValueKey('place-preparation-state'),
        cityName: widget.city.name,
        showRetry: _emptyRefreshPollCount >= widget.maxEmptyRefreshPollAttempts,
        onRetry: _loadRecommendations,
      );
    }
    if (_isLoading && _recommendations.isEmpty) {
      return _PlaceResultsSkeleton(
        key: const ValueKey('loading-recommendations'),
      );
    }
    if (_error case final error?) {
      if (_recommendations.isEmpty) {
        return _DiscoveryError(
          key: const ValueKey('error'),
          message: error,
          onRetry: _loadRecommendations,
        );
      }
    }
    if (!_hasRequested) {
      return const _DiscoveryStatus(
        key: ValueKey('choose-interests'),
        icon: Icons.tune_rounded,
        title: 'Build your recommendation mix',
        message:
            'Choose interests, then ask YatraCanvas to rank nearby places.',
      );
    }
    if (_recommendations.isEmpty) {
      return const _DiscoveryStatus(
        key: ValueKey('empty-recommendations'),
        icon: Icons.explore_off_outlined,
        title: 'No matching places found',
        message: 'Try a different interest mix or pull down to check again.',
      );
    }

    return KeyedSubtree(
      key: ValueKey('recommendation-data-${_recommendationDataState.name}'),
      child: Column(
        key: const ValueKey('ranked-recommendations'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_preparedCity)
            ValueListenableBuilder(
              valueListenable: HybridCityRepository.shared.status,
              builder: (context, states, _) {
                final label = _internetAvailable == false
                    ? 'Offline · showing places on this device'
                    : switch (states[widget.city.id]) {
                        CitySyncState.checking || CitySyncState.updating =>
                          'Checking for more places online…',
                        CitySyncState.slow =>
                          'Online updates are taking longer than usual',
                        CitySyncState.unreachable =>
                          'YatraCanvas is temporarily unreachable',
                        CitySyncState.providerUnavailable =>
                          'Some online updates are unavailable',
                        _ => null,
                      };
                return label == null
                    ? const SizedBox.shrink()
                    : Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Semantics(
                          liveRegion: true,
                          child: Text(label, style: AppTextStyles.bodyMuted),
                        ),
                      );
              },
            ),
          if (_recommendationRefreshState.isActive ||
              _recommendationRefreshState ==
                  RecommendationRefreshState.refreshFailed) ...[
            _RecommendationRefreshNotice(state: _recommendationRefreshState),
            const SizedBox(height: 12),
          ],
          Row(
            children: [
              Expanded(
                child: Text(
                  '${_recommendations.length} ranked ${_recommendations.length == 1 ? 'place' : 'places'}',
                  style: AppTextStyles.sectionTitle,
                ),
              ),
              const Icon(
                Icons.swipe_down_rounded,
                size: 18,
                color: AppColors.textTertiary,
              ),
            ],
          ),
          const SizedBox(height: 14),
          for (var index = 0; index < _recommendations.length; index++) ...[
            Builder(
              builder: (context) {
                final recommendation = _recommendations[index];
                final selected =
                    recommendation.isSaved ||
                    _savedPlaceFor(recommendation.id) != null;
                final busy = _mutatingPlaceIds.contains(recommendation.id);
                final summary = _placeSummary(recommendation);
                return PlaceCard(
                  placeId: recommendation.id,
                  onTap: () {
                    final cityId = widget.city.id;
                    if (_preparedCity &&
                        cityId != null &&
                        _internetAvailable != false) {
                      unawaited(
                        HybridCityRepository.shared.enrichPlace(
                          ApiConfig.baseUrl,
                          cityId,
                          recommendation.id,
                          recommendation.name,
                        ),
                      );
                    }
                    showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      useSafeArea: true,
                      showDragHandle: true,
                      sheetAnimationStyle:
                          MediaQuery.disableAnimationsOf(context)
                          ? AnimationStyle.noAnimation
                          : const AnimationStyle(
                              duration: YCMotion.navigation,
                              reverseDuration: YCMotion.component,
                            ),
                      builder: (sheetContext) => SafeArea(
                        top: false,
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              AspectRatio(
                                aspectRatio: 4 / 3,
                                child: PlaceImage(
                                  placeId: recommendation.id,
                                  name: recommendation.name,
                                  image: recommendation.image,
                                  cityName: widget.city.name,
                                  normalizedCategory:
                                      recommendation.normalizedCategory,
                                  rawCategory: recommendation.category,
                                  borderRadius: BorderRadius.circular(18),
                                  showAttribution: true,
                                ),
                              ),
                              const SizedBox(height: 18),
                              Text(
                                recommendation.name,
                                style: AppTextStyles.pageTitle,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                _categoryLabel(recommendation.category),
                                style: AppTextStyles.label,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                _matchDescription(recommendation),
                                style: AppTextStyles.bodyLarge,
                              ),
                              const SizedBox(height: 12),
                              const Text(
                                'About this place',
                                style: AppTextStyles.label,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                summary ??
                                    'Summary unavailable for this place.',
                                style: summary == null
                                    ? AppTextStyles.bodyMuted
                                    : AppTextStyles.body,
                              ),
                              if (recommendation.placeDetails?.address
                                  case final address?
                                  when address.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Text(address, style: AppTextStyles.bodyMuted),
                              ],
                              if (recommendation.placeDetails?.website
                                  case final website?
                                  when website.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                SelectableText(
                                  website,
                                  style: AppTextStyles.bodyMuted,
                                ),
                              ],
                              if (recommendation
                                      .placeDetails
                                      ?.recommendedVisitMinutes
                                  case final duration? when duration > 0) ...[
                                const SizedBox(height: 8),
                                Text(
                                  'Suggested visit · $duration min',
                                  style: AppTextStyles.bodyMuted,
                                ),
                              ],
                              if (offlineAssistantEnabled &&
                                  !kIsWeb &&
                                  (recommendation.placeDetails?.baseSource ==
                                          'city_pack' ||
                                      recommendation.placeDetails?.baseSource ==
                                          'runtime_api') &&
                                  widget.city.id != null)
                                TextButton.icon(
                                  onPressed: () => showOfflineAssistant(
                                    sheetContext,
                                    cityId: widget.city.id!,
                                    cityName: widget.city.name,
                                    tripId: _tripId,
                                    placeId: recommendation.id,
                                    placeName: recommendation.name,
                                    preferences: _effectiveCategories,
                                    itinerary: _optimizedRoute,
                                    trip: OfflineTripContext(
                                      days: _tripDays,
                                      selections: _savedPlaces,
                                      startLocation: widget.startLocation,
                                      budget: widget.budget,
                                    ),
                                    reviewReplan: _tripId == null
                                        ? null
                                        : _showReplanPreviewDialog,
                                    reviewChange:
                                        _tripId?.startsWith('offline_') == true
                                        ? (change) => _showReplanPreviewDialog(
                                            change: change,
                                          )
                                        : null,
                                  ),
                                  icon: const Icon(
                                    Icons.question_answer_outlined,
                                  ),
                                  label: const Text('Ask about this place'),
                                ),
                              const SizedBox(height: 12),
                              Text(
                                _recommendationMeta(recommendation),
                                style: AppTextStyles.bodyMuted,
                              ),
                              const SizedBox(height: 16),
                              Text(
                                recommendation.placeDetails == null
                                    ? 'Opening hours have not been provided for this recommendation.'
                                    : recommendation
                                              .placeDetails!
                                              .rawOpeningHours
                                              ?.isNotEmpty ==
                                          true
                                    ? 'Opening hours${recommendation.placeDetails!.hoursVerification == 'VERIFIED' ? '' : ' (unverified)'}: ${recommendation.placeDetails!.rawOpeningHours}'
                                    : 'Opening hours unavailable. Check before visiting.',
                                style: AppTextStyles.bodyMuted,
                              ),
                              if (kDebugMode &&
                                  recommendation.placeDetails != null) ...[
                                const SizedBox(height: 12),
                                SelectableText(
                                  'place_id: ${recommendation.id}\ncity_id: ${widget.city.id}\npack: ${recommendation.placeDetails!.packVersion}\nhours: ${recommendation.placeDetails!.hoursVerification}',
                                  style: AppTextStyles.caption,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                  name: recommendation.name,
                  cityName: widget.city.name,
                  category: _categoryLabel(recommendation.category),
                  normalizedCategory: recommendation.normalizedCategory,
                  imageData: recommendation.image,
                  description: _matchDescription(recommendation),
                  meta: _recommendationMeta(recommendation),
                  selected: selected,
                  actionLabel: _tripId == null
                      ? 'Save trip first'
                      : selected
                      ? 'Remove'
                      : 'Add',
                  actionIcon: selected
                      ? Icons.remove_circle_outline_rounded
                      : Icons.add_circle_outline_rounded,
                  actionBusy: busy,
                  onAction: _tripId == null || busy
                      ? null
                      : () => _toggleSavedPlace(recommendation),
                );
              },
            ),
            if (index != _recommendations.length - 1)
              const SizedBox(height: 12),
          ],
          if (_isLoading || _isLoadingMore) ...[
            const SizedBox(height: 16),
            const _AdditionalPlaceSkeletons(),
          ] else if (_nextRecommendationCursor != null) ...[
            const SizedBox(height: 16),
            Center(
              child: OutlinedButton.icon(
                key: const ValueKey('load-more-recommendations'),
                onPressed: _loadMoreRecommendations,
                icon: const Icon(Icons.expand_more_rounded),
                label: const Text('Show more places'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _matchDescription(Recommendation recommendation) {
    if (recommendation.recommendationReason != null &&
        recommendation.recommendationReason!.isNotEmpty) {
      return recommendation.recommendationReason!;
    }
    final matches = recommendation.matchedCategories
        .map((category) => category.label)
        .join(' + ');
    return 'Matches $matches';
  }

  String? _placeSummary(Recommendation recommendation) {
    final description = recommendation.placeDetails?.description
        ?.replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    String normalize(String value) => value
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim()
        .toLowerCase()
        .replaceFirst(RegExp(r'[.!?]+$'), '');
    if (description == null ||
        description.isEmpty ||
        normalize(description) ==
            normalize(_matchDescription(recommendation))) {
      return null;
    }
    final words = description.split(' ');
    if (words.length <= 70) return description;

    // Use source text only, preferring a complete sentence between 40 and 70 words.
    final excerpt = words.take(70).join(' ');
    for (final ending in RegExp(
      r'[.!?](?=\s|$)',
    ).allMatches(excerpt).toList().reversed) {
      final sentence = excerpt.substring(0, ending.end);
      if (sentence.split(' ').length >= 40) return sentence;
    }
    return '$excerpt…';
  }

  String _recommendationMeta(Recommendation recommendation) {
    final details = <String>[widget.city.name];
    if (recommendation.rating != null) {
      details.add('${recommendation.rating!.toStringAsFixed(1)} / 5');
    }
    if (recommendation.reviewCount > 0) {
      details.add('${recommendation.reviewCount} reviews');
    }
    return details.join(' · ');
  }

  String _categoryLabel(String category) {
    try {
      return PlaceCategory.values.byName(category).label;
    } on ArgumentError {
      return category;
    }
  }
}

class _RefinementPanel extends StatelessWidget {
  const _RefinementPanel({
    required this.categories,
    required this.selectedCategories,
    required this.enabled,
    required this.onToggle,
    required this.onApply,
    required this.applyLabel,
  });

  final List<PlaceCategory> categories;
  final Set<PlaceCategory> selectedCategories;
  final bool enabled;
  final ValueChanged<PlaceCategory> onToggle;
  final VoidCallback? onApply;
  final String applyLabel;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceSoft,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Optional extras', style: AppTextStyles.label),
          const SizedBox(height: 4),
          Text(
            'Add interests beyond the reasons from your trip setup.',
            style: AppTextStyles.caption,
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 9,
            runSpacing: 10,
            children: [
              for (final category in categories)
                SelectionChip(
                  label: category.label,
                  icon: _categoryIcon(category),
                  selected: selectedCategories.contains(category),
                  enabled: enabled,
                  onSelected: (_) => onToggle(category),
                ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onApply,
              icon: const Icon(Icons.auto_awesome_rounded),
              label: Text(applyLabel),
            ),
          ),
        ],
      ),
    );
  }
}

class _TripPreferenceContext extends StatelessWidget {
  const _TripPreferenceContext({required this.purposes});

  final Set<String> purposes;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.tealLight,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.teal.withValues(alpha: .22)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppColors.teal,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.auto_awesome_rounded,
              color: Colors.white,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'From your trip setup',
                  style: AppTextStyles.label.copyWith(
                    color: AppColors.tealDark,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  purposes.join(' • '),
                  style: AppTextStyles.bodyMuted.copyWith(
                    color: AppColors.tealDark,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CityContext extends StatelessWidget {
  const _CityContext({required this.city});

  final City city;

  @override
  Widget build(BuildContext context) {
    const bundledCities = <String>{
      'Jaipur',
      'Varanasi',
      'Ujjain',
      'Udaipur',
      'Manali',
      'Goa',
      'Rishikesh',
    };
    final hasImage = bundledCities.contains(city.name);
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 210),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.tealDark,
        borderRadius: BorderRadius.circular(28),
        image: hasImage
            ? DecorationImage(
                image: AssetImage(
                  'lib/assets/home/${city.name.toLowerCase()}.png',
                ),
                fit: BoxFit.cover,
              )
            : null,
      ),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x10000000), Color(0xD9141B34)],
            stops: [.3, 1],
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .9),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  'DISCOVER PLACES',
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.tealDark,
                    letterSpacing: .8,
                  ),
                ),
              ),
              const SizedBox(height: 32),
              Text(
                'Find your ${city.name}.',
                style: AppTextStyles.display.copyWith(
                  color: Colors.white,
                  fontSize: 36,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                city.locationLabel,
                style: AppTextStyles.body.copyWith(color: Colors.white70),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SavedPlaceTile extends StatelessWidget {
  const _SavedPlaceTile({
    required this.savedPlace,
    required this.index,
    required this.busy,
    required this.dragEnabled,
    this.tripDays = const [],
    this.onSchedule,
    required this.onNotes,
    required this.onRemove,
  });

  final SavedPlace savedPlace;
  final int index;
  final bool busy;
  final bool dragEnabled;
  final List<TripDay> tripDays;
  final VoidCallback? onSchedule;
  final VoidCallback onNotes;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final String scheduleText;
    final bool isLockedDay;
    if (savedPlace.assignmentMode == AssignmentMode.locked &&
        savedPlace.assignedDayId != null) {
      final assignedDay = tripDays
          .where((d) => d.id == savedPlace.assignedDayId)
          .firstOrNull;
      if (assignedDay != null) {
        scheduleText = 'Day ${assignedDay.dayNumber}';
      } else {
        scheduleText = 'Locked';
      }
      isLockedDay = true;
    } else {
      scheduleText = 'Auto schedule';
      isLockedDay = false;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Color(0x08142033),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  gradient: AppColors.tealGradient,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  '${index + 1}',
                  style: AppTextStyles.caption.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      savedPlace.place.name,
                      style: AppTextStyles.bodyLarge.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (savedPlace.notes case final notes?) ...[
                      const SizedBox(height: 2),
                      Text(
                        notes,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.caption,
                      ),
                    ],
                    const SizedBox(height: 3),
                    InkWell(
                      key: ValueKey('schedule-badge-${savedPlace.placeId}'),
                      onTap: busy ? null : onSchedule,
                      borderRadius: BorderRadius.circular(6),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 12,
                          horizontal: 2,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isLockedDay
                                  ? Icons.lock_clock_rounded
                                  : Icons.auto_awesome_rounded,
                              size: 13,
                              color: isLockedDay
                                  ? AppColors.terracotta
                                  : AppColors.teal,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                scheduleText,
                                style: AppTextStyles.caption.copyWith(
                                  color: isLockedDay
                                      ? AppColors.terracotta
                                      : AppColors.teal,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(width: 2),
                            Icon(
                              Icons.arrow_drop_down_rounded,
                              size: 16,
                              color: isLockedDay
                                  ? AppColors.terracotta
                                  : AppColors.teal,
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (savedPlace.priority > 0 ||
                        savedPlace.isLocked ||
                        savedPlace.mustVisit) ...[
                      const SizedBox(height: 5),
                      Wrap(
                        spacing: 5,
                        runSpacing: 4,
                        children: [
                          if (savedPlace.priority > 0)
                            _PreferenceBadge(
                              label: 'Priority ${savedPlace.priority}',
                            ),
                          if (savedPlace.mustVisit)
                            const _PreferenceBadge(label: 'Must visit'),
                          if (savedPlace.isLocked)
                            const _PreferenceBadge(label: 'Locked'),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              IconButton(
                tooltip: savedPlace.notes == null
                    ? 'Add notes'
                    : 'Edit notes and preferences',
                onPressed: busy ? null : onNotes,
                icon: const Icon(Icons.tune_rounded, size: 20),
              ),
              if (busy)
                const Padding(
                  padding: EdgeInsets.all(12),
                  child: SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              else
                IconButton(
                  tooltip: 'Remove place',
                  onPressed: onRemove,
                  icon: const Icon(Icons.close_rounded, size: 20),
                ),
              ReorderableDragStartListener(
                index: index,
                enabled: dragEnabled && !busy,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Icon(
                    Icons.drag_handle_rounded,
                    color: dragEnabled
                        ? AppColors.textSecondary
                        : AppColors.textTertiary,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PreferenceBadge extends StatelessWidget {
  const _PreferenceBadge({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.tealLight,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: AppTextStyles.caption.copyWith(
          color: AppColors.tealDark,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _OptimizedRouteCard extends StatelessWidget {
  const _OptimizedRouteCard({
    required this.route,
    required this.cityName,
    this.tripDays = const [],
    this.onUpdateStopStatus,
    this.onMovePlace,
    this.updatingStopIds = const {},
  });

  final OptimizedRoute route;
  final String cityName;
  final List<TripDay> tripDays;
  final void Function(OptimizedRoutePlace place, ItineraryStopStatus status)?
  onUpdateStopStatus;
  final void Function(OptimizedRoutePlace place)? onMovePlace;
  final Set<String> updatingStopIds;

  @override
  Widget build(BuildContext context) {
    final displayDays = tripDays.isNotEmpty
        ? (tripDays.map((d) => d.dayNumber).toSet().toList()..sort())
        : route.logicalDays;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: AppColors.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x12142C53),
            blurRadius: 28,
            offset: Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'YOUR ITINERARY',
            style: AppTextStyles.caption.copyWith(
              color: AppColors.teal,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'A few good days, thoughtfully ordered.',
            style: AppTextStyles.sectionTitle,
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.tealLight,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  'Optimized route',
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.tealDark,
                  ),
                ),
              ),
              Text(
                '${_formatDistance(route.totalDistance)} · ${route.totalTravelTimeMinutes} min',
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.tealDark,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          if (route.unscheduledPlaces.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.amber.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.amber.shade300),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        color: Colors.amber.shade800,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Could not fit into your itinerary',
                          style: AppTextStyles.caption.copyWith(
                            color: Colors.amber.shade900,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  for (final unscheduled in route.unscheduledPlaces) ...[
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '• ',
                            style: TextStyle(
                              color: Colors.amber.shade900,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  unscheduled.name,
                                  style: AppTextStyles.caption.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.charcoal,
                                  ),
                                ),
                                Text(
                                  unscheduled.reason,
                                  style: AppTextStyles.caption.copyWith(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
          if (route.conflicts.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.amber.shade50,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.amber.shade300),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        color: Colors.amber.shade800,
                        size: 16,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Planning Advisory',
                        style: AppTextStyles.caption.copyWith(
                          color: Colors.amber.shade900,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  for (final conflict in route.conflicts)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        '• $conflict',
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.charcoal,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 20),
          _ItineraryDaySwitcher(
            displayDays: displayDays,
            route: route,
            tripDays: tripDays,
            dayBuilder: (day, places, tripDay) =>
                _buildDaySchedule(day, places, tripDay: tripDay),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              const Icon(
                Icons.access_time_rounded,
                size: 13,
                color: AppColors.textTertiary,
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  'Visit times and travel durations are estimates. Leave a little room in your day.',
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.textTertiary,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDaySchedule(
    int day,
    List<OptimizedRoutePlace> dayPlaces, {
    TripDay? tripDay,
  }) {
    final isRest = tripDay?.dayType == DayType.rest;
    final dayTypeLabel = tripDay?.dayType.label;
    final timeWindow =
        (tripDay?.startTime != null && tripDay?.endTime != null && !isRest)
        ? '${PlanDaysScreen.formatTimeDisplay(tripDay!.startTime)} – ${PlanDaysScreen.formatTimeDisplay(tripDay.endTime)}'
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Icon(
              isRest ? Icons.wb_sunny_outlined : Icons.wb_sunny_rounded,
              color: isRest ? AppColors.terracotta : AppColors.teal,
              size: 16,
            ),
            Text(
              isRest
                  ? 'Rest day'
                  : dayPlaces.isEmpty
                  ? 'Light day · flexible time'
                  : '${dayPlaces.length} planned ${dayPlaces.length == 1 ? 'stop' : 'stops'}',
              style: AppTextStyles.label.copyWith(
                color: isRest ? AppColors.terracotta : AppColors.tealDark,
                fontWeight: FontWeight.w800,
              ),
            ),
            if (dayTypeLabel != null) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: isRest
                      ? AppColors.terracotta.withValues(alpha: 0.12)
                      : AppColors.surface,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: isRest
                        ? AppColors.terracotta.withValues(alpha: 0.3)
                        : AppColors.border,
                  ),
                ),
                child: Text(
                  dayTypeLabel,
                  style: AppTextStyles.caption.copyWith(
                    color: isRest ? AppColors.terracotta : AppColors.charcoal,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
            if (timeWindow != null) ...[
              Text(
                timeWindow,
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 10),
        if (isRest)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.surfaceSoft,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.hotel_rounded,
                  size: 18,
                  color: AppColors.terracotta,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Rest Day · Take it slow today. Your time is intentionally unplanned.',
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.charcoal,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          )
        else if (dayPlaces.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.surfaceSoft,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.info_outline_rounded,
                  size: 16,
                  color: AppColors.textTertiary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Flexible time · No feasible saved place is scheduled here. This is not a rest day.',
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          for (var placeIdx = 0; placeIdx < dayPlaces.length; placeIdx++) ...[
            _RouteConnector(
              place: dayPlaces[placeIdx],
              fromArrival: placeIdx == 0,
            ),
            const SizedBox(height: 7),
            _RouteStop(
              place: dayPlaces[placeIdx],
              cityName: cityName,
              isBusy: updatingStopIds.contains(
                dayPlaces[placeIdx].id ?? dayPlaces[placeIdx].placeId,
              ),
              onUpdateStatus: onUpdateStopStatus,
              onMove: onMovePlace != null
                  ? () => onMovePlace!(dayPlaces[placeIdx])
                  : null,
            ),
            for (final b in route.breaks.where(
              (brk) =>
                  brk.dayNumber == day &&
                  (placeIdx < dayPlaces.length - 1 &&
                      dayPlaces[placeIdx].plannedDepartureTime != null &&
                      dayPlaces[placeIdx + 1].plannedArrivalTime != null &&
                      brk.startTime.compareTo(
                            dayPlaces[placeIdx].plannedDepartureTime!,
                          ) >=
                          0 &&
                      brk.endTime.compareTo(
                            dayPlaces[placeIdx + 1].plannedArrivalTime!,
                          ) <=
                          0),
            ))
              _MiddayBreakCard(breakItem: b),
          ],
      ],
    );
  }
}

class _ItineraryDaySwitcher extends StatefulWidget {
  const _ItineraryDaySwitcher({
    required this.displayDays,
    required this.route,
    required this.tripDays,
    required this.dayBuilder,
  });

  final List<int> displayDays;
  final OptimizedRoute route;
  final List<TripDay> tripDays;
  final Widget Function(int, List<OptimizedRoutePlace>, TripDay?) dayBuilder;

  @override
  State<_ItineraryDaySwitcher> createState() => _ItineraryDaySwitcherState();
}

class _ItineraryDaySwitcherState extends State<_ItineraryDaySwitcher> {
  late int _selectedDay;

  @override
  void initState() {
    super.initState();
    _selectedDay = widget.displayDays.first;
  }

  @override
  void didUpdateWidget(covariant _ItineraryDaySwitcher oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.displayDays.contains(_selectedDay)) {
      _selectedDay = widget.displayDays.first;
    }
  }

  TripDay? _tripDay(int day) =>
      widget.tripDays.where((item) => item.dayNumber == day).firstOrNull;

  String _summary(int day) {
    if (_tripDay(day)?.dayType == DayType.rest) {
      return 'Rest day · Take it slow';
    }
    final count = widget.route.placesByDay[day]?.length ?? 0;
    if (count == 0) return 'Light day · Flexible time';
    return '$count ${count == 1 ? 'place' : 'places'}';
  }

  Key _summaryKey(int day) {
    if (_tripDay(day)?.dayType == DayType.rest) {
      return ValueKey('itinerary-rest-day-$day');
    }
    if ((widget.route.placesByDay[day]?.isEmpty ?? true)) {
      return ValueKey('itinerary-flexible-day-$day');
    }
    return ValueKey('itinerary-active-day-$day');
  }

  @override
  Widget build(BuildContext context) {
    final places =
        widget.route.placesByDay[_selectedDay] ?? const <OptimizedRoutePlace>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final day in widget.displayDays) ...[
                Semantics(
                  selected: day == _selectedDay,
                  button: true,
                  child: InkWell(
                    onTap: () => setState(() => _selectedDay = day),
                    borderRadius: BorderRadius.circular(18),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      width: 138,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: day == _selectedDay
                            ? AppColors.tealDark
                            : AppColors.surfaceSoft,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: day == _selectedDay
                              ? AppColors.tealDark
                              : AppColors.border,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Day $day',
                            style: AppTextStyles.cardTitle.copyWith(
                              color: day == _selectedDay
                                  ? Colors.white
                                  : AppColors.charcoal,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            _summary(day),
                            key: _summaryKey(day),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.caption.copyWith(
                              color: day == _selectedDay
                                  ? Colors.white70
                                  : AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (day != widget.displayDays.last) const SizedBox(width: 10),
              ],
            ],
          ),
        ),
        const SizedBox(height: 22),
        YCContentEntrance(
          key: ValueKey(_selectedDay),
          child: widget.dayBuilder(
            _selectedDay,
            places,
            _tripDay(_selectedDay),
          ),
        ),
      ],
    );
  }
}

class _MiddayBreakCard extends StatelessWidget {
  const _MiddayBreakCard({required this.breakItem});

  final ItineraryBreak breakItem;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surfaceSoft,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppColors.textTertiary.withValues(alpha: 0.2),
        ),
      ),
      child: Row(
        children: [
          const SizedBox(
            width: 34,
            child: Icon(
              Icons.coffee_rounded,
              color: AppColors.textSecondary,
              size: 18,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  breakItem.label,
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.charcoal,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '${breakItem.formattedTimeWindow} · ${breakItem.durationMinutes} min rest & meals',
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RouteConnector extends StatelessWidget {
  const _RouteConnector({required this.place, required this.fromArrival});

  final OptimizedRoutePlace place;
  final bool fromArrival;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 34,
          child: Icon(
            fromArrival ? Icons.trip_origin_rounded : Icons.south_rounded,
            size: fromArrival ? 16 : 18,
            color: AppColors.teal,
          ),
        ),
        Expanded(
          child: Text(
            '${fromArrival ? 'From arrival · ' : ''}${_formatDistance(place.distanceFromPrevious)} · ${place.travelTimeMinutes} min',
            style: AppTextStyles.caption.copyWith(
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class _RouteStop extends StatelessWidget {
  const _RouteStop({
    required this.place,
    required this.cityName,
    this.isBusy = false,
    this.onUpdateStatus,
    this.onMove,
  });

  final OptimizedRoutePlace place;
  final String cityName;
  final bool isBusy;
  final void Function(OptimizedRoutePlace place, ItineraryStopStatus status)?
  onUpdateStatus;
  final VoidCallback? onMove;

  @override
  Widget build(BuildContext context) {
    final isCompleted = place.isCompleted;
    final isMissed = place.isMissed;
    final isSkipped = place.isSkipped;

    final Color statusColor;
    final Widget statusBadge;
    if (isCompleted) {
      statusColor = AppColors.success;
      statusBadge = Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: AppColors.success.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          'Visited',
          style: AppTextStyles.caption.copyWith(
            color: AppColors.success,
            fontWeight: FontWeight.w700,
            fontSize: 12,
          ),
        ),
      );
    } else if (isMissed) {
      statusColor = Colors.amber.shade800;
      statusBadge = Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: Colors.amber.shade100,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          'Missed',
          style: AppTextStyles.caption.copyWith(
            color: Colors.amber.shade900,
            fontWeight: FontWeight.w700,
            fontSize: 12,
          ),
        ),
      );
    } else if (isSkipped) {
      statusColor = AppColors.textTertiary;
      statusBadge = Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: AppColors.surfaceSoft,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: AppColors.border),
        ),
        child: Text(
          'Skipped',
          style: AppTextStyles.caption.copyWith(
            color: AppColors.textSecondary,
            fontWeight: FontWeight.w600,
            fontSize: 12,
          ),
        ),
      );
    } else {
      statusColor = AppColors.teal;
      statusBadge = const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: statusColor,
                  shape: BoxShape.circle,
                ),
                child: isCompleted
                    ? const Icon(
                        Icons.check_rounded,
                        color: Colors.white,
                        size: 18,
                      )
                    : isMissed
                    ? const Icon(
                        Icons.close_rounded,
                        color: Colors.white,
                        size: 18,
                      )
                    : isSkipped
                    ? const Icon(
                        Icons.skip_next_rounded,
                        color: Colors.white,
                        size: 18,
                      )
                    : Text(
                        '${place.visitOrder}',
                        style: AppTextStyles.caption.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
              ),
              const SizedBox(width: 11),
              SizedBox.square(
                dimension: 52,
                child: PlaceImage(
                  placeId: place.id,
                  name: place.name,
                  image: place.image,
                  cityName: cityName,
                  normalizedCategory: place.normalizedCategory,
                  rawCategory: place.category,
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            place.name,
                            style: AppTextStyles.label.copyWith(
                              color: isCompleted
                                  ? AppColors.textSecondary
                                  : AppColors.charcoal,
                              fontWeight: FontWeight.w700,
                              decoration: isCompleted
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                        ),
                        if (isCompleted || isMissed || isSkipped) ...[
                          const SizedBox(width: 6),
                          statusBadge,
                        ],
                      ],
                    ),
                    if (place.formattedTimeWindow != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        '${place.formattedTimeWindow} · ~${place.visitDurationMinutes} min visit',
                        style: AppTextStyles.caption.copyWith(
                          color: isCompleted
                              ? AppColors.success
                              : AppColors.tealDark,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    const SizedBox(height: 3),
                    _buildOpeningHoursTag(),
                  ],
                ),
              ),
              if (isBusy)
                const Padding(
                  padding: EdgeInsets.all(8),
                  child: SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              else if (!isCompleted && !isSkipped)
                PopupMenuButton<String>(
                  key: ValueKey('stop-actions-${place.placeId}'),
                  constraints: const BoxConstraints(
                    minWidth: 180,
                    maxWidth: 340,
                  ),
                  icon: const Icon(
                    Icons.more_vert_rounded,
                    size: 18,
                    color: AppColors.textSecondary,
                  ),
                  tooltip: 'Stop actions',
                  onSelected: (action) {
                    if (action == 'complete') {
                      onUpdateStatus?.call(
                        place,
                        ItineraryStopStatus.completed,
                      );
                    } else if (action == 'missed') {
                      onUpdateStatus?.call(place, ItineraryStopStatus.missed);
                    } else if (action == 'skip') {
                      onUpdateStatus?.call(place, ItineraryStopStatus.skipped);
                    } else if (action == 'move') {
                      onMove?.call();
                    }
                  },
                  itemBuilder: (context) => [
                    if (!isMissed) ...[
                      const PopupMenuItem(
                        value: 'complete',
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.check_circle_outline_rounded,
                              size: 18,
                              color: AppColors.success,
                            ),
                            SizedBox(width: 8),
                            Text('Mark completed'),
                          ],
                        ),
                      ),
                      PopupMenuItem(
                        value: 'missed',
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.cancel_outlined,
                              size: 18,
                              color: AppColors.terracotta,
                            ),
                            const SizedBox(width: 8),
                            const Text("Couldn't visit"),
                          ],
                        ),
                      ),
                    ],
                    const PopupMenuItem(
                      value: 'skip',
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.skip_next_rounded,
                            size: 18,
                            color: AppColors.textSecondary,
                          ),
                          SizedBox(width: 8),
                          Text('Skip this place'),
                        ],
                      ),
                    ),
                    if (!isMissed)
                      const PopupMenuItem(
                        value: 'move',
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.drive_file_move_outlined,
                              size: 18,
                              color: AppColors.teal,
                            ),
                            SizedBox(width: 8),
                            Text('Move to another day'),
                          ],
                        ),
                      ),
                  ],
                ),
            ],
          ),
          if (isMissed) ...[
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.only(left: 45),
              child: OutlinedButton.icon(
                key: ValueKey('move-missed-${place.placeId}'),
                onPressed: isBusy ? null : onMove,
                icon: const Icon(Icons.drive_file_move_outlined, size: 14),
                label: const Text('Move to another day'),
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildOpeningHoursTag() {
    if (!place.isOpeningHoursKnown) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.help_outline_rounded,
            size: 11,
            color: AppColors.textTertiary,
          ),
          const SizedBox(width: 3),
          Flexible(
            child: Text(
              'Opening hours unavailable',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.caption.copyWith(
                color: AppColors.textTertiary,
                fontSize: 12,
              ),
            ),
          ),
        ],
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(
          Icons.check_circle_outline_rounded,
          size: 11,
          color: AppColors.success,
        ),
        const SizedBox(width: 3),
        Flexible(
          child: Text(
            'Open during visit',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.caption.copyWith(
              color: AppColors.success,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class _RouteError extends StatelessWidget {
  const _RouteError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surfaceSoft,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.error.withValues(alpha: .3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.route_outlined, color: AppColors.error, size: 20),
          const SizedBox(width: 9),
          Expanded(child: Text(message, style: AppTextStyles.caption)),
          TextButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }
}

String _formatDistance(double distanceKm) {
  if (distanceKm < 10) return '${distanceKm.toStringAsFixed(1)} km';
  return '${distanceKm.toStringAsFixed(0)} km';
}

class _PersistenceNotice extends StatelessWidget {
  const _PersistenceNotice();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: AppColors.canvasPeach,
        borderRadius: BorderRadius.circular(14),
      ),
      child: const Row(
        children: [
          Icon(Icons.info_outline_rounded, color: AppColors.teal, size: 20),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Create or load the trip first to add and reorder places.',
              style: AppTextStyles.caption,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptySavedPlaces extends StatelessWidget {
  const _EmptySavedPlaces();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surfaceSoft,
        borderRadius: BorderRadius.circular(14),
      ),
      child: const Row(
        children: [
          Icon(Icons.playlist_add_rounded, color: AppColors.teal),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Add recommendations below to build your custom place list.',
              style: AppTextStyles.caption,
            ),
          ),
        ],
      ),
    );
  }
}

class _InlineSavedError extends StatelessWidget {
  const _InlineSavedError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(Icons.error_outline_rounded, color: AppColors.error),
        const SizedBox(width: 9),
        Expanded(child: Text(message, style: AppTextStyles.caption)),
        TextButton(onPressed: onRetry, child: const Text('Retry')),
      ],
    );
  }
}

class _PlaceResultsSkeleton extends StatelessWidget {
  const _PlaceResultsSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height;
    final count = height < 700
        ? 4
        : height < 900
        ? 5
        : 6;
    return YCSkeletonPulse(
      label: 'Loading place recommendations',
      child: Column(
        key: const ValueKey('place-results-skeleton'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const YCSkeletonBlock(width: 190, height: 24),
          const SizedBox(height: 14),
          for (var index = 0; index < count; index++) ...[
            const _PlaceCardSkeleton(),
            if (index != count - 1) const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}

class _PlaceCardSkeleton extends StatelessWidget {
  const _PlaceCardSkeleton();

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: AppColors.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AspectRatio(
          aspectRatio: 4 / 3,
          child: YCSkeletonBlock(
            borderRadius: BorderRadius.all(Radius.circular(12)),
          ),
        ),
        const SizedBox(height: 14),
        const YCSkeletonBlock(width: 92, height: 12),
        const SizedBox(height: 8),
        const FractionallySizedBox(
          widthFactor: .68,
          child: YCSkeletonBlock(height: 22),
        ),
        const SizedBox(height: 10),
        const FractionallySizedBox(
          widthFactor: .9,
          child: YCSkeletonBlock(height: 14),
        ),
        const SizedBox(height: 7),
        const FractionallySizedBox(
          widthFactor: .58,
          child: YCSkeletonBlock(height: 14),
        ),
        const SizedBox(height: 14),
        const Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            YCSkeletonBlock(width: 84, height: 18),
            YCSkeletonBlock(width: 72, height: 18),
          ],
        ),
      ],
    ),
  );
}

class _AdditionalPlaceSkeletons extends StatelessWidget {
  const _AdditionalPlaceSkeletons();

  @override
  Widget build(BuildContext context) => const YCSkeletonPulse(
    label: 'Finding more places',
    child: Column(
      key: ValueKey('additional-place-skeletons'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Finding a few more places for your trip…',
          style: AppTextStyles.caption,
        ),
        SizedBox(height: 12),
        _PlaceCardSkeleton(),
        SizedBox(height: 12),
        _PlaceCardSkeleton(),
      ],
    ),
  );
}

class _ItinerarySkeleton extends StatelessWidget {
  const _ItinerarySkeleton({required this.dayCount});

  final int dayCount;

  @override
  Widget build(BuildContext context) => YCSkeletonPulse(
    label: 'Building itinerary',
    child: Container(
      key: const ValueKey('itinerary-skeleton'),
      width: double.infinity,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: AppColors.tealLight,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.teal.withValues(alpha: .2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              YCSkeletonBlock(width: 22, height: 22),
              SizedBox(width: 9),
              YCSkeletonBlock(width: 138, height: 18),
            ],
          ),
          const SizedBox(height: 18),
          for (var day = 0; day < dayCount; day++) ...[
            const _ItineraryDaySkeleton(),
            if (day != dayCount - 1) const SizedBox(height: 18),
          ],
        ],
      ),
    ),
  );
}

class _ItineraryDaySkeleton extends StatelessWidget {
  const _ItineraryDaySkeleton();

  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      YCSkeletonBlock(width: 76, height: 20),
      SizedBox(height: 6),
      YCSkeletonBlock(width: 118, height: 12),
      SizedBox(height: 14),
      _ItineraryStopSkeleton(),
      SizedBox(height: 10),
      Padding(
        padding: EdgeInsets.only(left: 16),
        child: YCSkeletonBlock(width: 2, height: 22),
      ),
      SizedBox(height: 10),
      _ItineraryStopSkeleton(),
    ],
  );
}

class _ItineraryStopSkeleton extends StatelessWidget {
  const _ItineraryStopSkeleton();

  @override
  Widget build(BuildContext context) => const Row(
    children: [
      YCSkeletonBlock(
        width: 34,
        height: 34,
        borderRadius: BorderRadius.all(Radius.circular(17)),
      ),
      SizedBox(width: 11),
      YCSkeletonBlock(
        width: 52,
        height: 52,
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
      SizedBox(width: 11),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FractionallySizedBox(
              widthFactor: .78,
              child: YCSkeletonBlock(height: 15),
            ),
            SizedBox(height: 7),
            FractionallySizedBox(
              widthFactor: .55,
              child: YCSkeletonBlock(height: 12),
            ),
          ],
        ),
      ),
    ],
  );
}

class _PlacePreparationState extends StatelessWidget {
  const _PlacePreparationState({
    required this.cityName,
    required this.showRetry,
    required this.onRetry,
    super.key,
  });

  final String cityName;
  final bool showRetry;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: AppColors.border),
    ),
    child: Column(
      children: [
        const SizedBox(
          width: 26,
          height: 26,
          child: CircularProgressIndicator(
            strokeWidth: 2.5,
            color: AppColors.teal,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Preparing places for $cityName',
          textAlign: TextAlign.center,
          style: AppTextStyles.cardTitle,
        ),
        const SizedBox(height: 4),
        Text(
          showRetry
              ? 'A few sources are taking longer than usual.'
              : 'Available places will appear here as soon as they are ready.',
          textAlign: TextAlign.center,
          style: AppTextStyles.bodyMuted,
        ),
        if (showRetry) ...[
          const SizedBox(height: 10),
          TextButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Try again'),
          ),
        ],
      ],
    ),
  );
}

class _RecommendationRefreshNotice extends StatelessWidget {
  const _RecommendationRefreshNotice({required this.state});

  final RecommendationRefreshState state;

  @override
  Widget build(BuildContext context) {
    final failed = state == RecommendationRefreshState.refreshFailed;
    return Container(
      key: ValueKey('recommendation-refresh-${state.name}'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surfaceSoft,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: failed
              ? AppColors.error.withValues(alpha: .24)
              : AppColors.border,
        ),
      ),
      child: Row(
        children: [
          if (failed)
            const Icon(
              Icons.info_outline_rounded,
              color: AppColors.error,
              size: 18,
            )
          else
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.teal,
              ),
            ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              failed
                  ? 'Some place updates could not finish. Showing available places.'
                  : 'Updating available places…',
              style: AppTextStyles.caption,
            ),
          ),
        ],
      ),
    );
  }
}

class _DiscoveryStatus extends StatelessWidget {
  const _DiscoveryStatus({
    required this.icon,
    required this.title,
    required this.message,
    super.key,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Icon(icon, color: AppColors.teal, size: 28),
          const SizedBox(height: 10),
          Text(
            title,
            textAlign: TextAlign.center,
            style: AppTextStyles.cardTitle,
          ),
          const SizedBox(height: 4),
          Text(
            message,
            textAlign: TextAlign.center,
            style: AppTextStyles.bodyMuted,
          ),
        ],
      ),
    );
  }
}

class _DiscoveryError extends StatelessWidget {
  const _DiscoveryError({
    required this.message,
    required this.onRetry,
    super.key,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.error.withValues(alpha: .35)),
      ),
      child: Column(
        children: [
          const Icon(Icons.cloud_off_rounded, color: AppColors.error, size: 28),
          const SizedBox(height: 10),
          Text(
            message,
            textAlign: TextAlign.center,
            style: AppTextStyles.bodyMuted,
          ),
          const SizedBox(height: 10),
          TextButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Try again'),
          ),
        ],
      ),
    );
  }
}

IconData _categoryIcon(PlaceCategory category) => switch (category) {
  PlaceCategory.religious => Icons.temple_hindu_rounded,
  PlaceCategory.food => Icons.restaurant_rounded,
  PlaceCategory.tourism => Icons.photo_camera_outlined,
  PlaceCategory.cafes => Icons.local_cafe_rounded,
  PlaceCategory.heritage => Icons.account_balance_rounded,
  PlaceCategory.markets => Icons.shopping_bag_outlined,
  PlaceCategory.nature => Icons.park_rounded,
};

class _ReplanAdvisoryCard extends StatelessWidget {
  const _ReplanAdvisoryCard({
    required this.impact,
    required this.onReview,
    required this.onDismiss,
    this.isLoading = false,
  });

  final TripReplanImpact impact;
  final VoidCallback onReview;
  final VoidCallback onDismiss;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.amber.shade50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.amber.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.auto_fix_high_rounded,
                color: Colors.amber.shade900,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Trip Changes Detected',
                  style: AppTextStyles.label.copyWith(
                    color: Colors.amber.shade900,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            impact.summary,
            style: AppTextStyles.caption.copyWith(color: AppColors.charcoal),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              FilledButton.tonal(
                onPressed: isLoading ? null : onReview,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.teal,
                  foregroundColor: Colors.white,
                  visualDensity: VisualDensity.compact,
                ),
                child: isLoading
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Review proposed plan'),
              ),
              const SizedBox(width: 8),
              TextButton(
                onPressed: onDismiss,
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
                child: const Text('Keep current plan'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CategoryFilterChip extends StatelessWidget {
  const _CategoryFilterChip({
    required this.label,
    required this.selected,
    required this.enabled,
    required this.onSelected,
    super.key,
  });

  final String label;
  final bool selected;
  final bool enabled;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: enabled ? onSelected : null,
        borderRadius: BorderRadius.circular(999),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? AppColors.tealLight : AppColors.surface,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected ? AppColors.teal : AppColors.border,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Text(
            label,
            style: AppTextStyles.caption.copyWith(
              color: enabled
                  ? (selected ? AppColors.tealDark : AppColors.charcoal)
                  : AppColors.textTertiary,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}
