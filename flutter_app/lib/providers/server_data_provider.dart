// =============================================================
// ServerDataProvider — Protected API Data Fetching
// =============================================================
//
// Responsibilities:
//   • Call the FastAPI backend's GET /server-info endpoint
//   • Attach the Bearer token from the auth flow
//   • Store the response for UI display
//   • Handle loading and error states
//
// Usage:
//   context.read<ServerDataProvider>().fetchServerInfo(accessToken);
// =============================================================

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// ─────────────────────────────────────────────────────────────
/// Backend URL Configuration
/// ─────────────────────────────────────────────────────────────
/// For Web, points directly to http://localhost:1212
/// For Android emulator, 10.0.2.2 maps to host machine's localhost at port 1212
const String _baseUrl = kIsWeb ? 'http://localhost:1212' : 'http://10.0.2.2:1212';

class ServerDataProvider extends ChangeNotifier {
  // ── Internal state ──
  Map<String, dynamic>? _serverData;
  bool _isLoading = false;
  String? _error;

  Map<String, dynamic>? _graphData;
  bool _isGraphLoading = false;
  String? _graphError;

  // ── Public getters ──

  /// The JSON response from /server-info
  Map<String, dynamic>? get serverData => _serverData;

  /// Whether a request is currently in flight
  bool get isLoading => _isLoading;

  /// Error message if the last request failed
  String? get error => _error;

  /// The JSON response from /graph-profile
  Map<String, dynamic>? get graphData => _graphData;
  bool get isGraphLoading => _isGraphLoading;
  String? get graphError => _graphError;

  // ── Public Methods ──

  /// Fetches data from the protected /server-info endpoint.
  ///
  /// [accessToken] — the Bearer token obtained from the OAuth2 flow.
  /// This token is sent in the Authorization header so the backend
  /// can validate it against Entra ID.
  Future<void> fetchServerInfo(String accessToken) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final response = await http.get(
        Uri.parse('$_baseUrl/server-info'),
        headers: {
          // Attach the access token as a Bearer token
          'Authorization': 'Bearer $accessToken',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        // Parse the JSON response
        _serverData = json.decode(response.body) as Map<String, dynamic>;

        if (kDebugMode) {
          print('✅ Server data fetched successfully');
        }
      } else {
        // Handle non-200 responses
        _error = 'Server returned ${response.statusCode}: ${response.body}';

        if (kDebugMode) {
          print('❌ Server error: $_error');
        }
      }
    } catch (e) {
      // Handle network errors (no connection, timeout, etc.)
      _error = 'Network error: $e';

      if (kDebugMode) {
        print('❌ Network error: $e');
      }
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Fetches data from the protected /graph-profile endpoint.
  Future<void> fetchGraphProfile(String accessToken) async {
    _isGraphLoading = true;
    _graphError = null;
    notifyListeners();

    try {
      final response = await http.get(
        Uri.parse('$_baseUrl/graph-profile'),
        headers: {
          'Authorization': 'Bearer $accessToken',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        _graphData = json.decode(response.body) as Map<String, dynamic>;
        if (kDebugMode) print('✅ Graph data fetched successfully');
      } else {
        _graphError = 'Graph API returned ${response.statusCode}: ${response.body}';
        if (kDebugMode) print('❌ Graph API error: $_graphError');
      }
    } catch (e) {
      _graphError = 'Graph Network error: $e';
      if (kDebugMode) print('❌ Graph Network error: $e');
    } finally {
      _isGraphLoading = false;
      notifyListeners();
    }
  }

  /// Resets the server data (e.g., on logout)
  void clear() {
    _serverData = null;
    _error = null;
    _graphData = null;
    _graphError = null;
    notifyListeners();
  }
}
