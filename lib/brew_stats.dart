import 'models/brew.dart';
import 'models/taste_rating.dart';

String _n(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toString();

// "15 g / 250 g" for filter and cold brew, "18 g → 36 g" for espresso.
String brewSpec(Brew b) {
  final out = b.method == 'Espresso' ? b.yieldGrams : b.waterGrams;
  if (b.coffeeGrams == null && out == null) return 'No amounts';
  final coffee = b.coffeeGrams == null ? '? g' : '${_n(b.coffeeGrams!)} g';
  if (out == null) return coffee;
  return b.method == 'Espresso' ? '$coffee → ${_n(out)} g' : '$coffee / ${_n(out)} g';
}

// "Espresso + milk" for milk drinks, so they never look like a black espresso.
String brewTitle(Brew b) => b.withMilk == 1 ? '${b.method} + milk' : b.method;

// Reads "2:45" or "165" (seconds). Null for empty or unreadable text.
int? parseBrewTime(String text) {
  final t = text.trim();
  if (t.isEmpty) return null;
  final parts = t.split(':');
  if (parts.length == 1) return int.tryParse(t);
  if (parts.length != 2) return null;
  final m = int.tryParse(parts[0]), s = int.tryParse(parts[1]);
  if (m == null || s == null || s >= 60) return null;
  return m * 60 + s;
}

String formatBrewTime(int seconds) => '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';

// Whole days between the roast date and today, or null if the date can't be read.
int? daysSinceRoast(String roastDate, DateTime today) {
  final d = DateTime.tryParse(roastDate);
  if (d == null) return null;
  return DateTime(today.year, today.month, today.day).difference(DateTime(d.year, d.month, d.day)).inDays;
}

// Rough freshness of roasted beans for brewing.
String roastStage(int days) => days < 7 ? 'Resting' : (days <= 21 ? 'Peak' : (days <= 35 ? 'Good' : 'Past peak'));

// The "next time" note from the latest rated brew of this bean, if that rating left one.
// An older note is ignored once a newer rating says nothing: the newer brew was fine as it was.
String? lastNextTime(int? beanId, List<Brew> brews, List<TasteRating> ratings) {
  if (beanId == null) return null;
  final noteOf = {for (final r in ratings) if (r.brewId != null) r.brewId!: r.nextTime};
  final rated = brews.where((b) => b.beanId == beanId && noteOf.containsKey(b.id)).toList()
    ..sort((a, b) => (b.date ?? DateTime(2000)).compareTo(a.date ?? DateTime(2000)));
  if (rated.isEmpty) return null;
  final note = noteOf[rated.first.id];
  return (note == null || note.trim().isEmpty) ? null : note;
}

class BeanStats {
  const BeanStats({required this.brewCount, this.avgScore, this.best, this.bestScore});
  final int brewCount;
  final double? avgScore; // null when no brew of this bean is rated
  final Brew? best; // highest rated brew; the newest one wins a tie
  final int? bestScore;
}

BeanStats beanStats(int? beanId, List<Brew> brews, List<TasteRating> ratings) {
  final scoreOf = {for (final r in ratings) if (r.brewId != null) r.brewId!: r.overallScore};
  final mine = brews.where((b) => b.beanId == beanId).toList();
  final rated = mine.where((b) => scoreOf.containsKey(b.id)).toList();
  if (rated.isEmpty) return BeanStats(brewCount: mine.length);
  rated.sort((a, b) {
    final byScore = scoreOf[b.id]!.compareTo(scoreOf[a.id]!);
    return byScore != 0 ? byScore : (b.date ?? DateTime(2000)).compareTo(a.date ?? DateTime(2000));
  });
  final total = rated.fold<int>(0, (sum, b) => sum + scoreOf[b.id]!);
  return BeanStats(
    brewCount: mine.length,
    avgScore: total / rated.length,
    best: rated.first,
    bestScore: scoreOf[rated.first.id],
  );
}
