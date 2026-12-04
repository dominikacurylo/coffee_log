import 'package:flutter_test/flutter_test.dart';

import 'package:coffee_log/models/brew.dart';
import 'package:coffee_log/models/taste_rating.dart';
import 'package:coffee_log/suggest.dart';

Brew brew(int id, String grind, {String method = 'Espresso', int bean = 1, int day = 1, double? yieldG = 40, int? time = 28}) => Brew(
    id: id, method: method, beanId: bean, date: DateTime(2026, 11, day), grindSetting: grind,
    coffeeGrams: 18, yieldGrams: method == 'Espresso' ? yieldG : null, waterGrams: method == 'Espresso' ? null : 250,
    brewTimeSeconds: time);

TasteRating rate(int brewId, int score, [String? next]) => TasteRating(brewId: brewId, overallScore: score, nextTime: next);

void main() {
  test('high score with "grind finer" suggests one step finer than that brew', () {
    final brews = [brew(1, '7.4', day: 1), brew(2, '7.6', day: 2)];
    final s = suggestNext([1], 'Espresso', brews, [rate(1, 70), rate(2, 85, 'Grind finer')])!;
    expect(s.headline, 'Adjust from your last brew');
    expect(s.recipe.grindSetting, '7.4'); // step 0.2 learnt from 7.4 and 7.6
    expect(s.changes, ['Grind 7.6 → 7.4 (finer)']);
  });

  test('two high scores kept at the same grind = dialed in', () {
    final brews = [brew(1, '7.4', day: 1), brew(2, '7.4', day: 2)];
    final s = suggestNext([1], 'Espresso', brews, [rate(1, 82), rate(2, 88)])!;
    expect(s.dialedIn, isTrue);
    expect(s.recipe.id, 2);
  });

  test('a worse last brew with nothing noted goes back to the best', () {
    final brews = [brew(1, '7.4', day: 1), brew(2, '8', day: 2)];
    final s = suggestNext([1], 'Espresso', brews, [rate(1, 85), rate(2, 40)])!;
    expect(s.headline, 'Back to your best');
    expect(s.recipe.id, 1);
  });

  test('methods are never mixed', () {
    final brews = [brew(1, '7', day: 1), brew(2, '20', method: 'Filter', day: 2)];
    final ratings = [rate(1, 80), rate(2, 90, 'Grind coarser')];
    expect(suggestNext([1], 'Espresso', brews, ratings)!.recipe.id, 1);
    expect(suggestNext([1], 'Filter', brews, ratings)!.changes, ['Grind 20 → 21 (coarser)']);
    expect(suggestNext([1], 'Cold Brew', brews, ratings), isNull);
  });

  test('strength and time change the right amounts', () {
    final s = suggestNext([1], 'Espresso', [brew(1, '7')], [rate(1, 75, 'Stronger · Brew shorter')])!;
    expect(s.recipe.yieldGrams, 38); // less drink = stronger espresso
    expect(s.recipe.brewTimeSeconds, 25);
    final f = suggestNext([1], 'Filter', [brew(1, '20', method: 'Filter', time: 180)], [rate(1, 75, 'Weaker')])!;
    expect(f.recipe.coffeeGrams, 17); // 18 g minus 5 % rounded to half grams
  });

  test('earlier bags count; nothing rated means no suggestion', () {
    final brews = [brew(1, '7.4', bean: 1), brew(2, '7.2', bean: 2, day: 3)];
    expect(suggestNext([2, 1], 'Espresso', brews, [rate(1, 80)])!.recipe.id, 1);
    expect(suggestNext([2], 'Espresso', brews, [rate(1, 80)]), isNull);
  });

  test('"grind finer" goes up when the grinder counts the other way (Settings)', () {
    final s = suggestNext([1], 'Espresso', [brew(1, '7.4')], [rate(1, 80, 'Grind finer')], higherIsFiner: (_) => true)!;
    expect(s.recipe.grindSetting, '7.5');
  });

  test('each brew follows its own grinder: the direction is asked for the brew being adjusted', () {
    final brews = [brew(1, '7.4', day: 1), brew(2, '20', day: 2)];
    final asked = <int?>[];
    final s = suggestNext([1], 'Espresso', brews, [rate(1, 80), rate(2, 80, 'Grind finer')], higherIsFiner: (b) {
      asked.add(b.id);
      return b.id == 2; // brew 2 was made on a grinder that counts up
    })!;
    expect(asked, [2]);
    expect(s.recipe.grindSetting, isNot('20'));
    expect(double.parse(s.recipe.grindSetting), greaterThan(20));
  });

  test('a milk drink is never compared with a black coffee score', () {
    final milk = Brew(id: 2, method: 'Espresso', beanId: 1, date: DateTime(2026, 11, 2), grindSetting: '7.4', withMilk: 1);
    final s = suggestNext([1], 'Espresso', [brew(1, '7.4'), milk], [rate(1, 90), rate(2, 70)])!;
    expect(s.headline, 'Repeat your last brew'); // not "back to your best" (the 90 was black)
    expect(s.recipe.withMilk, 1);
  });

  test('grind step falls back to 0.1 or 1', () {
    expect(grindStep(['7.4']), 0.1);
    expect(grindStep(['14']), 1);
    expect(grindStep(['14', '16', '15']), 1);
  });
}
