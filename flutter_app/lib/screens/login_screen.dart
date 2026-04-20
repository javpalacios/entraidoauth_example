// =============================================================
// LoginScreen — Entry Point UI
// =============================================================
//
// A clean Material 3 login screen with:
//   • App branding (icon + title)
//   • A "Login with Entra ID" button
//   • Loading indicator during the OAuth2 flow
//   • Auto-navigation to HomeScreen on successful login
// =============================================================

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';

class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final theme = Theme.of(context);

    // ── Auto-navigate to home when authenticated ──
    // Using addPostFrameCallback to avoid calling Navigator during build
    if (auth.isAuthenticated) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Navigator.of(context).pushReplacementNamed('/home');
      });
    }

    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // ── App Icon ──
              Icon(
                Icons.lock_outline_rounded,
                size: 80,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(height: 24),

              // ── Title ──
              Text(
                'Entra ID OAuth2 PoC',
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.onSurface,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),

              // ── Subtitle ──
              Text(
                'Authorization Code Flow with PKCE',
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 48),

              // ── Login Button or Loading Indicator ──
              if (auth.isLoading)
                const CircularProgressIndicator()
              else
                FilledButton.icon(
                  onPressed: () => auth.login(),
                  icon: const Icon(Icons.login_rounded),
                  label: const Text('Login with Entra ID'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(280, 56),
                    textStyle: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              const SizedBox(height: 24),

              // ── Info Text ──
              Text(
                'This will open the browser for authentication',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.outline,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
