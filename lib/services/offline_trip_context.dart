import '../models/optimized_route.dart';
import '../models/saved_place.dart';
import '../models/trip_day.dart';
import '../models/trip_start_location.dart';
import 'offline_attraction_ranking.dart';

enum OfflineTripProposal { add, remove, replace, lightenDay, move, replan }

class OfflineTripChange {
  const OfflineTripChange({this.add, this.remove, this.move, this.day});
  final String? add;
  final String? remove;
  final String? move;
  final int? day;

  Map<String, dynamic> toJson() => {
    if (add != null) 'add': add,
    if (remove != null) 'remove': remove,
    if (move != null) 'move': move,
    if (day != null) 'day': day,
  };
}

class OfflineTripContext {
  const OfflineTripContext({
    this.days = const [],
    this.selections = const [],
    this.startLocation,
    this.budget,
  });

  final List<TripDay> days;
  final List<SavedPlace> selections;
  final TripStartLocation? startLocation;
  final String? budget;

  bool protects(String placeId) => selections.any(
    (selection) =>
        selection.placeId == placeId &&
        (selection.isLocked ||
            selection.mustVisit ||
            selection.assignmentMode == AssignmentMode.locked),
  );

  TripDay? day(int number) =>
      days.where((day) => day.dayNumber == number).firstOrNull;

  TripDay? today(DateTime cityDate) => days
      .where(
        (day) =>
            day.date.year == cityDate.year &&
            day.date.month == cityDate.month &&
            day.date.day == cityDate.day,
      )
      .firstOrNull;

  VisitWindow? remainingWindow(TripDay day, OptimizedRoute route) {
    if (day.dayType == DayType.rest || day.dayType == DayType.travel) {
      return null;
    }
    final start = minuteOfDay(day.startTime);
    final end = minuteOfDay(day.endTime);
    if (start == null || end == null) return null;
    var cursor = start;
    for (final stop in route.placesByDay[day.dayNumber] ?? const []) {
      if (stop.isSkipped || stop.isMissed) continue;
      final departure = minuteOfDay(stop.plannedDepartureTime);
      if (departure == null) return null;
      if (departure > cursor) cursor = departure;
    }
    for (final pause in route.breaks) {
      if (pause.dayNumber != day.dayNumber) continue;
      final finish = minuteOfDay(pause.endTime);
      if (finish == null) return null;
      if (finish > cursor) cursor = finish;
    }
    if (cursor >= end) return null;
    const weekdays = [
      'monday',
      'tuesday',
      'wednesday',
      'thursday',
      'friday',
      'saturday',
      'sunday',
    ];
    return (weekday: weekdays[day.date.weekday - 1], start: cursor, end: end);
  }
}
