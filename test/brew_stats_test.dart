import 'package:flutter_test/flutter_test.dart';

import 'package:coffee_log/brew_stats.dart';
import 'package:coffee_log/models/bean.dart';
import 'package:coffee_log/models/brew.dart';
import 'package:coffee_log/models/taste_rating.dart';

Brew brew(int id, int? bean, DateTime date) =>
    Brew(id: id, method: 'Filter', beanId: bean, date: date, grindSetting: '14', coffeeGrams: 15, waterGrams: 250);

Bean bag(int id, {int? previous, int finished = 0}) => Bean(
    id: id, brand: 'Kafar', country: 'Kenya', roastLevel: 'Filter', roastDate: '2026-11-01',
    isBlend: 0, isFinished: finished, previousBeanId: previous);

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

  test('black coffee and milk drinks are averaged apart', () {
    final mixed = [
      brew(1, 7, DateTime(2026, 11, 1)),
      Brew(id: 2, method: 'Espresso', beanId: 7, grindSetting: '7', withMilk: 1),
      Brew(id: 3, method: 'Espresso', beanId: 7, grindSetting: '7', withMilk: 1),
    ];
    final r = [TasteRating(brewId: 1, overallScore: 90), TasteRating(brewId: 2, overallScore: 50)];
    final s = bagStats(7, mixed, r);
    expect(s.main.avgScore, 90); // black only, not (90 + 50) / 2
    expect(s.avgLabel, 'avg black');
    expect(s.total, 3);
    expect(s.split, '1 black · 2 with milk · with milk avg 50');
    // Only milk drinks rated: they become the main numbers.
    final milkOnly = bagStats(7, mixed.skip(1).toList(), r);
    expect(milkOnly.mainIsMilk, isTrue);
    expect(milkOnly.avgLabel, 'avg with milk');
    expect(milkOnly.split, isNull);
    // A bag with no brews at all is not "with milk".
    expect(bagStats(99, mixed, r).avgLabel, 'avg rating');
  });

  test('roast warning only for espresso roast as filter and filter roast as espresso', () {
    expect(roastWarning('Espresso', 'Filter'), contains('espresso roast'));
    expect(roastWarning('Filter', 'Espresso'), contains('filter roast'));
    expect(roastWarning('Omni', 'Espresso'), isNull);
    expect(roastWarning('Espresso', 'Cold Brew'), isNull);
    expect(roastWarning('Unknown', 'Filter'), isNull);
  });

  test('a bag without a coffee name is called by roaster and country', () {
    expect(bag(1).title, 'Kafar · Kenya');
  });

  group('bags of the same coffee', () {
    // 7 finished -> 8 finished -> 9 on the shelf
    final beans = [bag(7, finished: 1), bag(8, previous: 7, finished: 1), bag(9, previous: 8)];

    test('a new bag starts with no brews but sees the best of earlier bags', () {
      expect(beanStats(9, brews, ratings).brewCount, 0);
      expect(earlierBagIds(beans[2], beans), [8, 7]);
      final earlier = earlierBagsStats(beans[2], beans, brews, ratings);
      expect(earlier.best!.id, 2); // 9/100 on bag 7 beats 3/100 on bag 8
    });

    test('repeating an old brew goes to the newest bag', () {
      expect(currentBagId(7, beans), 9);
      expect(currentBagId(9, beans), 9);
      expect(currentBagId(null, beans), isNull);
    });

    test('a broken or looping chain stops instead of hanging', () {
      expect(earlierBagIds(bag(9, previous: 3), beans), isEmpty); // bag 3 was deleted
      final loop = [bag(1, previous: 2), bag(2, previous: 1)];
      expect(earlierBagIds(loop[0], loop), [2]);
      expect(currentBagId(1, loop), 2);
    });

    test('next bag copies the coffee, takes the new roast date and links back', () {
      final next = bag(7, finished: 1).nextBag(DateTime(2026, 11, 20));
      expect(next.id, isNull);
      expect(next.isFinished, 0);
      expect(next.previousBeanId, 7);
      expect(next.roastDate, startsWith('2026-11-20'));
      expect(next.brand, 'Kafar');
    });

    test('linking keeps the bag as it is, unlinking clears only the link', () {
      final linked = bag(9).withPrevious(7);
      expect(linked.previousBeanId, 7);
      expect(linked.isFinished, 0);
      expect(linked.withPrevious(null).previousBeanId, isNull);
      final finished = bag(7, finished: 1).withFinished(true);
      expect(finished.withPrevious(3).finishedAt, finished.finishedAt);
    });

    test('two bags bought from the same finished bag: the newest one is current', () {
      final branched = [bag(1, finished: 1), bag(4, previous: 1), bag(5, previous: 1)];
      expect(currentBagId(1, branched), 5);
    });

    test('finishing stamps the date, undo clears it', () {
      expect(bag(9).withFinished(true).finishedAt, isNotNull);
      expect(bag(9).withFinished(false).finishedAt, isNull);
    });
  });
}
