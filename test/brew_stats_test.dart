import 'package:flutter_test/flutter_test.dart';

import 'package:coffee_log/brew_stats.dart';
import 'package:coffee_log/models/brew.dart';
import 'package:coffee_log/models/taste_rating.dart';

Brew brew(int id, int? bean, DateTime date) =>
    Brew(id: id, method: 'Filter', beanId: bean, date: date, grindSetting: '14', coffeeGrams: 15, waterGrams: 250);

void main() {
  final brews = [
    brew(1, 7, DateTime(2026, 11, 1)),
    brew(2, 7, DateTime(2026, 11, 5)),
    brew(3, 7, DateTime(2026, 11, 9)), // not rated
    brew(4, 8, DateTime(2026, 11, 9)), // other bean
  ];
  final ratings = [
    TasteRating(brewId: 1, overallScore: 9),
    TasteRating(brewId: 2, overallScore: 9),
    TasteRating(brewId: 4, overallScore: 3),
  ];

  test('stats count every brew of the bean but average only rated ones', () {
    final s = beanStats(7, brews, ratings);
    expect(s.brewCount, 3);
    expect(s.avgScore, 9);
  });

  test('best recipe is the top score, newest wins a tie', () {
    expect(beanStats(7, brews, ratings).best!.id, 2);
  });

  test('bean with brews but no ratings has no best recipe', () {
    final s = beanStats(7, brews, []);
    expect(s.brewCount, 3);
    expect(s.best, isNull);
    expect(s.avgScore, isNull);
  });

  test('brew time accepts m:ss or plain seconds, rejects nonsense', () {
    expect(parseBrewTime('2:45'), 165);
    expect(parseBrewTime(' 28 '), 28);
    expect(parseBrewTime(''), isNull);
    expect(parseBrewTime('2:75'), isNull);
    expect(parseBrewTime('abc'), isNull);
    expect(formatBrewTime(165), '2:45');
    expect(formatBrewTime(8), '0:08');
  });

  test('next-time tip comes from the latest rated brew of the bean only', () {
    final notes = [
      TasteRating(brewId: 1, overallScore: 60, nextTime: 'Grind finer'),
      TasteRating(brewId: 2, overallScore: 80, nextTime: 'Brew longer'),
    ];
    expect(lastNextTime(7, brews, notes), 'Brew longer'); // brew 2 is newer than brew 1
    final newerSaysNothing = [...notes, TasteRating(brewId: 3, overallScore: 85)];
    expect(lastNextTime(7, brews, newerSaysNothing), isNull);
    expect(lastNextTime(null, brews, notes), isNull);
  });

  test('custom flavours: most used first, built-ins and case duplicates left out', () {
    final rs = [
      TasteRating(overallScore: 50, flavorTaste: 'Berry, Black tea, Lychee'),
      TasteRating(overallScore: 60, flavorTaste: 'black tea, berry'),
      TasteRating(overallScore: 70, flavorTaste: 'Tobacco'),
    ];
    expect(customFlavours(rs, ['Berry', 'Citrus']), ['Black tea', 'Lychee', 'Tobacco']);
    expect(customFlavours([], ['Berry']), isEmpty);
  });

  test('custom processes come from saved beans; built-ins never appear', () {
    final saved = ['Washed', 'Carbonic maceration', null, 'carbonic maceration', 'Anaerobic natural'];
    expect(customChoices(saved, ['Washed', 'Natural']), ['Carbonic maceration', 'Anaerobic natural']);
  });

  test('milk drinks get their own title', () {
    expect(brewTitle(Brew(method: 'Espresso', grindSetting: '7', withMilk: 1)), 'Espresso + milk');
    expect(brewTitle(Brew(method: 'Espresso', grindSetting: '7')), 'Espresso');
  });

  test('days since roast ignores the time of day', () {
    expect(daysSinceRoast('2026-11-08T23:50:00.000', DateTime(2026, 11, 20, 0, 10)), 12);
    expect(daysSinceRoast('not a date', DateTime(2026, 11, 20)), isNull);
  });

  test('roast stage boundaries', () {
    expect(roastStage(6), 'Resting');
    expect(roastStage(7), 'Peak');
    expect(roastStage(21), 'Peak');
    expect(roastStage(22), 'Good');
    expect(roastStage(36), 'Past peak');
  });

  test('brewSpec shows output in the right form per method', () {
    expect(brewSpec(brews.first), '15 g / 250 g');
    final esp = Brew(method: 'Espresso', grindSetting: '7', coffeeGrams: 18, yieldGrams: 40.5);
    expect(brewSpec(esp), '18 g → 40.5 g');
    expect(brewSpec(Brew(method: 'Filter', grindSetting: '1')), 'No amounts');
  });
}
