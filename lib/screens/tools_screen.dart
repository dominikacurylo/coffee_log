import 'package:flutter/material.dart';

class ToolsScreen extends StatelessWidget {
  const ToolsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Color(0xFFF9F9F9),
      body: Center(
        child: Text('Brew tools will appear here!', style: TextStyle(fontSize: 18, color: Colors.grey)),
      ),
    );
  }
}
