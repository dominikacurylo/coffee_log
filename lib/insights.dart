import 'brew_stats.dart';
import 'models/brew.dart';
import 'models/taste_rating.dart';

// A brew together with its overall score (0-100).
class Rated {
  const Rated(this.brew, this.score);
  final Brew brew;
  final int score;
}

// Rated brews of one kind only: black coffee and milk drinks are never compared.
List<Rated> ratedBrews(List<Brew> brews, List<TasteRating> ratings, {required bool milk}) {
  final scoreOf = {for (final r in ratings) if (r.brewId != null) r.brewId!: r.overallScore};
  return [
    for (final b in brews)
      if ((b.withMilk == 1) == milk && scoreOf.containsKey(b.id)) Rated(b, scoreOf[b.id]!),
  ];
}

class GroupScore {
  const GroupScore(this.label, this.avg, this.count);
  final String label;
  final double avg;
  final int count;
}

// Average score per group (bean, origin, process...), best first. Brews without a group are skipped.
List<GroupScore> groupScores(List<Rated> rated, String? Function(Brew b) groupOf) {
  final scores = <String, List<int>>{};
  for (final r in rated) {
    final key = groupOf(r.brew)?.trim();
    if (key == null || key.isEmpty) continue;
    scores.putIfAbsent(key, () => []).add(r.score);
  }
  final list = [
    for (final e in scores.entries) GroupScore(e.key, e.value.reduce((a, b) => a + b) / e.value.length, e.value.length),
  ];
  list.sort((a, b) => b.avg != a.avg ? b.avg.compareTo(a.avg) : b.count.compareTo(a.count));
  return list;
}

// First number in a grind setting: "7.4" -> 7.4, "14 clicks" -> 14, "fine" -> null.
double? parseGrind(String setting) {
  final m = RegExp(r'\d+(?:[.,]\d+)?').firstMatch(setting);
  final v = m == null ? null : double.parse(m.group(0)!.replaceAll(',', '.'));
  return v != null && v.isFinite ? v : null;
}

class Change {
  const Change(this.before, this.after, this.diffs);
  final Rated before, after;
  final List<String> diffs; // e.g. ["Grind 7 → 7.4", "Coffee 18 → 18.5 g"]
  int get delta => after.score - before.score;
}

String _n(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toString();

// What changed between the two latest rated brews (of one bean and kind), and what it did to the score.
Change? lastChange(List<Rated> ratedOfBean) {
  if (ratedOfBean.length < 2) return null;
  final sorted = [...ratedOfBean]..sort((a, b) => (b.brew.date ?? DateTime(2000)).compareTo(a.brew.date ?? DateTime(2000)));
  final after = sorted[0], before = sorted[1];
  final a = after.brew, b = before.brew;
  double? out(Brew x) => x.method == 'Espresso' ? x.yieldGrams : x.waterGrams;
  final diffs = <String>[
    if (a.method != b.method) '${b.method} → ${a.method}',
    if (a.grindSetting.trim() != b.grindSetting.trim()) 'Grind ${b.grindSetting} → ${a.grindSetting}',
    if (a.coffeeGrams != b.coffeeGrams && a.coffeeGrams != null && b.coffeeGrams != null)
      'Coffee ${_n(b.coffeeGrams!)} → ${_n(a.coffeeGrams!)} g',
    if (out(a) != out(b) && out(a) != null && out(b) != null) '${a.method == 'Espresso' ? 'Drink' : 'Water'} ${_n(out(b)!)} → ${_n(out(a)!)} g',
    if (a.brewTimeSeconds != b.brewTimeSeconds && a.brewTimeSeconds != null && b.brewTimeSeconds != null && a.method != 'Cold Brew')
      'Time ${formatBrewTime(b.brewTimeSeconds!)} → ${formatBrewTime(a.brewTimeSeconds!)}',
  ];
  return Change(before, after, diffs);
}
