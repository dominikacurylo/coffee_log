import 'package:flutter/material.dart';
import '../theme.dart';

class StatsScreen extends StatelessWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text('Insights will appear here!', style: TextStyle(fontSize: 18, color: context.pantry.muted)),
    );
  }
}
