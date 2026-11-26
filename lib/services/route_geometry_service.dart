import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:crypto/crypto.dart';
import 'package:latlong2/latlong.dart';

import 'city_pack_repository.dart';
import 'local_first_client.dart';

import '../config/api_config.dart';
import '../models/route_geometry.dart';

class RouteGeometryService {
  RouteGeometryService({http.Client? client, String? baseUrl})
    : _client = client ?? LocalFirstClient(),
      _ownsClient = client == null,
      _baseUrl = (baseUrl ?? ApiConfig.baseUrl).replaceFirst(RegExp(r'/$'), '');

  static const Duration _requestTimeout = Duration(seconds: 30);

  final http.Client _client;
  final bool _ownsClient;
  final String _baseUrl;

  Future<TripRouteGeometry> getRouteGeometry(
    String tripId, {
    int? dayNumber,
  }) async {
    final normalizedTripId = tripId.trim();
    if (normalizedTripId.isEmpty) {
      throw const RouteGeometryServiceException(
        'A valid trip ID is required to fetch route geometry.',
      );
    }

    final queryParams = <String, String>{};
    if (dayNumber != null) {
      queryParams['day_number'] = dayNumber.toString();
    }

    final uri = Uri.parse(
      '$_baseUrl/trips/${Uri.encodeComponent(normalizedTripId)}/route-geometry',
    ).replace(queryParameters: queryParams.isNotEmpty ? queryParams : null);

    final response = await _client.get(uri).timeout(_requestTimeout);
    if (response.statusCode != 200) {
      throw RouteGeometryServiceException(_errorMessage(response));
    }

    try {
      return TripRouteGeometry.fromJson(
        jsonDecode(response.body) as Map<String, dynamic>,
      );
    } on FormatException catch (error) {
      throw RouteGeometryServiceException(
        'The route geometry response was invalid.',
        error,
      );
    } on TypeError catch (error) {
      throw RouteGeometryServiceException(
        'The route geometry response format was unexpected.',
        error,
      );
    }
  }

  String _errorMessage(http.Response response) {
    try {
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final detail = body['detail'];
      if (detail is String && detail.isNotEmpty) return detail;
    } on Object {
      // Fall through to a stable message.
    }
    return 'Failed to load route geometry (${response.statusCode}).';
  }

  void close() {
    if (_ownsClient) _client.close();
  }
}

extension LocalRoadGeometry on RouteGeometryService {
  String _fingerprint(List<LatLng> points) => sha256
      .convert(
        utf8.encode(
          jsonEncode([
            _baseUrl,
            'driving',
            for (final point in points) [point.latitude, point.longitude],
          ]),
        ),
      )
      .toString();

  Future<({DayRouteGeometry day, DateTime? retrievedAt})?> cachedRoadDay(
    DayRouteGeometry overview,
  ) async {
    try {
      final payload = await CityPackRepository.shared.cachedRoadGeometry(
        _fingerprint(overview.points),
      );
      if (payload == null) return null;
      final day = DayRouteGeometry.fromJson({
        ...payload,
        'day_number': overview.dayNumber,
      });
      if (day.points.length < 2) return null;
      return (
        day: day,
        retrievedAt: DateTime.tryParse(
          payload['retrieved_at'] as String? ?? '',
        ),
      );
    } on Object {
      return null;
    }
  }

  Future<DayRouteGeometry> fetchRoadDay(DayRouteGeometry overview) async {
    final points = overview.points;
    if (points.length < 2 || points.length > 30) {
      throw const RouteGeometryServiceException(
        'The day needs two to thirty stops for road routing.',
      );
    }
    final abort = Completer<void>();
    try {
      final request =
          http.AbortableRequest(
              'POST',
              Uri.parse('$_baseUrl/routes/geometry'),
              abortTrigger: abort.future,
            )
            ..headers['Content-Type'] = 'application/json'
            ..body = jsonEncode({
              'points': [
                for (final point in points)
                  {'latitude': point.latitude, 'longitude': point.longitude},
              ],
            });
      final response = await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 12));
      if (response.statusCode != 200 || response.bodyBytes.length > 1000000) {
        throw const RouteGeometryServiceException(
          'Road routing is temporarily unavailable.',
        );
      }
      final payload = jsonDecode(response.body) as Map<String, dynamic>;
      final day = DayRouteGeometry.fromJson({
        ...payload,
        'day_number': overview.dayNumber,
      });
      if (day.points.length < 2 ||
          day.points.any(
            (point) =>
                !point.latitude.isFinite ||
                !point.longitude.isFinite ||
                point.latitude.abs() > 90 ||
                point.longitude.abs() > 180,
          )) {
        throw const RouteGeometryServiceException('Road geometry is invalid.');
      }
      try {
        await CityPackRepository.shared.saveRoadGeometry(
          _fingerprint(points),
          payload,
        );
      } on Object {
        /* A verified live route stays visible. */
      }
      return day;
    } finally {
      abort.complete();
    }
  }
}

class RouteGeometryServiceException implements Exception {
  const RouteGeometryServiceException(this.message, [this.cause]);

  final String message;
  final Object? cause;

  @override
  String toString() => message;
}
