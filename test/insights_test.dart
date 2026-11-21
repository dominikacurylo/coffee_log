import 'package:flutter_test/flutter_test.dart';

import 'package:coffee_log/insights.dart';
import 'package:coffee_log/models/brew.dart';
import 'package:coffee_log/models/taste_rating.dart';

Brew esp(int id, String grind, double out, int day, {int milk = 0, int bean = 1}) => Brew(
      id: id,
      method: 'Espresso',
      beanId: bean,
      date: DateTime(2026, 11, day),
      grindSetting: grind,
      coffeeGrams: 18,
      yieldGrams: out,
      withMilk: milk,
    );

void main() {
  final brews = [esp(1, '7', 36, 15), esp(2, '7.4', 40.5, 16), esp(3, '7', 36, 17, milk: 1), esp(4, '7', 36, 18)];
  final ratings = [
    TasteRating(brewId: 1, overallScore: 50),
    TasteRating(brewId: 2, overallScore: 60),
    TasteRating(brewId: 3, overallScore: 90),
  ];

  test('black and milk drinks are kept apart, unrated brews left out', () {
    expect(ratedBrews(brews, ratings, milk: false).map((r) => r.brew.id), [1, 2]);
    expect(ratedBrews(brews, ratings, milk: true).map((r) => r.brew.id), [3]);
  });

  test('group averages are sorted best first and skip brews without a group', () {
    final rated = [
      ...ratedBrews(brews, ratings, milk: false),
      Rated(esp(9, '8', 36, 1, bean: 2), 80),
      Rated(Brew(method: 'Filter', grindSetting: '1'), 99), // no bean -> skipped
    ];
    final g = groupScores(rated, (b) => b.beanId?.toString());
    expect(g.map((x) => x.label), ['2', '1']);
    expect(g.last.avg, 55);
    expect(g.last.count, 2);
  });

  test('grind setting reads the first number', () {
    expect(parseGrind('7.4'), 7.4);
    expect(parseGrind('14 clicks'), 14);
    expect(parseGrind('7,2'), 7.2);
    expect(parseGrind('fine'), isNull);
  });

  test('last change compares the two latest rated brews', () {
    final c = lastChange(ratedBrews(brews, ratings, milk: false))!;
    expect(c.delta, 10);
    expect(c.diffs, ['Grind 7 → 7.4', 'Drink 36 → 40.5 g']);
    expect(lastChange([Rated(brews.first, 50)]), isNull);
  });

  test('a grind with hundreds of digits is not charted instead of breaking the chart', () {
    expect(parseGrind('1' * 400), isNull);
  });
}
