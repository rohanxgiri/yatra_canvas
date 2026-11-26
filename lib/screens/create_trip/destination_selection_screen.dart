import '../../models/yatra_session.dart';

import 'dart:async';

import 'package:flutter/material.dart';

import '../../models/city.dart';
import '../../models/city_suggestion.dart';
import '../../models/trip_draft.dart';
import '../../models/trip_start_location.dart';
import '../../services/city_service.dart';
import '../../services/place_prefetch_service.dart';
import '../../services/trip_service.dart';
import '../../services/city_pack_repository.dart';
import 'city_preparation_screen.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../theme/yc_motion.dart';
import '../../widgets/create_trip_scaffold.dart';
import '../../widgets/search_field.dart';
import '../place_discovery/place_discovery_screen.dart';
import 'select_dates_screen.dart';

class DestinationSelectionScreen extends StatefulWidget {
  const DestinationSelectionScreen({
    this.draft,
    this.initialQuery,
    this.cityService,
    this.tripService,
    this.prefetchService,
    super.key,
  });

  final TripDraft? draft;
  final String? initialQuery;
  final CityService? cityService;
  final TripService? tripService;
  final PlacePrefetchService? prefetchService;

  @override
  State<DestinationSelectionScreen> createState() =>
      _DestinationSelectionScreenState();
}

