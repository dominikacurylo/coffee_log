import 'models/bean.dart';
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

// A note when the bag's roast was made for another method. Only a warning: the brew can still be saved.
// Omni roasts suit everything; cold brew is forgiving, so it never warns.
String? roastWarning(String roastLevel, String method) {
  if (roastLevel == 'Espresso' && method == 'Filter') {
    return 'This bag is an espresso roast. As filter it may taste heavy or bitter. You can still log it.';
  }
  if (roastLevel == 'Filter' && method == 'Espresso') {
    return 'This bag is a filter roast. As espresso it may taste sour and thin. You can still log it.';
  }
  return null;
}

// Rough freshness of roasted beans for brewing.
String roastStage(int days) => days < 7 ? 'Resting' : (days <= 21 ? 'Peak' : (days <= 35 ? 'Good' : 'Past peak'));

// Flavours the user typed in themselves, most used first. Taken from saved ratings, so a flavour
// that is no longer used anywhere drops off the list by itself. Built-in names are left out.
List<String> customFlavours(List<TasteRating> ratings, List<String> builtIn) =>
    customChoices(ratings.map((r) => r.flavorTaste), builtIn);

// Same idea for any saved values (e.g. bean processes): values outside the built-in list, most used
// first, case-insensitive. Built-ins are never part of the result, so they can't disappear.
List<String> customChoices(Iterable<String?> saved, List<String> builtIn) {
  final known = {for (final f in builtIn) f.toLowerCase()};
  final count = <String, int>{};
  final spelling = <String, String>{}; // first spelling seen, per lower-case name
  for (final value in saved) {
    for (final raw in (value ?? '').split(',')) {
      final f = raw.trim();
      final key = f.toLowerCase();
      if (f.isEmpty || known.contains(key)) continue;
      spelling.putIfAbsent(key, () => f);
      count[key] = (count[key] ?? 0) + 1;
    }
  }
  final keys = count.keys.toList()..sort((a, b) => count[b] != count[a] ? count[b]!.compareTo(count[a]!) : a.compareTo(b));
  return [for (final k in keys) spelling[k]!];
}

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

// [milk] null = all brews of the bean; true / false = only milk drinks / only black coffee.
BeanStats beanStats(int? beanId, List<Brew> brews, List<TasteRating> ratings, {bool? milk}) =>
    _stats(brews.where((b) => b.beanId == beanId && (milk == null || (b.withMilk == 1) == milk)).toList(), ratings);

// A bag's numbers with black coffee and milk drinks kept apart: a cappuccino and an espresso are
// different cups. [main] is black coffee, unless only milk drinks are rated (or brewed).
class BagStats {
  const BagStats(this.main, this.other, this.mainIsMilk);
  final BeanStats main, other;
  final bool mainIsMilk;

  int get total => main.brewCount + other.brewCount;
  String get avgLabel => mainIsMilk ? 'avg with milk' : (other.brewCount > 0 ? 'avg black' : 'avg rating');

  // "3 black · 2 with milk · with milk avg 75", or null when the bag only has one kind.
  String? get split {
    if (main.brewCount == 0 || other.brewCount == 0) return null;
    final black = mainIsMilk ? other : main, milk = mainIsMilk ? main : other;
    final otherAvg = other.avgScore == null ? '' : ' · ${mainIsMilk ? 'black' : 'with milk'} avg ${other.avgScore!.toStringAsFixed(0)}';
    return '${black.brewCount} black · ${milk.brewCount} with milk$otherAvg';
  }
}

BagStats bagStats(int? beanId, List<Brew> brews, List<TasteRating> ratings) {
  final black = beanStats(beanId, brews, ratings, milk: false), milk = beanStats(beanId, brews, ratings, milk: true);
  // Milk drinks lead only when they are all there is to show (a bag with no brews stays "avg rating").
  final useMilk = black.best == null && (milk.best != null || (black.brewCount == 0 && milk.brewCount > 0));
  return useMilk ? BagStats(milk, black, true) : BagStats(black, milk, false);
}

// Ids of the earlier bags of the same coffee, newest first (the bag itself is not included).
// Follows previousBeanId; stops at a deleted bag or a loop.
List<int> earlierBagIds(Bean bag, List<Bean> beans) {
  final byId = {for (final b in beans) b.id: b};
  final ids = <int>[];
  var prev = bag.previousBeanId;
  while (prev != null && byId.containsKey(prev) && !ids.contains(prev) && prev != bag.id) {
    ids.add(prev);
    prev = byId[prev]!.previousBeanId;
  }
  return ids;
}

// Best recipe across the earlier bags of this coffee, carried over as a hint for a new bag.
BeanStats earlierBagsStats(Bean bag, List<Bean> beans, List<Brew> brews, List<TasteRating> ratings) {
  final ids = earlierBagIds(bag, beans).toSet();
  return _stats(brews.where((b) => ids.contains(b.beanId)).toList(), ratings);
}

// The bag to brew with when repeating a brew of [beanId]: the newest bag bought after it,
// or the same bag if it was never bought again.
int? currentBagId(int? beanId, List<Bean> beans) {
  if (beanId == null) return null;
  final seen = <int>{beanId};
  var id = beanId;
  while (true) {
    final next = beans.where((b) => b.previousBeanId == id && !seen.contains(b.id)).toList()
      ..sort((a, b) => b.id!.compareTo(a.id!));
    if (next.isEmpty) return id;
    id = next.first.id!;
    seen.add(id);
  }
}

BeanStats _stats(List<Brew> mine, List<TasteRating> ratings) {
  final scoreOf = {for (final r in ratings) if (r.brewId != null) r.brewId!: r.overallScore};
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
