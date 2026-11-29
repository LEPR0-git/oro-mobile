import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'services/api_service.dart';
import 'models/utilisateur.dart';

void main() => runApp(const OroApp());

class OroApp extends StatefulWidget {
  const OroApp({super.key});

  @override
  State<OroApp> createState() => _OroAppState();
}

class _OroAppState extends State<OroApp> {
  final _client = http.Client();
  late final _api = ApiService(client: _client);
  Utilisateur? _utilisateur;

  @override
  void dispose() {
    _client.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final utilisateur = _utilisateur;
    return MaterialApp(
      title: 'ORO',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF27634D)),
        scaffoldBackgroundColor: const Color(0xFFF5F7F3),
        inputDecorationTheme: const InputDecorationTheme(
          border: OutlineInputBorder(),
        ),
      ),
      home: utilisateur == null
          ? LoginScreen(
              api: _api,
              onConnexion: (user) => setState(() => _utilisateur = user),
            )
          : HomeScreen(
              api: _api,
              utilisateur: utilisateur,
              onDeconnexion: () => setState(() => _utilisateur = null),
            ),
    );
  }
}
