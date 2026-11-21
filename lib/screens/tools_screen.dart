import 'package:flutter/material.dart';
import '../theme.dart';

class ToolsScreen extends StatelessWidget {
  const ToolsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text('Brew tools will appear here!', style: TextStyle(fontSize: 18, color: context.pantry.muted)),
    );
  }
}
