// =============================================================
// HomeScreen — Post-Login Dashboard
// =============================================================
//
// Displays three Material Cards after successful authentication:
//
//   Card 1 — Client Data:
//     User info extracted from the id_token (name, email).
//
//   Card 2 — Server Data:
//     JSON response from the FastAPI /server-info endpoint.
//
//   Card 3 — JWT Decoded:
//     Raw claims from the access_token payload (scp, aud, iat, etc.)
//
// Also provides a logout button that clears state and returns
// to the login screen.
// =============================================================

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../providers/server_data_provider.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  @override
  void initState() {
    super.initState();

    // ── Fetch server data as soon as we land on this screen ──
    // We use addPostFrameCallback to safely access providers after build
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final auth = context.read<AuthProvider>();
      final serverData = context.read<ServerDataProvider>();

      // Only fetch if we have a valid access token
      if (auth.tokenResponse?.accessToken != null) {
        serverData.fetchServerInfo(auth.tokenResponse!.accessToken!);
        serverData.fetchGraphProfile(auth.tokenResponse!.accessToken!);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final serverData = context.watch<ServerDataProvider>();
    final theme = Theme.of(context);

    return Scaffold(
      // ── App Bar with Logout ──
      appBar: AppBar(
        title: const Text('OAuth2 Dashboard'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout_rounded),
            tooltip: 'Logout',
            onPressed: () {
              // Clear all state and go back to login
              auth.logout();
              serverData.clear();
              Navigator.of(context).pushReplacementNamed('/login');
            },
          ),
        ],
      ),

      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ═══════════════════════════════════════════════
            // CARD 1 — Client Data (from id_token)
            // ═══════════════════════════════════════════════
            _buildSectionCard(
              theme: theme,
              icon: Icons.person_rounded,
              title: 'Client Data (ID Token)',
              subtitle: 'User information from the id_token claims',
              child: _buildIdTokenContent(auth, theme),
            ),
            const SizedBox(height: 16),

            // ═══════════════════════════════════════════════
            // CARD 2 — Server Data (from /server-info)
            // ═══════════════════════════════════════════════
            _buildSectionCard(
              theme: theme,
              icon: Icons.dns_rounded,
              title: 'Server Data',
              subtitle: 'Response from FastAPI /server-info endpoint',
              child: _buildServerDataContent(serverData, theme),
            ),
            const SizedBox(height: 16),

            // ═══════════════════════════════════════════════
            // CARD 3 — JWT Decoded (access_token payload)
            // ═══════════════════════════════════════════════
            _buildSectionCard(
              theme: theme,
              icon: Icons.code_rounded,
              title: 'JWT Decoded (Access Token)',
              subtitle: 'Raw claims from the access_token payload',
              child: _buildJwtContent(auth, theme),
            ),
            const SizedBox(height: 16),

            // ═══════════════════════════════════════════════
            // CARD 4 — Microsoft Graph Profile
            // ═══════════════════════════════════════════════
            _buildSectionCard(
              theme: theme,
              icon: Icons.account_circle_rounded,
              title: 'Microsoft Graph (OBO)',
              subtitle: 'Profile & Photo fetched securely via Backend OBO',
              child: _buildGraphContent(serverData, theme),
            ),
          ],
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────
  // Section Card Builder
  // ─────────────────────────────────────────────────────────────
  /// Creates a consistent Material Card layout for each section.
  Widget _buildSectionCard({
    required ThemeData theme,
    required IconData icon,
    required String title,
    required String subtitle,
    required Widget child,
  }) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Card Header ──
            Row(
              children: [
                Icon(icon, color: theme.colorScheme.primary, size: 28),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        subtitle,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const Divider(height: 24),
            // ── Card Content ──
            child,
          ],
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────
  // Card 1: ID Token Content
  // ─────────────────────────────────────────────────────────────
  Widget _buildIdTokenContent(AuthProvider auth, ThemeData theme) {
    final claims = auth.idTokenClaims;

    if (claims.isEmpty) {
      return Text(
        'No ID token claims available',
        style: TextStyle(color: theme.colorScheme.error),
      );
    }

    // Extract commonly available user fields from the id_token
    return Column(
      children: [
        _buildClaimRow(
          theme,
          label: 'Name',
          value: claims['name']?.toString() ?? 'N/A',
          icon: Icons.badge_rounded,
        ),
        _buildClaimRow(
          theme,
          label: 'Preferred Username',
          value: claims['preferred_username']?.toString() ?? 'N/A',
          icon: Icons.email_rounded,
        ),
        _buildClaimRow(
          theme,
          label: 'Object ID (oid)',
          value: claims['oid']?.toString() ?? 'N/A',
          icon: Icons.fingerprint_rounded,
        ),
        _buildClaimRow(
          theme,
          label: 'Tenant ID (tid)',
          value: claims['tid']?.toString() ?? 'N/A',
          icon: Icons.apartment_rounded,
        ),
        if (claims.containsKey('groups'))
          _buildClaimRow(
            theme,
            label: 'Groups',
            value: (claims['groups'] as List<dynamic>).join(', '),
            icon: Icons.group_rounded,
          ),
      ],
    );
  }

  // ─────────────────────────────────────────────────────────────
  // Card 2: Server Data Content
  // ─────────────────────────────────────────────────────────────
  Widget _buildServerDataContent(
    ServerDataProvider serverData,
    ThemeData theme,
  ) {
    // Loading state
    if (serverData.isLoading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: CircularProgressIndicator(),
        ),
      );
    }

    // Error state
    if (serverData.error != null) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: theme.colorScheme.errorContainer,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            Icon(Icons.error_outline, color: theme.colorScheme.error),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                serverData.error!,
                style: TextStyle(color: theme.colorScheme.onErrorContainer),
              ),
            ),
          ],
        ),
      );
    }

    // Success — display JSON response
    if (serverData.serverData != null) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(8),
        ),
        child: SelectableText(
          // Pretty-print the JSON for readability
          const JsonEncoder.withIndent('  ').convert(serverData.serverData),
          style: TextStyle(
            fontFamily: 'monospace',
            fontSize: 13,
            color: theme.colorScheme.onSurface,
          ),
        ),
      );
    }

    return const Text('No server data fetched yet');
  }

  // ─────────────────────────────────────────────────────────────
  // Card 3: JWT Decoded Content
  // ─────────────────────────────────────────────────────────────
  Widget _buildJwtContent(AuthProvider auth, ThemeData theme) {
    final claims = auth.accessTokenClaims;

    if (claims.isEmpty) {
      return Text(
        'No access token claims available',
        style: TextStyle(color: theme.colorScheme.error),
      );
    }

    // Show key claims individually, then the full raw payload
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── Highlighted claims ──
        _buildClaimRow(
          theme,
          label: 'Scopes (scp)',
          value: claims['scp']?.toString() ?? 'N/A',
          icon: Icons.security_rounded,
        ),
        _buildClaimRow(
          theme,
          label: 'Audience (aud)',
          value: claims['aud']?.toString() ?? 'N/A',
          icon: Icons.track_changes_rounded,
        ),
        _buildClaimRow(
          theme,
          label: 'Issued At (iat)',
          value: _formatTimestamp(claims['iat']),
          icon: Icons.schedule_rounded,
        ),
        _buildClaimRow(
          theme,
          label: 'Expires (exp)',
          value: _formatTimestamp(claims['exp']),
          icon: Icons.timer_off_rounded,
        ),

        const SizedBox(height: 12),

        // ── Full raw payload ──
        Text(
          'Full Payload:',
          style: theme.textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(8),
          ),
          child: SelectableText(
            const JsonEncoder.withIndent('  ').convert(claims),
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 12,
              color: theme.colorScheme.onSurface,
            ),
          ),
        ),
      ],
    );
  }

  // ─────────────────────────────────────────────────────────────
  // Card 4: Microsoft Graph Content
  // ─────────────────────────────────────────────────────────────
  Widget _buildGraphContent(ServerDataProvider serverData, ThemeData theme) {
    if (serverData.isGraphLoading) {
      return const Center(
        child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator()),
      );
    }
    
    if (serverData.graphError != null) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: theme.colorScheme.errorContainer, borderRadius: BorderRadius.circular(8)),
        child: Row(
          children: [
            Icon(Icons.error_outline, color: theme.colorScheme.error),
            const SizedBox(width: 8),
            Expanded(child: Text(serverData.graphError!, style: TextStyle(color: theme.colorScheme.onErrorContainer))),
          ],
        ),
      );
    }
    
    final data = serverData.graphData;
    if (data != null) {
      final profile = data['profile'] ?? {};
      final photoB64 = data['photo_base64'];

      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Render the Base64 Photo if it exists
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: theme.colorScheme.surfaceContainerHighest,
            ),
            clipBehavior: Clip.antiAlias,
            child: photoB64 != null
                ? Image.memory(base64Decode(photoB64), fit: BoxFit.cover, gaplessPlayback: true)
                : Icon(Icons.person, size: 40, color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(width: 16),
          // Render extra profile attributes
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildClaimRow(theme, label: 'Display Name', value: profile['displayName']?.toString() ?? 'N/A', icon: Icons.badge_rounded),
                _buildClaimRow(theme, label: 'Job Title', value: profile['jobTitle']?.toString() ?? 'N/A', icon: Icons.work_rounded),
                _buildClaimRow(theme, label: 'Email', value: profile['mail']?.toString() ?? profile['userPrincipalName']?.toString() ?? 'N/A', icon: Icons.email_rounded),
                _buildClaimRow(theme, label: 'Graph ID', value: profile['id']?.toString() ?? 'N/A', icon: Icons.fingerprint_rounded),
              ],
            ),
          ),
        ],
      );
    }
    
    return const Text('No Graph data fetched yet');
  }

  // ─────────────────────────────────────────────────────────────
  // Helpers
  // ─────────────────────────────────────────────────────────────

  /// Builds a single claim row with icon, label, and value.
  Widget _buildClaimRow(
    ThemeData theme, {
    required String label,
    required String value,
    required IconData icon,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: theme.colorScheme.primary),
          const SizedBox(width: 8),
          SizedBox(
            width: 140,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: SelectableText(
              value,
              style: theme.textTheme.bodySmall?.copyWith(
                fontFamily: 'monospace',
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Converts a Unix timestamp to a human-readable date string.
  String _formatTimestamp(dynamic timestamp) {
    if (timestamp == null) return 'N/A';
    try {
      final date = DateTime.fromMillisecondsSinceEpoch(
        (timestamp as int) * 1000,
      );
      return '${date.toLocal()} ($timestamp)';
    } catch (_) {
      return timestamp.toString();
    }
  }
}
