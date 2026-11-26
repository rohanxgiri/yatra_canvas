import 'package:flutter/material.dart';

import 'offline_data_screen.dart';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:geolocator/geolocator.dart';

import '../../data/popular_destinations.dart';
import '../../models/trip_draft.dart';
import '../../models/trip_day.dart';
import '../../models/saved_place.dart';
import '../../models/trip_start_location.dart';
import '../../models/yatra_session.dart';
import '../../models/auth_controller.dart';
import '../../models/library_controller.dart';
import 'my_trips_screen.dart';
import '../../services/trip_service.dart';
import '../../services/saved_place_service.dart';
import '../../services/local_first_client.dart';
import '../../theme/yc_motion.dart';
import '../../theme/yc_style.dart';
import '../../widgets/yc_pressable.dart';
import '../../widgets/yc_scaffold.dart';
import '../../widgets/selection_chip.dart';
import '../../widgets/place_card.dart';
import '../auth/account_entry_screen.dart';
import 'edit_profile_screen.dart';
import '../home/widgets/home_destination_card.dart';
import '../home/widgets/home_style.dart';
import '../create_trip/destination_selection_screen.dart';
import '../create_trip/plan_days_screen.dart';
import '../place_discovery/place_discovery_screen.dart';
import '../trip_map/trip_map_screen.dart';

void _open(BuildContext context, Widget page) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

