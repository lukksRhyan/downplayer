import 'package:flutter/material.dart';
import 'screens/main_screen.dart';

void main() {
  runApp(const TreblPlayerApp());
}

class TreblPlayerApp extends StatelessWidget {
  const TreblPlayerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Trebl Player Clone',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: Colors.blueAccent, // Cor clássica do Phonograph/Trebl
        brightness: Brightness.light,
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: Colors.blueAccent,
        brightness: Brightness.dark,
      ),
      themeMode: ThemeMode.system,
      home: const MainScreen(),
    );
  }
}