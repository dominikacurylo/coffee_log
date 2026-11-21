import 'package:flutter/material.dart';
import '../brew_stats.dart';
import '../screens/add_brew_screen.dart';
import '../suggest.dart';
import '../theme.dart';

// The brew form filled in with a suggestion, logged to [bagId] (the bag on the shelf).
Widget brewFromSuggestion(Suggestion s, int bagId) => AddBrewScreen(
      existingBrew: s.recipe,
      isRepeat: true,
      beanId: bagId,
      tip: s.changes.isEmpty ? '${s.headline}. ${s.reason}' : 'Suggested: ${s.changes.join(' · ')}',
    );

// "What to brew next" for one coffee and method: the recipe, what changed and why, and a button.
class NextBrewCard extends StatelessWidget {
  const NextBrewCard({super.key, required this.suggestion, required this.onBrew, this.title});

  final Suggestion suggestion;
  final VoidCallback onBrew;
  final String? title; // e.g. the bean's name in Insights; defaults to "Next filter"

  @override
  Widget build(BuildContext context) {
    final c = context.pantry;
    final s = suggestion;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
      decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(s.dialedIn ? Icons.verified_outlined : Icons.tune, color: c.accent, size: 16),
            const SizedBox(width: 6),
            Expanded(
              child: Text((title ?? 'Next ${s.recipe.method.toLowerCase()}').toUpperCase(),
                  style: TextStyle(color: c.accent, fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 0.6)),
            ),
          ]),
          const SizedBox(height: 4),
          Text(s.headline, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          Text('${brewTitle(s.recipe)} · ${recipeLine(s.recipe)}', style: const TextStyle(fontSize: 13)),
          for (final ch in s.changes) Text('→ $ch', style: TextStyle(color: c.accent, fontSize: 12.5, fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          Text(s.reason, style: TextStyle(color: c.muted, fontSize: 12)),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(onPressed: onBrew, icon: const Icon(Icons.local_cafe_outlined, size: 18), label: const Text('Brew this')),
          ),
        ],
      ),
    );
  }
}