// ─────────────────────────────────────────────────────────────────────────────
// ProfileScreen
// ─────────────────────────────────────────────────────────────────────────────

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    required this.favorites,
    required this.onFavorite,
    this.embedded = false,
    this.onOpenSaved,
    super.key,
  });

  final Set<String> favorites;
  final ValueChanged<String> onFavorite;
  final bool embedded;
  final VoidCallback? onOpenSaved;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  void _openAccountEntry({bool signup = false}) => Navigator.of(context).push(
    YCRoutes.standard<void>(builder: (_) => AccountEntryScreen(signup: signup)),
  );

  void _openSaved() {
    if (widget.onOpenSaved case final open?) {
      open();
      return;
    }
    _open(
      context,
      SavedScreen(
        favorites: widget.favorites,
        onFavorite: (name) => setState(() => widget.onFavorite(name)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: YatraSession.instance,
    builder: (context, _) {
      final session = YatraSession.instance;
      final isGuest = session.isGuest;
      void editPreferences() => _open(context, const SettingsScreen());
      return _AccountCanvas(
        storageKey: 'profile-scroll',
        embedded: widget.embedded,
        title: 'Your profile',
        icon: Icons.person_outline_rounded,
        children: [
          _ProfileHero(
            name: session.name,
            identity: isGuest
                ? 'Guest traveller'
                : session.displayEmail ?? 'Signed in',
            onEdit: isGuest
                ? null
                : () => _open(context, const EditProfileScreen()),
          ),
          const SizedBox(height: 14),
          _ProfileShortcuts(
            tripCount: session.trips.length,
            savedCount: widget.favorites.length,
            onTrips: () => _open(context, const TripHistoryScreen()),
            onSaved: _openSaved,
          ),
          const SizedBox(height: 16),
          if (isGuest) ...[
            _AccountPanel(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Your YatraCanvas account', style: YCStyle.cardTitle),
                    const SizedBox(height: 4),
                    Text(
                      'Sign in or create an account to sync your saved destinations and travel preferences.',
                      style: YCStyle.secondary,
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        FilledButton(
                          onPressed: () => _openAccountEntry(signup: true),
                          child: const Text('Create account'),
                        ),
                        TextButton(
                          onPressed: _openAccountEntry,
                          child: const Text('Sign in'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
          _TravelStylePanel(
            pace: session.pace,
            interests: session.interests,
            onEdit: editPreferences,
          ),
          const SizedBox(height: 16),
          _AccountPanel(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Column(
                children: [
                  _YCRow(
                    icon: Icons.settings_outlined,
                    title: 'Settings',
                    onTap: editPreferences,
                  ),
                  _YCRowDivider(),
                  const _YCRow(
                    icon: Icons.info_outline_rounded,
                    title: 'About YatraCanvas',
                    subtitle: 'Version 0.1.0',
                  ),
                  if (!isGuest) ...[
                    _YCRowDivider(),
                    _YCRow(
                      icon: Icons.logout_rounded,
                      title: 'Sign out',
                      destructive: true,
                      onTap: () => AuthController.instance.logout(),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      );
    },
  );
}

class _AccountCanvas extends StatelessWidget {
  const _AccountCanvas({
    required this.storageKey,
    required this.embedded,
    required this.title,
    required this.icon,
    required this.children,
    this.subtitle,
  });

  final String storageKey;
  final bool embedded;
  final String title;
  final String? subtitle;
  final IconData icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final canGoBack = !embedded && Navigator.canPop(context);
    return Theme(
      data: YCStyle.theme(context),
      child: Scaffold(
        backgroundColor: const Color(0xFFBCD8FC),
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFFFFAEF), Color(0xFFE3EFFE), Color(0xFFA5CBFB)],
              stops: [0, .42, 1],
            ),
          ),
          child: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(.85, -.9),
                radius: .72,
                colors: [Color(0x63FFE9AB), Color(0x00FFE9AB)],
              ),
            ),
            child: SafeArea(
              bottom: !embedded,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 700),
                  child: ListView(
                    key: PageStorageKey(storageKey),
                    padding: EdgeInsets.fromLTRB(
                      22,
                      22,
                      22,
                      embedded ? 144 : 32,
                    ),
                    children: [
                      if (canGoBack) ...[
                        const Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: BackButton(color: YCStyle.ink),
                        ),
                        const SizedBox(height: 4),
                      ],
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Semantics(
                                  header: true,
                                  child: Text(title, style: YCStyle.display),
                                ),
                                if (subtitle case final text?) ...[
                                  const SizedBox(height: 5),
                                  Text(text, style: YCStyle.secondary),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          _AccountIcon(icon),
                        ],
                      ),
                      const SizedBox(height: 20),
                      ...children,
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AccountIcon extends StatelessWidget {
  const _AccountIcon(this.icon, {this.size = 46});

  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: const Color(0xFFE6F0FF),
      borderRadius: BorderRadius.circular(15),
      border: Border.all(color: Colors.white),
    ),
    child: SizedBox.square(
      dimension: size,
      child: Icon(icon, color: YCStyle.blue, size: 22),
    ),
  );
}

class _AccountPanel extends StatelessWidget {
  const _AccountPanel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0xEBFFFFFF),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(22),
      side: const BorderSide(color: Colors.white),
    ),
    clipBehavior: Clip.antiAlias,
    child: child,
  );
}

class _AccountArtwork extends StatelessWidget {
  const _AccountArtwork({
    required this.child,
    this.minimumHeight = 216,
    this.image = 'journey_editorial',
  });

  final Widget child;
  final double minimumHeight;
  final String image;

  @override
  Widget build(BuildContext context) => Container(
    constraints: BoxConstraints(minHeight: minimumHeight),
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: const Color(0xFF173358),
      borderRadius: BorderRadius.circular(YCStyle.heroRadius),
      boxShadow: const [
        BoxShadow(
          color: Color(0x23152E57),
          blurRadius: 20,
          offset: Offset(0, 10),
        ),
      ],
    ),
    child: Stack(
      alignment: AlignmentDirectional.bottomStart,
      fit: StackFit.passthrough,
      children: [
        Positioned.fill(
          child: ExcludeSemantics(
            child: Image.asset(
              '${HomeStyle.assetRoot}$image.png',
              fit: BoxFit.cover,
              alignment: Alignment.centerRight,
            ),
          ),
        ),
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: [
                  Color(0x1517314F),
                  Color(0x70152E50),
                  Color(0xFA142846),
                ],
                stops: [0, .42, 1],
              ),
            ),
          ),
        ),
        Padding(padding: const EdgeInsets.all(20), child: child),
      ],
    ),
  );
}

class _ProfileHero extends StatelessWidget {
  const _ProfileHero({required this.name, required this.identity, this.onEdit});

  final String name;
  final String identity;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final initials = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .take(2)
        .map((word) => word.characters.first)
        .join()
        .toUpperCase();
    return _AccountArtwork(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ExcludeSemantics(
                child: CircleAvatar(
                  radius: 26,
                  backgroundColor: const Color(0xFFF0F6FF),
                  foregroundColor: YCStyle.blue,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      initials.isEmpty ? 'T' : initials,
                      style: YCStyle.cardTitle.copyWith(color: YCStyle.blue),
                    ),
                  ),
                ),
              ),
              const Spacer(),
              if (onEdit != null)
                IconButton.filledTonal(
                  tooltip: 'Edit profile',
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined),
                  style: IconButton.styleFrom(
                    foregroundColor: YCStyle.ink,
                    backgroundColor: const Color(0xF5FFFFFF),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 24),
          Text(name, style: YCStyle.title.copyWith(color: Colors.white)),
          const SizedBox(height: 4),
          Text(
            identity,
            style: YCStyle.secondary.copyWith(color: const Color(0xFFE1EDFF)),
          ),
        ],
      ),
    );
  }
}