class _DestinationSelectionScreenState
    extends State<DestinationSelectionScreen> {
  static const _debounceDuration = Duration(milliseconds: 400);

  late final TripDraft _draft;
  late final CityService _cityService;
  late final bool _ownsCityService;
  final _searchController = TextEditingController();
  final _searchFocusNode = FocusNode();

  Timer? _debounce;
  List<CitySuggestion> _suggestions = const [];
  CitySuggestion? _pendingSuggestion;
  String _query = '';
  String? _searchError;
  String? _resolveError;
  bool _isSearching = false;
  bool _isResolving = false;
  int _searchGeneration = 0;
  int _resolveGeneration = 0;

  @override
  void initState() {
    super.initState();
    _draft =
        widget.draft ??
        TripDraft(
          travelPace: YatraSession.instance.pace,
          purposes: YatraSession.instance.interests.isEmpty
              ? null
              : {...YatraSession.instance.interests},
        );
    _ownsCityService = widget.cityService == null;
    _cityService = widget.cityService ?? CityService();

    final selectedCity = _draft.destination;
    if (selectedCity != null) {
      _query = selectedCity.displayName;
      _searchController.text = selectedCity.displayName;
    }
    if (selectedCity == null && widget.initialQuery != null) {
      _searchController.text = widget.initialQuery!;
      _onSearchChanged(widget.initialQuery!);
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _searchFocusNode.dispose();
    if (_ownsCityService) _cityService.close();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _searchGeneration++;
    _resolveGeneration++;

    final normalizedQuery = value.trim();
    setState(() {
      _query = value;
      _suggestions = const [];
      _searchError = null;
      _resolveError = null;
      _pendingSuggestion = null;
      _isResolving = false;
      _isSearching = normalizedQuery.length >= 2;

      final selectedCity = _draft.destination;
      if (selectedCity != null && value != selectedCity.displayName) {
        _draft.destination = null;
      }
    });

    if (normalizedQuery.length < 2) return;

    final requestGeneration = _searchGeneration;
    _debounce = Timer(
      _debounceDuration,
      () => _search(normalizedQuery, requestGeneration),
    );
  }

  Future<void> _search(String query, int requestGeneration) async {
    final localSuggestions = <CitySuggestion>[];
    Object? localError;

    try {
      final cities = await _cityService.searchCities(query);
      if (!mounted || requestGeneration != _searchGeneration) return;
      localSuggestions.addAll(cities.map(CitySuggestion.local));
      setState(() {
        _suggestions = localSuggestions;
        _isSearching = localSuggestions.length < 5;
      });
    } on Object catch (error) {
      if (!mounted || requestGeneration != _searchGeneration) return;
      localError = error;
    }

    if (localSuggestions.length >= 5) return;

    Object? externalError;
    List<CitySuggestion> externalSuggestions = const [];
    try {
      externalSuggestions = await _cityService.autocompleteCities(query);
    } on Object catch (error) {
      externalError = error;
    }

    if (!mounted || requestGeneration != _searchGeneration) return;
    final mergedSuggestions = _mergeSuggestions(
      localSuggestions,
      externalSuggestions,
    );
    final searchFailure = mergedSuggestions.isEmpty
        ? externalError ?? localError
        : null;
    setState(() {
      _suggestions = mergedSuggestions;
      _isSearching = false;
      _searchError = searchFailure == null
          ? null
          : _friendlyError(searchFailure);
    });
  }

  List<CitySuggestion> _mergeSuggestions(
    List<CitySuggestion> localSuggestions,
    List<CitySuggestion> externalSuggestions,
  ) {
    final merged = <CitySuggestion>[];
    final providerPlaceIds = <String>{};
    final locations = <String>{};

    for (final suggestion in [...localSuggestions, ...externalSuggestions]) {
      final placeId = suggestion.providerPlaceId?.trim();
      final duplicatePlace =
          placeId != null &&
          placeId.isNotEmpty &&
          providerPlaceIds.contains(placeId);
      final duplicateLocation = locations.contains(
        suggestion.normalizedLocation,
      );
      if (duplicatePlace || duplicateLocation) continue;

      merged.add(suggestion);
      if (placeId != null && placeId.isNotEmpty) {
        providerPlaceIds.add(placeId);
      }
      locations.add(suggestion.normalizedLocation);
    }
    return merged;
  }

  Future<void> _selectSuggestion(CitySuggestion suggestion) async {
    final previousCityId = _draft.destination?.id;
    _debounce?.cancel();
    _searchGeneration++;
    _searchFocusNode.unfocus();
    _searchController.text = suggestion.description;
    _searchController.selection = TextSelection.collapsed(
      offset: _searchController.text.length,
    );

    final requestGeneration = ++_resolveGeneration;
    setState(() {
      _query = suggestion.description;
      _suggestions = const [];
      _searchError = null;
      _resolveError = null;
      _pendingSuggestion = suggestion;
      _draft.destination = null;
      _isSearching = false;
      _isResolving = true;
    });

    try {
      final city =
          suggestion.city ??
          await _cityService.getPlaceDetails(suggestion.providerPlaceId!);
      final resolvedCity = city.id == null
          ? await _cityService.resolveCity(city)
          : city;
      if (!mounted || requestGeneration != _resolveGeneration) return;
      setState(() {
        if (previousCityId != resolvedCity.id) {
          _draft
            ..arrivalPoint = ''
            ..arrivalLatitude = null
            ..arrivalLongitude = null
            ..startLocationType = TripStartLocationType.arrival
            ..startLocationName = null
            ..startLatitude = null
            ..startLongitude = null
            ..startLocationProvider = null
            ..startLocationProviderPlaceId = null;
        }
        _draft.destination = resolvedCity;
        _pendingSuggestion = null;
        _isSearching = false;
        _isResolving = false;
        _query = resolvedCity.displayName;
        _searchController.text = resolvedCity.displayName;
      });
    } on Object catch (error) {
      if (!mounted || requestGeneration != _resolveGeneration) return;
      setState(() {
        _isResolving = false;
        _resolveError = _friendlyError(error);
      });
    }
  }

  void _retrySearch() {
    final normalizedQuery = _query.trim();
    if (normalizedQuery.length < 2) return;

    final requestGeneration = ++_searchGeneration;
    setState(() {
      _searchError = null;
      _isSearching = true;
    });
    _search(normalizedQuery, requestGeneration);
  }

  void _retryResolve() {
    final suggestion = _pendingSuggestion;
    if (suggestion != null) _selectSuggestion(suggestion);
  }

  String _friendlyError(Object error) {
    if (error is TimeoutException) {
      return 'This is taking longer than usual. Please try again.';
    }
    if (error is CityServiceException) return error.message;
    return 'Could not reach the city service. Check your connection and try again.';
  }

  Future<void> _continue() async {
    final cityId = _draft.destination?.id;
    if (cityId != null && cityId.isNotEmpty) {
      unawaited(
        (widget.prefetchService ?? PlacePrefetchService.shared).prefetchCity(
          cityId,
          stage: PrefetchStage.destinationConfirmed,
          requestId: _draft.creationRequestId,
        ),
      );
    }
    final prepared =
        cityId != null && await CityPackRepository.shared.hasCityPack(cityId);
    if (!mounted) return;
    final next = SelectDatesScreen(
      draft: _draft,
      tripService: widget.tripService,
      prefetchService: widget.prefetchService,
    );
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => prepared
            ? CityPreparationScreen(city: _draft.destination!, next: next)
            : next,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final selectedCity = _draft.destination;
    return CreateTripScaffold(
      step: 1,
      title: 'Where are you going?',
      subtitle: 'Choose a city. Your journey starts here.',
      continueEnabled: _draft.destination != null && !_isResolving,
      onContinue: _continue,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SearchField(
            controller: _searchController,
            focusNode: _searchFocusNode,
            hintText: 'Search by city or state',
            onChanged: _onSearchChanged,
          ),
          const SizedBox(height: 10),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            child: _buildSearchState(),
          ),
          AnimatedSwitcher(
            duration: YCMotion.duration(context, YCMotion.navigation),
            switchInCurve: YCMotion.emphasized,
            switchOutCurve: YCMotion.exit,
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: SizeTransition(sizeFactor: animation, child: child),
            ),
            child: selectedCity != null
                ? Column(
                    key: ValueKey(
                      'selected-${selectedCity.id ?? selectedCity.name}',
                    ),
                    children: [
                      const SizedBox(height: 22),
                      _SelectedCityCard(city: selectedCity),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: selectedCity.id == null
                              ? null
                              : () => Navigator.of(context).push(
                                  YCRoutes.detail<void>(
                                    builder: (_) {
                                      final hasStart =
                                          _draft.startLatitude != null &&
                                          _draft.startLongitude != null;
                                      return PlaceDiscoveryScreen(
                                        city: selectedCity,
                                        requestId: _draft.creationRequestId,
                                        tripId: _draft.tripId,
                                        tripPurposes: {..._draft.purposes},
                                        routeStartReady: hasStart,
                                        durationDays: _draft.durationDays,
                                        budget: _draft.budget,
                                        startLocation: hasStart
                                            ? TripStartLocation(
                                                tripId: _draft.tripId ?? '',
                                                type: _draft.startLocationType,
                                                name:
                                                    _draft.startLocationName ??
                                                    'Trip Start',
                                                latitude: _draft.startLatitude!,
                                                longitude:
                                                    _draft.startLongitude!,
                                              )
                                            : null,
                                      );
                                    },
                                  ),
                                ),
                          icon: const Icon(Icons.explore_outlined),
                          label: const Text('Discover nearby places'),
                        ),
                      ),
                    ],
                  )
                : const SizedBox.shrink(key: ValueKey('no-selected-city')),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchState() {
    if (_isResolving) {
      return const _StatusCard(
        key: ValueKey('resolving'),
        icon: Icons.sync_rounded,
        title: 'Confirming your city',
        message: 'Saving the city to your trip…',
        showProgress: true,
      );
    }
    if (_resolveError != null) {
      return _ErrorCard(
        key: const ValueKey('resolve-error'),
        message: _resolveError!,
        onRetry: _retryResolve,
      );
    }
    if (_draft.destination != null) {
      return const SizedBox.shrink(key: ValueKey('selected'));
    }
    if (_query.trim().length < 2) {
      final recent = <String, String>{
        for (final trip in YatraSession.instance.trips)
          if (trip.destination != null)
            trip.destination!.name: trip.destination!.state ?? '',
      };
      final suggestions = recent.isNotEmpty
          ? recent
          : {
              'Jaipur': 'Rajasthan',
              'Varanasi': 'Uttar Pradesh',
              'Udaipur': 'Rajasthan',
            };
      return Column(
        key: ValueKey('hint'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 22),
          Text(
            recent.isNotEmpty ? 'Recent destinations' : 'A little inspiration',
            style: AppTextStyles.sectionTitle,
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 188,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              itemCount: suggestions.entries.take(4).length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, index) {
                final city = suggestions.entries.elementAt(index);
                return _InspirationDestination(
                  name: city.key,
                  state: city.value,
                  onTap: () {
                    _searchController.text = city.key;
                    _onSearchChanged(city.key);
                  },
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Search any Indian city to begin. You can choose your arrival point and pace next.',
            style: AppTextStyles.bodyMuted,
          ),
        ],
      );
    }
    if (_isSearching && _suggestions.isEmpty) {
      return const _StatusCard(
        key: ValueKey('searching'),
        icon: Icons.location_searching_rounded,
        title: 'Searching cities',
        message: 'Looking through destinations in YatraCanvas…',
        showProgress: true,
      );
    }
    if (_searchError != null) {
      return _ErrorCard(
        key: const ValueKey('search-error'),
        message: _searchError!,
        onRetry: _retrySearch,
      );
    }
    if (_suggestions.isEmpty) {
      return const _StatusCard(
        key: ValueKey('empty'),
        icon: Icons.location_off_outlined,
        title: 'No cities found',
        message: 'Try another city name or search by state.',
      );
    }
    return _SuggestionsPanel(
      key: const ValueKey('suggestions'),
      suggestions: _suggestions,
      isLoadingMore: _isSearching,
      onSelected: _selectSuggestion,
    );
  }
}

