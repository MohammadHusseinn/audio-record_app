import 'package:audiorecordapp/widgets/audiorecord.dart';
import 'package:audiorecordapp/widgets/pages/recordings_list_page.dart';
import 'package:audiorecordapp/widgets/pages/settings_page.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();

  // Global key to access state from anywhere
  // ignore: library_private_types_in_public_api
  static _MyAppState? of(BuildContext context) =>
      context.findAncestorStateOfType<_MyAppState>();
}

class _MyAppState extends State<MyApp> {
  bool _isDarkMode = true;
  String _currentLanguage = 'en';

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _isDarkMode = prefs.getBool('isDarkMode') ?? true;
      _currentLanguage = prefs.getString('language') ?? 'en';
    });
  }

  // Method to change theme
  void changeTheme(bool isDark) {
    setState(() {
      _isDarkMode = isDark;
    });
  }

  // Method to change language
  void changeLanguage(String lang) {
    setState(() {
      _currentLanguage = lang;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.blue,
          brightness: _isDarkMode ? Brightness.dark : Brightness.light,
        ),
      ),
      home: Audiorecord(language: _currentLanguage),
      routes: {
        '/recordings': (context) => RecordingsListPage(language: _currentLanguage),
        '/settings': (context) => SettingsPage(
              isDarkMode: _isDarkMode,
              currentLanguage: _currentLanguage,
              onThemeChanged: changeTheme,
              onLanguageChanged: changeLanguage,
            ),
      },
    );
  }
}