class _ProfileShortcuts extends StatelessWidget {
  const _ProfileShortcuts({
    required this.tripCount,
    required this.savedCount,
    required this.onTrips,
    required this.onSaved,
  });

  final int tripCount;
  final int savedCount;
  final VoidCallback onTrips;
  final VoidCallback onSaved;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final cards = [
        _ProfileShortcut(
          icon: Icons.luggage_outlined,
          title: 'My Trips',
          count: tripCount,
          summary: 'Recently opened',
          onTap: onTrips,
        ),
        _ProfileShortcut(
          icon: Icons.favorite_border_rounded,
          title: 'Saved Destinations',
          count: savedCount,
          summary: 'In your collection',
          countKey: const ValueKey('profile-saved-count'),
          onTap: onSaved,
        ),
      ];
      if (constraints.maxWidth < 340 &&
          MediaQuery.textScalerOf(context).scale(16) > 21) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [cards.first, const SizedBox(height: 10), cards.last],
        );
      }
      return IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: cards.first),
            const SizedBox(width: 10),
            Expanded(child: cards.last),
          ],
        ),
      );
    },
  );
}

class _ProfileShortcut extends StatelessWidget {
  const _ProfileShortcut({
    required this.icon,
    required this.title,
    required this.count,
    required this.summary,
    required this.onTap,
    this.countKey,
  });

  final IconData icon;
  final String title;
  final int count;
  final String summary;
  final VoidCallback onTap;
  final Key? countKey;

  @override
  Widget build(BuildContext context) => YCPressable(
    onTap: onTap,
    borderRadius: BorderRadius.circular(22),
    child: _AccountPanel(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _AccountIcon(icon, size: 36),
                const Spacer(),
                const Icon(
                  Icons.arrow_outward_rounded,
                  size: 16,
                  color: YCStyle.blue,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              '$count',
              key: countKey,
              style: YCStyle.title.copyWith(fontSize: 29),
            ),
            Text(title, style: YCStyle.cardTitle.copyWith(fontSize: 14)),
            const SizedBox(height: 3),
            Text(summary, style: YCStyle.caption),
          ],
        ),
      ),
    ),
  );
}

class _TravelStylePanel extends StatelessWidget {
  const _TravelStylePanel({
    required this.pace,
    required this.interests,
    required this.onEdit,
  });

  final String pace;
  final Set<String> interests;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) => YCPressable(
    onTap: onEdit,
    borderRadius: BorderRadius.circular(22),
    child: _AccountPanel(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _AccountIcon(Icons.tune_rounded, size: 38),
                const SizedBox(width: 10),
                Expanded(
                  child: Text('Travel Preferences', style: YCStyle.cardTitle),
                ),
                const Icon(Icons.chevron_right_rounded, color: YCStyle.blue),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _ProfilePill(pace, highlighted: true),
                for (final interest in interests.take(3))
                  _ProfilePill(interest),
                if (interests.length > 3)
                  _ProfilePill('+${interests.length - 3} interests'),
                if (interests.isEmpty) const _ProfilePill('Add interests'),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class _ProfilePill extends StatelessWidget {
  const _ProfilePill(this.text, {this.highlighted = false});

  final String text;
  final bool highlighted;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: highlighted ? YCStyle.selected : const Color(0xFFF5F7FA),
      borderRadius: BorderRadius.circular(30),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Text(
        text,
        style: YCStyle.caption.copyWith(
          color: highlighted ? YCStyle.blue : YCStyle.muted,
        ),
      ),
    ),
  );
}

class _YCRow extends StatelessWidget {
  const _YCRow({
    required this.icon,
    required this.title,
    this.subtitle,
    this.onTap,
    this.destructive = false,
  });
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final foreground = destructive
        ? const Color(0xFFCC3333)
        : const Color(0xFF141B34);
    final iconColor = destructive
        ? const Color(0xFFCC3333)
        : const Color(0xFF1A4FC4);

    Widget row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        children: [
          Icon(icon, color: iconColor, size: 22),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontFamily: 'HomeInter',
                    fontSize: 15,
                    fontWeight: FontWeight.w400,
                    color: foreground,
                  ),
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: const TextStyle(
                      fontFamily: 'HomeInter',
                      fontSize: 12,
                      color: Color(0xFF8A9AB8),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
          if (onTap != null)
            Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: const Color(0xFFB8C8DC),
            ),
        ],
      ),
    );

    if (onTap != null) {
      return InkWell(
        onTap: onTap,
        splashFactory: NoSplash.splashFactory,
        highlightColor: const Color(0x08055EC8),
        borderRadius: BorderRadius.circular(8),
        child: row,
      );
    }
    return row;
  }
}

