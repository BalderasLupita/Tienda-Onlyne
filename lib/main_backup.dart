import 'package:flutter/material.dart';

import 'login_page.dart';
import 'sqlhelper.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SQLHelper.db();
  runApp(const MiTienditaApp());
}

class MiTienditaApp extends StatefulWidget {
  const MiTienditaApp({super.key});

  @override
  State<MiTienditaApp> createState() => _MiTienditaAppState();
}

class _MiTienditaAppState extends State<MiTienditaApp> {
  ThemeMode _themeMode = ThemeMode.light;

  void _toggleTheme() {
    setState(() {
      _themeMode = _themeMode == ThemeMode.light
          ? ThemeMode.dark
          : ThemeMode.light;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Mi Tiendita Online',
      themeMode: _themeMode,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: Colors.indigo,
        brightness: Brightness.light,
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: Colors.indigo,
        brightness: Brightness.dark,
      ),
      home: LoginPage(onToggleTheme: _toggleTheme),
    );
  }
}

// Alias para que widget_test.dart reconozca MyApp
typedef MyApp = MiTienditaApp;