class _InspirationDestination extends StatelessWidget {
  const _InspirationDestination({
    required this.name,
    required this.state,
    required this.onTap,
  });

  final String name;
  final String state;
  final VoidCallback onTap;

  static const _bundled = <String>{
    'Jaipur',
    'Varanasi',
    'Ujjain',
    'Udaipur',
    'Manali',
    'Goa',
    'Rishikesh',
  };

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: '$name, $state',
    child: Material(
      color: AppColors.tealDark,
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: 164,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (_bundled.contains(name))
                Image.asset(
                  'lib/assets/home/${name.toLowerCase()}.png',
                  cacheWidth: 520,
                  fit: BoxFit.cover,
                  excludeFromSemantics: true,
                  errorBuilder: (_, _, _) =>
                      const ColoredBox(color: AppColors.tealDark),
                ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x08000000), Color(0xB8141B34)],
                    stops: [.35, 1],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Align(
                      alignment: Alignment.topRight,
                      child: Icon(
                        Icons.north_east_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      name,
                      style: AppTextStyles.cardTitle.copyWith(
                        color: Colors.white,
                        fontSize: 20,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      state,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.caption.copyWith(
                        color: Colors.white.withValues(alpha: .82),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _SuggestionsPanel extends StatelessWidget {
  const _SuggestionsPanel({
    required this.suggestions,
    required this.isLoadingMore,
    required this.onSelected,
    super.key,
  });

  final List<CitySuggestion> suggestions;
  final bool isLoadingMore;
  final ValueChanged<CitySuggestion> onSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.borderStrong),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1214294E),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 13, 16, 9),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${suggestions.length} ${suggestions.length == 1 ? 'city' : 'cities'} found',
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.tealDark,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (isLoadingMore) ...[
                  const SizedBox(
                    width: 13,
                    height: 13,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 7),
                  Text('Finding more', style: AppTextStyles.caption),
                ],
              ],
            ),
          ),
          const Divider(),
          for (var index = 0; index < suggestions.length; index++) ...[
            _CitySuggestion(
              suggestion: suggestions[index],
              onTap: () => onSelected(suggestions[index]),
            ),
            if (index != suggestions.length - 1)
              const Divider(indent: 64, endIndent: 16),
          ],
          if (suggestions.any((suggestion) => suggestion.isExternal)) ...[
            const Divider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 7, 16, 10),
              child: Align(
                alignment: Alignment.centerRight,
                child: Semantics(
                  label: suggestions
                      .firstWhere((suggestion) => suggestion.isExternal)
                      .attribution,
                  child: Text(
                    suggestions
                            .firstWhere((suggestion) => suggestion.isExternal)
                            .attribution ??
                        '',
                    maxLines: 1,
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CitySuggestion extends StatelessWidget {
  const _CitySuggestion({required this.suggestion, required this.onTap});

  final CitySuggestion suggestion;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: const BoxDecoration(
                  color: AppColors.tealLight,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.location_on_rounded,
                  color: AppColors.teal,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(suggestion.name, style: AppTextStyles.cardTitle),
                    const SizedBox(height: 2),
                    Text(suggestion.subtitle, style: AppTextStyles.bodyMuted),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({
    required this.icon,
    required this.title,
    required this.message,
    this.showProgress = false,
    super.key,
  });

  final IconData icon;
  final String title;
  final String message;
  final bool showProgress;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: const BoxDecoration(
              color: AppColors.surfaceSoft,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: AppColors.teal, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppTextStyles.label),
                const SizedBox(height: 2),
                Text(message, style: AppTextStyles.caption),
                if (showProgress) ...[
                  const SizedBox(height: 9),
                  const LinearProgressIndicator(minHeight: 2),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message, required this.onRetry, super.key});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.error.withValues(alpha: .35)),
      ),
      child: Row(
        children: [
          const Icon(Icons.cloud_off_rounded, color: AppColors.error),
          const SizedBox(width: 12),
          Expanded(child: Text(message, style: AppTextStyles.bodyMuted)),
          TextButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }
}

class _SelectedCityCard extends StatelessWidget {
  const _SelectedCityCard({required this.city});
  final City city;

  String? get _imageAsset {
    final name = city.name.toLowerCase();
    const known = [
      'jaipur',
      'varanasi',
      'udaipur',
      'manali',
      'goa',
      'rishikesh',
    ];
    for (final item in known) {
      if (name.contains(item)) return 'lib/assets/home/$item.png';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final image = _imageAsset;
    if (image == null) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.teal),
        ),
        child: _SelectedCityLabel(city: city),
      );
    }
    return Semantics(
      image: true,
      label: 'Selected destination: ${city.name}, ${city.locationLabel}',
      child: Container(
        height: 176,
        width: double.infinity,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: Colors.white, width: 1.5),
          boxShadow: const [
            BoxShadow(
              color: Color(0x1A14294E),
              blurRadius: 22,
              offset: Offset(0, 10),
            ),
          ],
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(image, fit: BoxFit.cover, excludeFromSemantics: true),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x00141B34), Color(0xD6141B34)],
                  stops: [.28, 1],
                ),
              ),
            ),
            Positioned(
              left: 18,
              right: 18,
              bottom: 16,
              child: _SelectedCityLabel(city: city, onImage: true),
            ),
          ],
        ),
      ),
    );
  }
}

class _SelectedCityLabel extends StatelessWidget {
  const _SelectedCityLabel({required this.city, this.onImage = false});
  final City city;
  final bool onImage;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(
        Icons.check_circle_rounded,
        color: onImage ? Colors.white : AppColors.teal,
      ),
      const SizedBox(width: 14),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Your destination',
              style: AppTextStyles.caption.copyWith(
                color: onImage ? Colors.white70 : null,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              city.name,
              style: AppTextStyles.sectionTitle.copyWith(
                color: onImage ? Colors.white : null,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              city.locationLabel,
              style: AppTextStyles.bodyMuted.copyWith(
                color: onImage ? Colors.white70 : null,
              ),
            ),
          ],
        ),
      ),
    ],
  );
}
