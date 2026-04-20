// =============================================================
// Entra ID OAuth2 PoC — Flutter App Entry Point
// =============================================================
//
// This is the root of the Flutter application. It wires up:
//   1. [AuthProvider]       — manages OAuth2 login/logout state
//   2. [ServerDataProvider] — fetches protected data from the API
//
// Both providers are registered via the `provider` package so
// that any widget in the tree can access them with
// `context.read<T>()` or `context.watch<T>()`.
// =============================================================

import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:provider/provider.dart';

import 'providers/auth_provider.dart';
import 'providers/server_data_provider.dart';
import 'screens/login_screen.dart';
import 'screens/home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await dotenv.load(fileName: ".env");
  
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      // ── Register providers at the top of the widget tree ──
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => ServerDataProvider()),
      ],
      child: MaterialApp(
        title: 'Entra ID OAuth2 PoC',
        debugShowCheckedModeBanner: false,

        // ── Material 3 Theme ──
        theme: ThemeData(
          colorSchemeSeed: const Color(0xFF0078D4), // Microsoft Blue
          useMaterial3: true,
          brightness: Brightness.light,
        ),
        darkTheme: ThemeData(
          colorSchemeSeed: const Color(0xFF0078D4),
          useMaterial3: true,
          brightness: Brightness.dark,
        ),

        // ── Named Routes ──
        initialRoute: '/login',
        routes: {
          '/login': (_) => const LoginScreen(),
          '/home': (_) => const HomeScreen(),
        },
      ),
    );
  }
}
