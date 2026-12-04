import 'dart:convert';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'brew_stats.dart';
import 'models/bean.dart';
import 'models/brew.dart';
import 'models/taste_rating.dart';

// A CoffeeLog backup is a .zip with:
//   coffeelog.json  every table, the settings, and when/where it was made
//   photos/<name>   the bag photos the bags point to
// JSON keeps it readable and lets older backups be restored by newer versions of the app.

const backupFormat = 1; // bump only if the file layout changes in a way old apps can't read
const _jsonName = 'coffeelog.json';
const _photoDir = 'photos/';

// Tables in the order they can be inserted (a brew needs its bag, a rating its brew...).
const backupTables = ['Bean', 'Equipment', 'Brew', 'TasteRating', 'Brew_Equipment'];

class BackupContents {
  const BackupContents({required this.tables, required this.settings, required this.photos, required this.dbVersion, this.exportedAt});
  final Map<String, List<Map<String, Object?>>> tables;
  final Map<String, Object?> settings;
  final Map<String, Uint8List> photos; // file name -> bytes
  final int dbVersion;
  final DateTime? exportedAt;

  int count(String table) => tables[table]?.length ?? 0;
}

Uint8List buildBackup({
  required Map<String, List<Map<String, Object?>>> tables,
  required Map<String, Object?> settings,
  required Map<String, Uint8List> photos,
  required int dbVersion,
  DateTime? now,
}) {
  final json = jsonEncode({
    'app': 'CoffeeLog',
    'format': backupFormat,
    'dbVersion': dbVersion,
    'exportedAt': (now ?? DateTime.now()).toIso8601String(),
    'settings': settings,
    'tables': {for (final t in backupTables) t: tables[t] ?? const []},
  });
  final archive = Archive()..addFile(ArchiveFile.bytes(_jsonName, utf8.encode(json)));
  photos.forEach((name, bytes) => archive.addFile(ArchiveFile.bytes('$_photoDir$name', bytes)));
  return Uint8List.fromList(ZipEncoder().encode(archive));
}

// Reads and checks a backup. Throws a FormatException with a message meant for the user.
BackupContents readBackup(List<int> bytes, {required int currentDbVersion}) {
  final Archive archive;
  try {
    archive = ZipDecoder().decodeBytes(bytes);
  } catch (_) {
    throw const FormatException('This file is not a CoffeeLog backup.');
  }
  final jsonFile = archive.findFile(_jsonName);
  if (jsonFile == null) throw const FormatException('This file is not a CoffeeLog backup.');

  final Object? decoded;
  try {
    decoded = jsonDecode(utf8.decode(jsonFile.content));
  } catch (_) {
    throw const FormatException('The backup is damaged and cannot be read.');
  }
  if (decoded is! Map || decoded['app'] != 'CoffeeLog') {
    throw const FormatException('This file is not a CoffeeLog backup.');
  }
  final format = decoded['format'], dbVersion = decoded['dbVersion'];
  if (format is! int || dbVersion is! int) throw const FormatException('The backup is damaged and cannot be read.');
  if (format > backupFormat || dbVersion > currentDbVersion) {
    throw const FormatException('This backup was made by a newer version of CoffeeLog. Update the app first.');
  }

  final rawTables = decoded['tables'];
  if (rawTables is! Map) throw const FormatException('The backup is damaged and cannot be read.');
  final tables = <String, List<Map<String, Object?>>>{};
  for (final t in backupTables) {
    final rows = rawTables[t] ?? const [];
    if (rows is! List || rows.any((r) => r is! Map)) throw const FormatException('The backup is damaged and cannot be read.');
    tables[t] = [for (final r in rows) Map<String, Object?>.from(r as Map)];
  }

  final photos = <String, Uint8List>{
    for (final f in archive.files)
      if (f.isFile && f.name.startsWith(_photoDir) && f.name.length > _photoDir.length)
        // Only the file name: a path like "photos/../x" must never write outside the photo folder.
        f.name.substring(_photoDir.length).split(RegExp(r'[\\/]')).last: f.content,
  }..removeWhere((name, _) => name.isEmpty || name.startsWith('.'));

  final settings = decoded['settings'];
  return BackupContents(
    tables: tables,
    settings: settings is Map ? Map<String, Object?>.from(settings) : const {},
    photos: photos,
    dbVersion: dbVersion,
    exportedAt: DateTime.tryParse('${decoded['exportedAt']}'),
  );
}

// One row per brew, for a spreadsheet. Starts with a BOM so Excel shows accents (Kenya, Etiopia...) right.
String brewsCsv({
  required List<Bean> beans,
  required List<Brew> brews,
  required List<TasteRating> ratings,
  required Map<int, List<String>> equipment,
}) {
  final beanOf = {for (final b in beans) b.id: b};
  final ratingOf = {for (final r in ratings) if (r.brewId != null) r.brewId!: r};
  String n(num? v) => v == null ? '' : (v == v.roundToDouble() ? v.toInt().toString() : v.toString());
  String cell(Object? v) {
    final s = '${v ?? ''}';
    return s.contains(RegExp(r'[",\n\r]')) ? '"${s.replaceAll('"', '""')}"' : s;
  }

  final header = [
    'Date', 'Bag', 'Roaster', 'Country', 'Roast', 'Method', 'With milk', 'Grind', 'Coffee (g)', 'Water (g)',
    'Drink (g)', 'Ratio', 'Water temp (°C)', 'Time', 'Score', 'Acidity', 'Sweetness', 'Bitterness', 'Body',
    'Strength', 'Flavours', 'Next time', 'Favourite', 'Brew notes', 'Rating notes', 'Equipment',
  ];
  final sorted = [...brews]..sort((a, b) => (a.date ?? DateTime(2000)).compareTo(b.date ?? DateTime(2000)));
  final rows = <List<Object?>>[
    header,
    for (final b in sorted)
      () {
        final bean = beanOf[b.beanId];
        final r = ratingOf[b.id];
        final out = b.method == 'Espresso' ? b.yieldGrams : b.waterGrams;
        final ratio = b.coffeeGrams != null && b.coffeeGrams! > 0 && out != null ? '1:${n((out / b.coffeeGrams! * 10).round() / 10)}' : '';
        final time = b.brewTimeSeconds == null
            ? ''
            : (b.method == 'Cold Brew' ? '${n(b.brewTimeSeconds! / 3600)} h' : formatBrewTime(b.brewTimeSeconds!));
        return <Object?>[
          b.date == null ? '' : DateFormat('yyyy-MM-dd HH:mm').format(b.date!),
          bean?.title ?? '', bean?.brand ?? '', bean?.country ?? '', bean?.roastLevel == 'Unknown' ? '' : bean?.roastLevel,
          b.method, b.withMilk == 1 ? 'yes' : 'no', b.grindSetting, n(b.coffeeGrams), n(b.waterGrams), n(b.yieldGrams),
          ratio, n(b.waterTemp), time, r?.overallScore, r?.acidity, r?.sweetness, r?.bitterness, r?.body, r?.strength,
          r?.flavorTaste, r?.nextTime, r == null ? '' : (r.favourite == 1 ? 'yes' : 'no'), b.notes, r?.notes,
          (equipment[b.id] ?? const []).join('; '),
        ];
      }(),
  ];
  return '﻿${rows.map((r) => r.map(cell).join(',')).join('\r\n')}\r\n';
}
