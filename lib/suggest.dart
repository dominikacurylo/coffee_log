import 'brew_stats.dart';
import 'insights.dart';
import 'models/brew.dart';
import 'models/taste_rating.dart';

// "Next time" choices on the rating screen. Saved joined with ' · ' in TasteRating.nextTime.
// "Same" is not stored: no choice in a row means "keep it".
const grindNext = ['Grind finer', 'Grind coarser'];
const timeNext = ['Brew shorter', 'Brew longer'];
const strengthNext = ['Stronger', 'Weaker'];
const tempNext = ['Hotter', 'Cooler']; // filter only

// What to brew next with one coffee and method, worked out from the ratings.
class Suggestion {
  const Suggestion({required this.recipe, required this.headline, required this.reason, this.changes = const [], this.dialedIn = false});
  final Brew recipe; // ready to open in the brew form (keeps the source brew's id so its equipment comes along)
  final String headline; // e.g. "Dialed in", "Adjust from your last brew"
  final String reason; // why, in one line
  final List<String> changes; // e.g. "Grind 7.4 → 7.2 (finer)"
  final bool dialedIn;
}

String _n(double v) {
  final r = (v * 100).round() / 100;
  return r == r.roundToDouble() ? r.toInt().toString() : r.toString();
}

// One "click" on this user's grinder: the smallest gap between grind numbers they have used.
// Falls back to 0.1 for decimal settings and 1 for whole numbers.
double grindStep(Iterable<String> settings) {
  final values = {for (final s in settings) ?parseGrind(s)}.toList()..sort();
  double? step;
  for (var i = 1; i < values.length; i++) {
    final gap = values[i] - values[i - 1];
    if (gap > 0.001 && (step == null || gap < step)) step = gap;
  }
  if (step != null) return step;
  return settings.any((s) => s.contains('.') || s.contains(',')) ? 0.1 : 1;
}

// [brews] and [ratings] are everything; only brews of [bagIds] (a bag and its earlier bags)
// made with [method] count. Null when none of them is rated.
// [higherIsFiner] says which way "finer" moves the grind number for a brew: the brew's own grinder
// if it has a direction set, otherwise the app-wide setting. Default: lower number = finer.
Suggestion? suggestNext(List<int> bagIds, String method, List<Brew> brews, List<TasteRating> ratings,
    {bool Function(Brew brew)? higherIsFiner}) {
  final ratingOf = {for (final r in ratings) if (r.brewId != null) r.brewId!: r};
  final mine = brews.where((b) => bagIds.contains(b.beanId) && b.method == method).toList();
  final rated = mine.where((b) => ratingOf.containsKey(b.id)).toList()
    ..sort((a, b) {
      final byDate = (b.date ?? DateTime(2000)).compareTo(a.date ?? DateTime(2000));
      return byDate != 0 ? byDate : (b.id ?? 0).compareTo(a.id ?? 0);
    });
  if (rated.isEmpty) return null;
  int score(Brew b) => ratingOf[b.id]!.overallScore;
  final latest = rated.first;
  // Scores of a milk drink and a black coffee aren't comparable: compare with the same kind only.
  rated.removeWhere((b) => b.withMilk != latest.withMilk);
  final best = rated.reduce((a, b) => score(b) > score(a) ? b : a); // newest wins a tie (list is newest first)
  final notes = (ratingOf[latest.id]!.nextTime ?? '').split(' · ').map((s) => s.trim()).toSet();

  if (notes.any((n) => [...grindNext, ...timeNext, ...strengthNext, ...tempNext].contains(n))) {
    final changes = <String>[];
    final step = grindStep(mine.map((b) => b.grindSetting)) * ((higherIsFiner?.call(latest) ?? false) ? -1 : 1);
    final recipe = _adjust(latest, notes, step, changes);
    return Suggestion(
      recipe: recipe,
      headline: 'Adjust from your last brew',
      reason: 'Last brew scored ${score(latest)}. You noted: ${notes.where((n) => n.isNotEmpty).join(', ').toLowerCase()}.',
      changes: changes,
    );
  }
  if (score(best) < 50) {
    return Suggestion(
      recipe: best,
      headline: 'Keep experimenting',
      reason: 'Your best so far is ${score(best)}. When you rate, pick what to change next time.',
    );
  }
  if (score(latest) >= score(best) - 5) {
    // Good brews you'd keep as they are, at the same grind as this one.
    final keepers = rated.where((b) {
      final note = ratingOf[b.id]!.nextTime ?? '';
      return score(b) >= 75 && !grindNext.any(note.contains) && parseGrind(b.grindSetting) == parseGrind(latest.grindSetting);
    }).length;
    final dialed = keepers >= 2;
    return Suggestion(
      recipe: latest,
      headline: dialed ? 'Dialed in' : 'Repeat your last brew',
      reason: dialed
          ? '$keepers brews scored 75+ at grind ${latest.grindSetting} and you would keep them.'
          : 'Last brew scored ${score(latest)} and you would keep it.',
      dialedIn: dialed,
    );
  }
  return Suggestion(
    recipe: best,
    headline: 'Back to your best',
    reason: 'Your best scored ${score(best)}; the last one ${score(latest)}.',
  );
}

