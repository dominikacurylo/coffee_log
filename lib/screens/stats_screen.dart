import 'package:flutter/material.dart';

class StatsScreen extends StatelessWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Color(0xFFF9F9F9),
      body: Center(
        child: Text('Statystyki pojawią się tutaj!', style: TextStyle(fontSize: 18, color: Colors.grey)),
      ),
    );
  }
}