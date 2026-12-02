import 'package:flutter_test/flutter_test.dart';

import 'package:coffee_log/models/bean.dart';
import 'package:coffee_log/models/brew.dart';
import 'package:coffee_log/models/taste_rating.dart';

void main() {
  test('Brew survives toMap/fromMap, including a missing bean', () {
    final brew = Brew(
      id: 1,
      method: 'Filter',
      beanId: null,
      date: DateTime(2026, 11, 20, 8, 30),
      grindSetting: '15',
      coffeeGrams: 18.5,
      waterGrams: 300,
      notes: 'bright',
    );
    final copy = Brew.fromMap(brew.toMap());
    expect(copy.beanId, isNull);
    expect(copy.date, brew.date);
    expect(copy.coffeeGrams, 18.5);
    expect(copy.notes, 'bright');
  });

  test('Bean survives toMap/fromMap', () {
    final bean = Bean(
      brand: 'Test Roasters',
      country: 'Kenya',
      roastLevel: 'Light',
      roastDate: '2026-11-01T00:00:00.000',
      isBlend: 0,
      process: 'Washed',
    );
    final copy = Bean.fromMap(bean.toMap());
    expect(copy.brand, 'Test Roasters');
    expect(copy.process, 'Washed');
    expect(copy.isBlend, 0);
  });

  test('TasteRating survives toMap/fromMap', () {
    final rating = TasteRating(brewId: 3, overallScore: 8, aftertaste: 7, flavorTaste: 'berry');
    final copy = TasteRating.fromMap(rating.toMap());
    expect(copy.overallScore, 8);
    expect(copy.aftertaste, 7);
    expect(copy.flavorTaste, 'berry');
  });

  test('photo survives toMap/fromMap and carries over to the next bag', () {
    final b = Bean(id: 1, brand: 'Kafar', country: 'Kenya', roastLevel: 'Filter', roastDate: '2026-11-01', isBlend: 0, photo: 'bag_1.jpg');
    expect(Bean.fromMap(b.toMap()).photo, 'bag_1.jpg');
    expect(b.nextBag(DateTime(2026, 12, 1)).photo, 'bag_1.jpg');
    expect(b.withFinished(true).photo, 'bag_1.jpg');
    expect(b.withPhoto(null).photo, isNull);
  });

  test('a rating row with no score reads as 0 instead of crashing', () {
    expect(TasteRating.fromMap({'brewId': 1, 'overallScore': null}).overallScore, 0);
  });
}