// Applies the noted changes to [b]. Amounts that were never entered are left out and only described.
// [step] is one grind click in the "coarser" direction (negative when higher numbers are finer).
Brew _adjust(Brew b, Set<String> notes, double step, List<String> changes) {
  var grind = b.grindSetting;
  final g = parseGrind(grind);
  for (final (name, sign) in [('Grind finer', -1), ('Grind coarser', 1)]) {
    if (!notes.contains(name)) continue;
    final word = sign < 0 ? 'finer' : 'coarser';
    if (g == null) {
      changes.add('Grind a little $word');
    } else {
      grind = _n((g + sign * step).clamp(0, 9999).toDouble());
      changes.add('Grind ${b.grindSetting} → $grind ($word)');
    }
  }

  var time = b.brewTimeSeconds;
  final timeStep = switch (b.method) { 'Espresso' => 3, 'Cold Brew' => 3600, _ => 15 };
  for (final (name, sign) in [('Brew shorter', -1), ('Brew longer', 1)]) {
    if (!notes.contains(name)) continue;
    if (time == null) {
      changes.add('${sign < 0 ? 'Shorter' : 'Longer'} brew time');
    } else {
      final next = (time + sign * timeStep).clamp(1, 1 << 30);
      String fmt(int s) => b.method == 'Cold Brew' ? '${_n(s / 3600)} h' : formatBrewTime(s);
      changes.add('Time ${fmt(time)} → ${fmt(next)}');
      time = next;
    }
  }

  // Strength: espresso changes the drink weight, filter and cold brew the dose.
  var coffee = b.coffeeGrams, yieldG = b.yieldGrams;
  for (final (name, sign) in [('Stronger', 1), ('Weaker', -1)]) {
    if (!notes.contains(name)) continue;
    final word = sign > 0 ? 'stronger' : 'weaker';
    if (b.method == 'Espresso' && yieldG != null) {
      final step = (yieldG * 0.05).roundToDouble().clamp(1, 10).toDouble();
      final next = (yieldG - sign * step).clamp(1, 9999).toDouble();
      changes.add('Drink ${_n(yieldG)} → ${_n(next)} g ($word)');
      yieldG = next;
    } else if (b.method != 'Espresso' && coffee != null) {
      final step = ((coffee * 0.05 * 2).round() / 2).clamp(0.5, 20).toDouble();
      final next = (coffee + sign * step).clamp(0.5, 9999).toDouble();
      changes.add('Coffee ${_n(coffee)} → ${_n(next)} g ($word)');
      coffee = next;
    } else {
      changes.add('A little $word');
    }
  }

  var temp = b.waterTemp;
  for (final (name, sign) in [('Hotter', 1), ('Cooler', -1)]) {
    if (!notes.contains(name) || b.method != 'Filter') continue;
    if (temp == null) {
      changes.add(sign > 0 ? 'Hotter water' : 'Cooler water');
    } else {
      final next = (temp + sign * 2).clamp(70, 100).toDouble();
      changes.add('Water ${_n(temp)} → ${_n(next)} °C');
      temp = next;
    }
  }

  return Brew(
    id: b.id,
    method: b.method,
    beanId: b.beanId,
    grindSetting: grind,
    coffeeGrams: coffee,
    waterGrams: b.waterGrams,
    yieldGrams: yieldG,
    waterTemp: temp,
    waterType: b.waterType,
    brewTimeSeconds: time,
    notes: b.notes,
    withMilk: b.withMilk,
  );
}

// Methods used with these bags, the most recent first.
List<String> methodsOf(List<int> bagIds, List<Brew> brews) {
  final mine = brews.where((b) => bagIds.contains(b.beanId)).toList()
    ..sort((a, b) => (b.date ?? DateTime(2000)).compareTo(a.date ?? DateTime(2000)));
  return {for (final b in mine) b.method}.toList();
}

// "Grind 7.2 · 18 g → 40 g · 0:28 · 93 °C": the whole recipe on one line.
String recipeLine(Brew b) => [
      if (b.grindSetting.isNotEmpty) 'grind ${b.grindSetting}',
      brewSpec(b),
      if (b.brewTimeSeconds != null)
        b.method == 'Cold Brew' ? '${_n(b.brewTimeSeconds! / 3600)} h' : formatBrewTime(b.brewTimeSeconds!),
      if (b.waterTemp != null) '${_n(b.waterTemp!)} °C',
    ].join(' · ');
