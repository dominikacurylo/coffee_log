import 'package:flutter/material.dart';
import '../brew_stats.dart';
import '../theme.dart';

// The "best recipe" lines used on Pantry and on the bean page.
class BestRecipe extends StatelessWidget {
  const BestRecipe({super.key, required this.stats, this.title = 'BEST RECIPE'});

  final BeanStats stats;
  final String title; // e.g. 'BEST FROM EARLIER BAGS'

  @override
  Widget build(BuildContext context) {
    final c = context.pantry;
    final best = stats.best;
    if (best == null) {
      return Text(
        stats.brewCount == 0
            ? 'No brews from this bag yet.'
            : '${stats.brewCount} ${stats.brewCount == 1 ? 'brew' : 'brews'}, none rated yet. Rate one to see your best recipe here.',
        style: TextStyle(color: c.muted, fontSize: 13),
      );
    }
    final extras = [
      if (best.grindSetting.isNotEmpty) 'grind ${best.grindSetting}',
      if (best.waterTemp != null) '${best.waterTemp!.round()} °C',
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('$title · ${stats.bestScore}/100',
            style: TextStyle(color: c.accent, fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 0.6)),
        const SizedBox(height: 2),
        Text('${brewTitle(best)} · ${brewSpec(best)}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
        if (extras.isNotEmpty) Text(extras.join(' · '), style: TextStyle(color: c.muted, fontSize: 12)),
      ],
    );
  }
}
