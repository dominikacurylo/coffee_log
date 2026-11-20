import 'package:flutter/material.dart';
import 'screens/main_navigation.dart';
import 'theme.dart';

void main() {
  runApp(const CoffeeLogApp());
}
class CoffeeLogApp extends StatelessWidget {
  const CoffeeLogApp({super.key}); //Constructor

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CoffeeLog',
      theme: buildAppTheme(Brightness.light),
      darkTheme: buildAppTheme(Brightness.dark),
      themeMode: ThemeMode.system, // follows the phone's light/dark setting
      home: const MainNavigation(),
    );
  }
}
