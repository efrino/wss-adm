import 'package:flutter/material.dart';
import 'pages/home_page.dart';
import 'pages/profile_page.dart';
import 'pages/scan_in_page.dart';
import 'pages/history_page.dart';

class WssApp extends StatelessWidget {
  const WssApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'WSS Inventory',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.blue,
          brightness: Brightness.light,
        ),
        useMaterial3: true,
        appBarTheme: AppBarTheme(
          backgroundColor: Colors.blue.shade700,
          foregroundColor: Colors.white,
          centerTitle: true,
        ),
      ),
      initialRoute: '/home',
      routes: {
        '/home': (context) => const HomePage(),
        '/profile': (context) => const ProfilePage(),
        '/scan-in': (context) => const ScanInPage(),
        '/history': (context) => const HistoryPage(),
      },
    );
  }
}
