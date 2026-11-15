import 'package:flutter/foundation.dart';

import 'trip_draft.dart';

/// Presentation state supplied by AuthController after local JWT verification.
/// Authentication and token ownership remain in AuthController, not this model.
enum YatraAuthMode { guest, signedIn }

/// Presentation cache. The account library supplies durable preferences and trips.
/// This list contains opened snapshots rather than the complete server library.
class YatraSession extends ChangeNotifier {
  YatraSession._();
  static final instance = YatraSession._();
  final List<TripDraft> _trips = [];
  List<TripDraft> get trips => List.unmodifiable(_trips);
  String name = 'Traveller';
  String pace = 'Balanced';
  final Set<String> favorites = {};
  final Set<String> interests = {};
  String libraryStatus = 'Preferences are stored on this device.';

  void applyLibrary(Map<String, dynamic> value, {String? status}) {
    favorites
      ..clear()
      ..addAll((value['favorites'] as List? ?? []).cast<String>());
    interests
      ..clear()
      ..addAll((value['interests'] as List? ?? []).cast<String>());
    pace = value['pace'] as String? ?? 'Balanced';
    if (status != null) libraryStatus = status;
    notifyListeners();
  }

  Map<String, dynamic> get library => {
    'favorites': favorites.toList()..sort(),
    'interests': interests.toList()..sort(),
    'pace': pace,
  };

  // ── Auth-mode UI state ──────────────────────────────────────────────────
  // UI identity only; verification and persistence belong to the controllers.
  YatraAuthMode authMode = YatraAuthMode.guest;

  /// Display email shown in the profile header when a sign-in UI has been used.
  /// This is a presentational value; it carries no verified identity claim.
  String? displayEmail;

  bool get isGuest => authMode == YatraAuthMode.guest;

  /// Mark session as guest mode. Clears any display email.
  void enterAsGuest() {
    authMode = YatraAuthMode.guest;
    displayEmail = null;
    notifyListeners();
  }

  /// Record a UI-level sign-in state. Does NOT call any backend or verify identity.
  /// AuthController calls this only after accepting a verified local JWT session.
  void markSignedIn({required String email, required String displayName}) {
    authMode = YatraAuthMode.signedIn;
    displayEmail = email;
    if (displayName.trim().isNotEmpty) name = displayName.trim();
    notifyListeners();
  }

  /// Sign out: revert to guest mode and clear display email.
  void signOut() {
    favorites.clear();
    interests.clear();
    authMode = YatraAuthMode.guest;
    displayEmail = null;
    name = 'Traveller';
    pace = 'Balanced';
    libraryStatus = 'Preferences are stored on this device.';
    notifyListeners();
  }

  // ── Trip session ────────────────────────────────────────────────────────

  void remember(TripDraft trip) {
    if (trip.tripId == null) return;
    _trips.removeWhere((item) => item.tripId == trip.tripId);
    _trips.insert(
      0,
      TripDraft(
        tripId: trip.tripId,
        title: trip.title,
        creationRequestId: trip.creationRequestId,
        destination: trip.destination,
        startDate: trip.startDate,
        endDate: trip.endDate,
        datesFlexible: trip.datesFlexible,
        durationDays: trip.durationDays,
        arrivalMethod: trip.arrivalMethod,
        arrivalPoint: trip.arrivalPoint,
        arrivalLatitude: trip.arrivalLatitude,
        arrivalLongitude: trip.arrivalLongitude,
        startLocationType: trip.startLocationType,
        startLocationName: trip.startLocationName,
        startLatitude: trip.startLatitude,
        startLongitude: trip.startLongitude,
        startLocationProvider: trip.startLocationProvider,
        startLocationProviderPlaceId: trip.startLocationProviderPlaceId,
        arrivalTime: trip.arrivalTime,
        purposes: {...trip.purposes},
        travelPace: trip.travelPace,
        budget: trip.budget,
        transportPreferences: {...trip.transportPreferences},
      ),
    );
    notifyListeners();
  }

  void setName(String value) {
    name = value.trim().isEmpty ? 'Traveller' : value.trim();
    notifyListeners();
  }

  void setPace(String value) {
    pace = value;
    notifyListeners();
  }

  void clearRecentTrips() {
    _trips.clear();
    notifyListeners();
  }

  void forgetTrip(String id) {
    _trips.removeWhere((trip) => trip.tripId == id);
    notifyListeners();
  }
}