class _YCRowDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return const Divider(height: 1, thickness: 1, color: Color(0xFFEEF3FA));
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// SavedScreen
// ─────────────────────────────────────────────────────────────────────────────

class SavedScreen extends StatefulWidget {
  const SavedScreen({
    required this.favorites,
    required this.onFavorite,
    this.embedded = false,
    this.onExplore,
    super.key,
  });

  final Set<String> favorites;
  final ValueChanged<String> onFavorite;
  final bool embedded;
  final VoidCallback? onExplore;

  @override
  State<SavedScreen> createState() => _SavedScreenState();
}

class _SavedScreenState extends State<SavedScreen> {
  static const _destinations = [
    ...popularDestinations,
    PopularDestination(
      name: 'Ujjain',
      region: 'Madhya Pradesh',
      image: 'ujjain',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final names = widget.favorites.toList()..sort();
    return _AccountCanvas(
      storageKey: 'saved-scroll',
      embedded: widget.embedded,
      title: 'Saved',
      subtitle: names.isEmpty
          ? null
          : '${names.length} ${names.length == 1 ? 'destination' : 'destinations'} in your collection',
      icon: Icons.favorite_border_rounded,
      children: [
        AnimatedSize(
          alignment: Alignment.topCenter,
          duration: YCMotion.duration(context, YCMotion.component),
          curve: YCMotion.standard,
          child: YCContentEntrance(
            key: ValueKey(names.isEmpty),
            child: names.isEmpty ? _emptyCollection() : _destinationGrid(names),
          ),
        ),
        const SizedBox(height: 20),
        _AccountPanel(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: _YCRow(
              icon: Icons.bookmark_border_rounded,
              title: 'Places in your trips',
              subtitle: 'Open your plans and edit their places',
              onTap: () => _open(context, const TripHistoryScreen()),
            ),
          ),
        ),
      ],
    );
  }

  Widget _emptyCollection() => _AccountArtwork(
    minimumHeight: 260,
    image: 'udaipur',
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _AccountIcon(Icons.favorite_border_rounded),
        const SizedBox(height: 16),
        Text(
          'No saved destinations yet',
          style: YCStyle.sectionTitle.copyWith(color: Colors.white),
        ),
        const SizedBox(height: 5),
        Text(
          'Tap the heart on any destination you want to come back to.',
          style: YCStyle.secondary.copyWith(color: const Color(0xFFE1EDFF)),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed:
              widget.onExplore ??
              () {
                if (Navigator.canPop(context)) {
                  Navigator.pop(context);
                } else {
                  _open(context, const DestinationSelectionScreen());
                }
              },
          style: FilledButton.styleFrom(
            backgroundColor: Colors.white,
            foregroundColor: YCStyle.blue,
          ),
          icon: const Icon(Icons.explore_outlined, size: 19),
          label: const Text('Back to exploring'),
        ),
      ],
    ),
  );

  Widget _destinationGrid(List<String> names) => LayoutBuilder(
    builder: (context, constraints) {
      final singleColumn =
          constraints.maxWidth < 300 &&
          MediaQuery.textScalerOf(context).scale(16) > 21;
      final hasLead = !singleColumn && names.length.isOdd;
      final cards = [for (final name in names) _destinationCard(name)];
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (singleColumn)
            for (var index = 0; index < cards.length; index++) ...[
              if (index > 0) const SizedBox(height: 12),
              cards[index],
            ]
          else ...[
            if (hasLead) cards.first,
            for (
              var index = hasLead ? 1 : 0;
              index < cards.length;
              index += 2
            ) ...[
              if (index > 0) const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: cards[index]),
                  const SizedBox(width: 12),
                  Expanded(child: cards[index + 1]),
                ],
              ),
            ],
          ],
        ],
      );
    },
  );

  Widget _destinationCard(String name) {
    final destination = _destinations
        .where((place) => place.name == name)
        .firstOrNull;
    return HomeDestinationCard(
      key: ValueKey(name),
      name: name,
      region: destination?.region ?? 'Saved destination',
      image: destination?.image,
      favorite: true,
      onFavorite: () => setState(() => widget.onFavorite(name)),
      onTap: () =>
          _open(context, DestinationSelectionScreen(initialQuery: name)),
    );
  }
}

