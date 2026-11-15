import 'package:flutter/material.dart';
import 'screens/main_navigation.dart';

void main() {
  runApp(const CoffeeLogApp());
}
class CoffeeLogApp extends StatelessWidget {
  const CoffeeLogApp({super.key}); //Constructor

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CoffeeLog',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.brown),
        useMaterial3: true,
      ),
      home: const MainNavigation(),
    );
  }
}