import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../models/auth_controller.dart';
import 'backend_client.dart';

class LibraryFailure implements Exception {
  const LibraryFailure(this.message, {this.conflict = false});
  final String message;
  final bool conflict;
  @override
  String toString() => message;
}

class AccountLibraryRepository {
  AccountLibraryRepository({
    required this.auth,
    http.Client? client,
    String? baseUrl,
  }) : client = client ?? BackendClient(),
       base = baseUrl ?? ApiConfig.baseUrl;
  final AuthController auth;
  final http.Client client;
  final String base;
  Future<Map<String, dynamic>> request(
    String path, {
    String method = 'GET',
    Map<String, dynamic>? body,
  }) async {
    final identity = auth.session;
    final generation = auth.generation;
    if (identity == null || identity.expired || auth.isAdmin) {
      throw const LibraryFailure('Sign in to your traveller account.');
    }
    try {
      final request = http.Request(method, Uri.parse('$base/api/account/$path'))
        ..headers.addAll({
          'Authorization': 'Bearer ${identity.token}',
          'Content-Type': 'application/json',
        });
      if (body != null) request.body = jsonEncode(body);
      final response = await http.Response.fromStream(
        await client.send(request),
      ).timeout(const Duration(seconds: 30));
      if (auth.generation != generation ||
          auth.session?.token != identity.token) {
        throw const LibraryFailure(
          'Your account changed. Open the library again.',
        );
      }
      if (response.statusCode == 401) {
        await auth.logout();
        throw const LibraryFailure('Your session expired. Sign in again.');
      }
      if (response.statusCode == 409) {
        throw const LibraryFailure(
          'A newer account version exists. Refresh before saving.',
          conflict: true,
        );
      }
      if (response.statusCode >= 400) {
        throw LibraryFailure(switch (response.statusCode) {
          403 => 'This account is not available for traveller storage.',
          404 => 'This saved trip is not available. Refresh your library.',
          422 => 'Check the trip or preference details and try again.',
          _ => 'Account storage is unavailable. Your device data is kept. Try again.',
        });
      }
      return Map<String, dynamic>.from(jsonDecode(response.body) as Map);
    } on LibraryFailure {
      rethrow;
    } catch (_) {
      throw const LibraryFailure(
        'Could not connect to account storage. Your device data is kept.',
      );
    }
  }

  void close() => client.close();
}