class TripHistoryScreen extends StatefulWidget {
  const TripHistoryScreen({this.loadOfflineTrips, this.auth, super.key});
  final Future<List<TripDraft>> Function()? loadOfflineTrips;
  final AuthController? auth;
  @override
  State<TripHistoryScreen> createState() => _TripHistoryScreenState();
}

class _TripHistoryScreenState extends State<TripHistoryScreen> {
  String _filter = 'Upcoming';
  bool _loadingOffline = false;
  bool _filterChanged = false;
  String? _offlineError;
  @override
  void initState() {
    super.initState();
    _chooseFilter();
    final auth = widget.auth ?? AuthController.instance;
    if ((!auth.signedIn || widget.loadOfflineTrips != null) &&
        (!kIsWeb || widget.loadOfflineTrips != null)) {
      _loadOffline();
    }
  }

  void _chooseFilter() {
    final statuses = YatraSession.instance.trips.map(_status).toSet();
    if (statuses.contains('Ongoing')) {
      _filter = 'Ongoing';
    } else if (!statuses.contains('Upcoming') && statuses.contains('Past')) {
      _filter = 'Past';
    }
  }

  Future<void> _loadOffline() async {
    final auth = widget.auth ?? AuthController.instance;
    final generation = auth.generation;
    setState(() {
      _loadingOffline = true;
      _offlineError = null;
    });
    try {
      final load =
          widget.loadOfflineTrips ??
          OfflineTripStore.forAccount(auth.session?.user.id).listTrips;
      final restored = await load();
      if (!mounted || auth.generation != generation) return;
      for (final trip in restored.reversed) {
        // Current session snapshots may contain more recent in-progress edits.
        if (!YatraSession.instance.trips.any(
          (item) => item.tripId == trip.tripId,
        )) {
          YatraSession.instance.remember(trip);
        }
      }
      if (!_filterChanged) _chooseFilter();
    } catch (_) {
      if (!mounted || auth.generation != generation) return;
      _offlineError = 'Could not open trips saved on this device. Previously opened plans are kept. Please retry.';
    } finally {
      if (mounted) setState(() => _loadingOffline = false);
    }
  }

