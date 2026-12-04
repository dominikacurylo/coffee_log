import 'dart:convert';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:coffee_log/backup.dart';
import 'package:coffee_log/models/bean.dart';
import 'package:coffee_log/models/brew.dart';
import 'package:coffee_log/models/taste_rating.dart';

Uint8List zipWith(Map<String, List<int>> files) {
  final a = Archive();
  files.forEach((name, bytes) => a.addFile(ArchiveFile.bytes(name, bytes)));
  return Uint8List.fromList(ZipEncoder().encode(a));
}

void main() {
  final tables = {
    'Bean': [
      {'id': 1, 'brand': 'Kafar', 'country': 'Kenya', 'roastLevel': 'Filter', 'roastDate': '2026-11-01', 'isBlend': 0, 'photo': 'bag_1.jpg'},
    ],
    'Brew': [
      {'id': 5, 'method': 'Filter', 'beanId': 1, 'grindSetting': '14', 'coffeeGrams': 15.0, 'waterGrams': 250.0},
    ],
    'TasteRating': [
      {'id': 9, 'brewId': 5, 'overallScore': 82, 'nextTime': 'Grind finer'},
    ],
  };

  test('a backup reads back exactly what went in, photos and settings included', () {
    final bytes = buildBackup(
      tables: tables,
      settings: {'theme': 'dark', 'ratio_Filter': 15.5},
      photos: {'bag_1.jpg': Uint8List.fromList([1, 2, 3])},
      dbVersion: 7,
      now: DateTime(2026, 12, 4, 10),
    );
    final back = readBackup(bytes, currentDbVersion: 7);
    expect(back.tables['Bean']!.single['photo'], 'bag_1.jpg');
    expect(back.tables['Brew']!.single['grindSetting'], '14');
    expect(back.count('TasteRating'), 1);
    expect(back.count('Equipment'), 0); // missing tables come back empty, not null
    expect(back.settings['theme'], 'dark');
    expect(back.photos['bag_1.jpg'], [1, 2, 3]);
    expect(back.exportedAt, DateTime(2026, 12, 4, 10));
  });

  test('older backups restore; newer ones are refused with a clear message', () {
    final old = buildBackup(tables: tables, settings: {}, photos: {}, dbVersion: 6);
    expect(readBackup(old, currentDbVersion: 7).dbVersion, 6);
    final newer = buildBackup(tables: tables, settings: {}, photos: {}, dbVersion: 8);
    expect(() => readBackup(newer, currentDbVersion: 7),
        throwsA(isA<FormatException>().having((e) => e.message, 'message', contains('newer version'))));
  });

  test('files that are not CoffeeLog backups are refused', () {
    expect(() => readBackup(utf8.encode('just text'), currentDbVersion: 7), throwsFormatException);
    expect(() => readBackup(zipWith({'other.json': utf8.encode('{}')}), currentDbVersion: 7), throwsFormatException);
    expect(() => readBackup(zipWith({'coffeelog.json': utf8.encode('{"app":"Other"}')}), currentDbVersion: 7),
        throwsFormatException);
    expect(() => readBackup(zipWith({'coffeelog.json': utf8.encode('not json')}), currentDbVersion: 7),
        throwsA(isA<FormatException>().having((e) => e.message, 'message', contains('damaged'))));
  });

  test('photo names from a backup can never point outside the photo folder', () {
    final json = jsonEncode({'app': 'CoffeeLog', 'format': 1, 'dbVersion': 7, 'tables': {}, 'settings': {}});
    final bytes = zipWith({
      'coffeelog.json': utf8.encode(json),
      'photos/../../evil.jpg': [1],
      'photos/sub/ok.jpg': [2],
      'photos/.hidden': [3],
    });
    expect(readBackup(bytes, currentDbVersion: 7).photos.keys, unorderedEquals(['evil.jpg', 'ok.jpg']));
  });

  test('brews CSV has one row per brew, quotes commas, and opens right in Excel', () {
    final csv = brewsCsv(
      beans: [Bean(id: 1, brand: 'Kafar', country: 'Kenya', roastLevel: 'Filter', roastDate: '2026-11-01', isBlend: 0)],
      brews: [
        Brew(id: 5, method: 'Filter', beanId: 1, date: DateTime(2026, 12, 1, 8), grindSetting: '14', coffeeGrams: 15, waterGrams: 250, brewTimeSeconds: 180, notes: 'Bloom 40 g, then pour'),
      ],
      ratings: [TasteRating(brewId: 5, overallScore: 82, flavorTaste: 'Berry, Floral')],
      equipment: {5: ['Comandante C40', 'V60']},
    );
    final lines = csv.trim().split('\r\n');
    expect(csv.startsWith('﻿'), isTrue);
    expect(lines.length, 2);
    expect(lines[1], startsWith('2026-12-01 08:00,Kafar · Kenya,Kafar,Kenya,Filter,Filter,no,14,15,250,,1:16.7,,3:00,82'));
    expect(lines[1], contains('"Berry, Floral"'));
    expect(lines[1], contains('"Bloom 40 g, then pour"'));
    expect(lines[1], endsWith('Comandante C40; V60'));
  });
}
