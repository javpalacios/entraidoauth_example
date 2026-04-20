// =============================================================
// AuthProvider — OAuth2 State Management
// =============================================================
//
// Responsibilities:
//   • Configure the AzureAdV2Client (OAuth2 + PKCE)
//   • Execute the Authorization Code + PKCE flow
//   • Store the [AccessTokenResponse] (access_token, id_token, etc.)
//   • Decode JWT payloads for display purposes
//
// The provider notifies listeners when the auth state changes,
// allowing the UI to react (e.g., navigate to the home screen).
// =============================================================

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:oauth2_client/access_token_response.dart';
import 'package:oauth2_client/oauth2_client.dart';

/// ─────────────────────────────────────────────────────────────
/// Azure Entra ID Configuration Constants
/// ─────────────────────────────────────────────────────────────
/// Replace these with your actual Azure app registration values.

// The Client ID of the **APP** (public client) registration
String get _clientId => dotenv.env['CLIENT_ID'] ?? '';

// Your Azure AD tenant ID
String get _tenantId => dotenv.env['TENANT_ID'] ?? '';

// The redirect URI registered in Azure
// Web: requires http://localhost:2121/oauth2.html registered under "Single Page Application (SPA)"
// Mobile: requires org.iesluisvives.app://oauth2redirect registered under "Mobile & Desktop"
String get _redirectUri => kIsWeb 
    ? dotenv.env['WEB_REDIRECT_URI'] ?? ''
    : dotenv.env['MOBILE_REDIRECT_URI'] ?? '';

// The custom scheme portion (used by oauth2_client)
String get _customUriScheme => kIsWeb 
    ? '' 
    : dotenv.env['MOBILE_CUSTOM_SCHEME'] ?? '';

// Scopes:
//   • openid, profile  → standard OIDC scopes (gives us id_token)
//   • api scope         → dynamically loaded from .env
List<String> get _scopes => [
      'openid',
      'profile',
      dotenv.env['API_SCOPE'] ?? '',
    ];

class AuthProvider extends ChangeNotifier {
  // ── Internal state ──
  AccessTokenResponse? _tokenResponse;
  bool _isLoading = false;

  // ── Public getters ──

  /// The full token response from Entra ID (access_token, id_token, etc.)
  AccessTokenResponse? get tokenResponse => _tokenResponse;

  /// Whether there is a valid access token
  bool get isAuthenticated => _tokenResponse?.accessToken != null;

  /// Whether a login flow is currently in progress
  bool get isLoading => _isLoading;

  /// Decoded ID token claims (name, email, etc.)
  /// Returns an empty map if no id_token is present.
  Map<String, dynamic> get idTokenClaims {
    final idToken = _tokenResponse?.getRespField('id_token');
    if (idToken == null) return {};
    return _decodeJwtPayload(idToken);
  }

  /// Decoded access token claims (scp, aud, iat, etc.)
  /// Returns an empty map if no access_token is present.
  Map<String, dynamic> get accessTokenClaims {
    final accessToken = _tokenResponse?.accessToken;
    if (accessToken == null) return {};
    return _decodeJwtPayload(accessToken);
  }

  // ── Azure AD OAuth2 Client ──

  /// Creates an OAuth2Client configured for Azure AD v2.0 endpoints.
  OAuth2Client _createClient() {
    return OAuth2Client(
      // Azure AD v2.0 authorize endpoint
      authorizeUrl:
          'https://login.microsoftonline.com/$_tenantId/oauth2/v2.0/authorize',
      // Azure AD v2.0 token endpoint
      tokenUrl:
          'https://login.microsoftonline.com/$_tenantId/oauth2/v2.0/token',
      redirectUri: _redirectUri,
      customUriScheme: _customUriScheme,
    );
  }

  // ── Public Methods ──

  /// Initiates the OAuth2 Authorization Code + PKCE flow.
  ///
  /// This will:
  ///   1. Open the system browser with the Azure AD login page
  ///   2. User authenticates and consents
  ///   3. Browser redirects back to the app with an auth code
  ///   4. The library exchanges the code for tokens (with PKCE verifier)
  ///   5. We store the token response and notify listeners
  Future<void> login() async {
    _isLoading = true;
    notifyListeners();

    try {
      final client = _createClient();

      // Execute the Authorization Code flow with PKCE enabled.
      // oauth2_client handles:
      //   • Generating code_verifier and code_challenge
      //   • Opening the browser for user login
      //   • Capturing the redirect with the authorization code
      //   • Exchanging the code + verifier for tokens
      _tokenResponse = await client.getTokenWithAuthCodeFlow(
        clientId: _clientId,
        scopes: _scopes,
      );

      if (kDebugMode) {
        print('✅ Login successful');
        print('   Access Token: ${_tokenResponse?.accessToken?.substring(0, 20)}...');
      }
    } catch (e) {
      if (kDebugMode) {
        print('❌ Login failed: $e');
      }
      _tokenResponse = null;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Clears the stored tokens (logout).
  void logout() {
    _tokenResponse = null;
    notifyListeners();
  }

  // ── Private Helpers ──

  /// Decodes a JWT payload WITHOUT verifying the signature.
  ///
  /// ⚠️  This is for DISPLAY purposes only!
  /// The backend is responsible for actual token validation.
  ///
  /// JWT structure: header.payload.signature
  /// We only need the payload (index 1), which is base64url-encoded JSON.
  Map<String, dynamic> _decodeJwtPayload(String token) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return {};

      // Base64url decode the payload part
      // We need to normalize the base64 padding
      final payload = parts[1];
      final normalized = base64Url.normalize(payload);
      final decoded = utf8.decode(base64Url.decode(normalized));

      return json.decode(decoded) as Map<String, dynamic>;
    } catch (e) {
      if (kDebugMode) {
        print('⚠️ Failed to decode JWT: $e');
      }
      return {};
    }
  }
}