  String _status(TripDraft trip) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    if (trip.startDate.isAfter(today)) return 'Upcoming';
    if (trip.endDate.isBefore(today)) return 'Past';
    return 'Ongoing';
  }

  @override
  Widget build(BuildContext context) {
    final auth = widget.auth ?? AuthController.instance;
    if (auth.signedIn && !auth.isAdmin && widget.loadOfflineTrips == null) {
      return MyTripsScreen(auth: auth);
    }
    return ListenableBuilder(
      listenable: YatraSession.instance,
      builder: (context, _) {
        final trips = YatraSession.instance.trips
            .where((trip) => _status(trip) == _filter)
            .toList();
        return YCScaffold(
          appBar: AppBar(title: const Text('Your trips')),
          body: SafeArea(
            top: false,
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Text('Every journey has a story.', style: YCStyle.title),
                const SizedBox(height: 12),
                Text(
                  'Trips saved on this device or opened during this session.',
                  style: YCStyle.secondary,
                ),
                const SizedBox(height: 24),
                if (_loadingOffline && YatraSession.instance.trips.isEmpty)
                  const YCStateCard(
                    title: 'Opening saved trips',
                    message: 'Reading plans stored on this device.',
                    loading: true,
                  ),
                if (_offlineError != null)
                  YCStateCard(
                    title: 'Saved trips could not load',
                    message: _offlineError!,
                    actionLabel: 'Retry',
                    onAction: _loadOffline,
                  ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final label in ['Upcoming', 'Ongoing', 'Past'])
                      SelectionChip(
                        label: label,
                        selected: _filter == label,
                        onSelected: (_) => setState(() {
                          _filterChanged = true;
                          _filter = label;
                        }),
                      ),
                  ],
                ),
                const SizedBox(height: 24),
                if (trips.isEmpty && !_loadingOffline && _offlineError == null)
                  _TripHistoryEmpty(
                    title: _filter == 'Past'
                        ? 'Memories start with a plan'
                        : 'Room for your next journey',
                    message:
                        'No ${_filter.toLowerCase()} trips in this session.',
                    actionLabel: 'Plan a trip',
                    onAction: () =>
                        _open(context, const DestinationSelectionScreen()),
                  ),
                for (final trip in trips) ...[
                  _LightCard(
                    child: _YCRow(
                      icon: Icons.route_outlined,
                      title:
                          trip.title ?? trip.destination?.name ?? 'Your trip',
                      subtitle:
                          '${MaterialLocalizations.of(context).formatMediumDate(trip.startDate)} · ${trip.durationDays} days',
                      onTap: () =>
                          _open(context, TripSummaryScreen(draft: trip)),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _TripHistoryEmpty extends StatelessWidget {
  const _TripHistoryEmpty({
    required this.title,
    required this.message,
    required this.actionLabel,
    required this.onAction,
  });

  final String title;
  final String message;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(28),
      border: Border.all(color: YCStyle.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AspectRatio(
          aspectRatio: 16 / 9,
          child: Image.asset(
            'lib/assets/home/journey_editorial.png',
            fit: BoxFit.cover,
            excludeFromSemantics: true,
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: YCStyle.sectionTitle),
              const SizedBox(height: 8),
              Text(message, style: YCStyle.secondary),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: onAction,
                icon: const Icon(Icons.arrow_forward_rounded),
                label: Text(actionLabel),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

// ─────────────────────────────────────────────────────────────────────────────
// TripSummaryScreen
// ─────────────────────────────────────────────────────────────────────────────

class TripSummaryScreen extends StatefulWidget {
  const TripSummaryScreen({
    required this.draft,
    this.tripService,
    this.savedPlaceService,
    super.key,
  });
  final TripDraft draft;
  final TripService? tripService;
  final SavedPlaceService? savedPlaceService;
  @override
  State<TripSummaryScreen> createState() => _TripSummaryScreenState();
}

class _TripSummaryScreenState extends State<TripSummaryScreen> {
  late final _trips = widget.tripService ?? TripService();
  late final _saved = widget.savedPlaceService ?? SavedPlaceService();
  List<TripDay> _days = [];
  List<SavedPlace> _places = [];
  bool _loading = true;
  bool _daysLoaded = false;
  bool _placesLoaded = false;
  String? _error;
  final Set<String> _removing = {};
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final id = widget.draft.tripId;
    if (id == null) {
      setState(() {
        _loading = false;
        _error = 'Save this trip before opening its places.';
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    var failed = false;
    await Future.wait([
      () async {
        try {
          final days = await _trips.getTripDays(id);
          if (!mounted) return;
          _days = days;
          _daysLoaded = true;
        } catch (_) {
          failed = true;
        }
      }(),
      () async {
        try {
          final places = await _saved.getSavedPlaces(id);
          if (!mounted) return;
          _places = places;
          _placesLoaded = true;
        } catch (_) {
          failed = true;
        }
      }(),
    ]);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _error = failed
          ? 'Some trip details could not refresh. Check your connection and try again.'
          : null;
    });
  }

  Future<void> _remove(SavedPlace place) async {
    if (_removing.contains(place.placeId)) return;
    setState(() => _removing.add(place.placeId));
    try {
      await _saved.removeSavedPlace(widget.draft.tripId!, place.placeId);
      if (mounted) {
        setState(() => _places.removeWhere((p) => p.placeId == place.placeId));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not remove this place. Please try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _removing.remove(place.placeId));
    }
  }

  @override
  void dispose() {
    if (widget.tripService == null) _trips.close();
    if (widget.savedPlaceService == null) _saved.close();
    super.dispose();
  }

  void _continue() {
    final draft = widget.draft;
    if (draft.destination == null) return;
    final hasStart =
        draft.startLatitude != null && draft.startLongitude != null;
    _open(
      context,
      PlaceDiscoveryScreen(
        city: draft.destination!,
        tripId: draft.tripId,
        tripPurposes: draft.purposes,
        durationDays: draft.durationDays,
        routeStartReady: hasStart,
        startLocation: hasStart
            ? TripStartLocation(
                tripId: draft.tripId!,
                type: draft.startLocationType,
                name: draft.startLocationName ?? 'Trip start',
                latitude: draft.startLatitude!,
                longitude: draft.startLongitude!,
              )
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final trip = widget.draft;
    return YCScaffold(
      appBar: AppBar(title: const Text('Trip details')),
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              _TripSummaryHero(trip: trip),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _continue,
                child: const Text('Continue planning'),
              ),
              const SizedBox(height: 8),
              if (trip.tripId != null)
                OutlinedButton.icon(
                  onPressed: () => _open(
                    context,
                    TripMapScreen(
                      tripId: trip.tripId!,
                      cityId: trip.destination?.id,
                    ),
                  ),
                  icon: const Icon(Icons.map_outlined),
                  label: const Text('View itinerary on map'),
                ),
              const SizedBox(height: 24),
              if (_loading)
                const YCStateCard(
                  title: 'Opening your plan',
                  message: 'Loading saved places and day settings.',
                  loading: true,
                )
              else ...[
                if (_error != null)
                  YCStateCard(
                    title: 'Could not refresh everything',
                    message: _error!,
                    actionLabel: 'Retry',
                    onAction: _load,
                  ),
                if (_daysLoaded)
                  _LightCard(
                    child: _YCRow(
                      icon: Icons.calendar_month_outlined,
                      title:
                          '${_days.where((d) => d.dayType == DayType.rest).length} rest days',
                      subtitle: 'Adjust sightseeing hours and days off',
                      onTap: () async {
                        await Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                PlanDaysScreen(tripId: trip.tripId!),
                          ),
                        );
                        if (mounted) _load();
                      },
                    ),
                  ),
                const SizedBox(height: 24),
                Text(
                  _placesLoaded
                      ? '${_places.length} selected places'
                      : 'Places have not loaded yet',
                  style: YCStyle.sectionTitle,
                ),
                const SizedBox(height: 16),
                if (_placesLoaded && _places.isEmpty)
                  YCStateCard(
                    title: 'What would you like to see?',
                    message:
                        'Choose a few places to begin shaping your itinerary.',
                    actionLabel: 'Find places',
                    onAction: _continue,
                  ),
                for (final saved in _places) ...[
                  PlaceCard(
                    name: saved.place.name,
                    description: saved.notes ?? 'Included in this trip',
                    category: saved.place.category,
                    normalizedCategory: saved.place.normalizedCategory,
                    imageData: saved.place.image,
                    selected: true,
                    actionLabel: 'Remove',
                    actionBusy: _removing.contains(saved.placeId),
                    onAction: () => _remove(saved),
                  ),
                  const SizedBox(height: 12),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _TripSummaryHero extends StatelessWidget {
  const _TripSummaryHero({required this.trip});

  final TripDraft trip;

  @override
  Widget build(BuildContext context) {
    final destination = trip.destination?.name ?? 'Your journey';
    const bundledCities = <String>{
      'Jaipur',
      'Varanasi',
      'Ujjain',
      'Udaipur',
      'Manali',
      'Goa',
      'Rishikesh',
    };
    return Container(
      height: 300,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: YCStyle.ink,
        borderRadius: BorderRadius.circular(30),
        image: bundledCities.contains(destination)
            ? DecorationImage(
                image: AssetImage(
                  'lib/assets/home/${destination.toLowerCase()}.png',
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
            colors: [Color(0x08000000), Color(0xE1141B34)],
            stops: [.28, 1],
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${trip.durationDays} DAYS AWAY',
                style: YCStyle.caption.copyWith(
                  color: YCStyle.saffron,
                  letterSpacing: 1,
                ),
              ),
              const Spacer(),
              Text(
                destination,
                style: YCStyle.display.copyWith(color: Colors.white),
              ),
              const SizedBox(height: 7),
              Text(
                '${MaterialLocalizations.of(context).formatMediumDate(trip.startDate)} – ${MaterialLocalizations.of(context).formatMediumDate(trip.endDate)}',
                style: YCStyle.body.copyWith(color: Colors.white),
              ),
              const SizedBox(height: 12),
              Text(
                trip.purposes.join(' · '),
                style: YCStyle.secondary.copyWith(color: Colors.white70),
              ),
              const SizedBox(height: 5),
              Text(
                'Starting from ${trip.startLocationName ?? trip.arrivalPoint}',
                style: YCStyle.secondary.copyWith(color: Colors.white70),
              ),
              const SizedBox(height: 5),
              Text(
                '${trip.travelPace} pace · ${trip.transportPreferences.join(', ')}',
                style: YCStyle.secondary.copyWith(color: Colors.white70),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// SettingsScreen
// ─────────────────────────────────────────────────────────────────────────────

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final _name = TextEditingController(text: YatraSession.instance.name);
  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _locationSettings() async {
    try {
      final opened = await Geolocator.openAppSettings();
      if (!opened && mounted) {
        _notice('Open your device settings to manage location access.');
      }
    } catch (_) {
      if (mounted) {
        _notice(
          'Use your device or browser settings to manage location access.',
        );
      }
    }
  }

  void _notice(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: YatraSession.instance,
    builder: (context, _) => YCScaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text('Make yourself at home.', style: YCStyle.title),
            const SizedBox(height: 24),
            Text('Your profile', style: YCStyle.sectionTitle),
            const SizedBox(height: 12),
            if (AuthController.instance.signedIn)
              _LightCard(
                child: _YCRow(
                  icon: Icons.person_outline,
                  title: 'Edit profile',
                  subtitle: YatraSession.instance.name,
                  onTap: () => _open(context, const EditProfileScreen()),
                ),
              )
            else ...[
              TextField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                maxLength: 40,
                decoration: const InputDecoration(labelText: 'Preferred name'),
                onSubmitted: (value) {
                  YatraSession.instance.setName(value);
                  _notice('Name updated for this session.');
                },
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () {
                    YatraSession.instance.setName(_name.text);
                    _notice('Name updated for this session.');
                  },
                  child: const Text('Save name'),
                ),
              ),
            ],
            const SizedBox(height: 20),
            Text('Travel preferences', style: YCStyle.sectionTitle),
            const SizedBox(height: 8),
            Text('Default pace for new trips', style: YCStyle.secondary),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final pace in ['Relaxed', 'Balanced', 'Packed'])
                  SelectionChip(
                    label: pace,
                    selected: YatraSession.instance.pace == pace,
                    onSelected: (_) async {
                      final error = await LibraryController.instance.update({
                        'pace': pace,
                      });
                      if (mounted) {
                        setState(() {});
                        if (error != null) _notice(error);
                      }
                    },
                  ),
              ],
            ),
            const SizedBox(height: 24),
            Text('Default interests for new trips', style: YCStyle.cardTitle),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final interest in [
                  'Religious / Spiritual',
                  'Sightseeing',
                  'Culture & Heritage',
                  'Food Exploration',
                  'Nature',
                  'Relaxation',
                  'Family Trip',
                  'Photography',
                  'Shopping',
                  'Mixed Trip',
                ])
                  SelectionChip(
                    label: interest,
                    selected: YatraSession.instance.interests.contains(
                      interest,
                    ),
                    onSelected: (_) async {
                      final error = await LibraryController.instance.update(
                        {},
                        transform: (previous) {
                          final values = (previous['interests'] as List)
                              .cast<String>()
                              .toSet();
                          if (!values.add(interest)) values.remove(interest);
                          return {'interests': values.toList()..sort()};
                        },
                      );
                      if (mounted && error != null) _notice(error);
                    },
                  ),
              ],
            ),
            TextButton.icon(
              onPressed: () =>
                  LibraryController.instance.restore(refresh: true),
              icon: const Icon(Icons.sync),
              label: const Text('Refresh saved preferences'),
            ),
            const SizedBox(height: 24),
            _LightCard(
              child: Column(
                children: [
                  _YCRow(
                    icon: Icons.location_on_outlined,
                    title: 'Location permissions',
                    subtitle: 'Used only when you choose your current location',
                    onTap: _locationSettings,
                  ),
                  _YCRowDivider(),
                  if (!kIsWeb) ...[
                    _YCRow(
                      icon: Icons.download_for_offline_outlined,
                      title: 'Offline data',
                      subtitle: 'City packs, street maps and cached photos',
                      onTap: () => _open(context, const OfflineDataScreen()),
                    ),
                    _YCRowDivider(),
                  ],
                  const _YCRow(
                    icon: Icons.light_mode_outlined,
                    title: 'Appearance',
                    subtitle: 'YatraCanvas light appearance',
                  ),
                  _YCRowDivider(),
                  const _YCRow(
                    icon: Icons.notifications_none,
                    title: 'Notifications',
                    subtitle: 'Trip notifications are not available yet',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            _LightCard(
              child: Column(
                children: [
                  _YCRow(
                    icon: Icons.history,
                    title: 'Clear recent trip list',
                    subtitle: 'Keeps your saved trip data intact',
                    onTap: () {
                      YatraSession.instance.clearRecentTrips();
                      _notice(
                        'Recent trip list cleared. Saved trip data was not deleted.',
                      );
                    },
                  ),
                  _YCRowDivider(),
                  const _YCRow(
                    icon: Icons.info_outline,
                    title: 'About YatraCanvas',
                    subtitle:
                        'Thoughtful journeys, at your pace. Version 0.1.0',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Text(YatraSession.instance.libraryStatus, style: YCStyle.secondary),
          ],
        ),
      ),
    ),
  );
}

// ─────────────────────────────────────────────────────────────────────────────
// _LightCard (white surface for non-profile screens)
// ─────────────────────────────────────────────────────────────────────────────

class _LightCard extends StatelessWidget {
  const _LightCard({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: const BorderSide(color: YCStyle.border),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: child,
    ),
  );
}
