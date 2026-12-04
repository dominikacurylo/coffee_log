import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'backup.dart';
import 'bag_photos.dart';
import 'database/database_helper.dart';
import 'settings.dart';

// The Settings > Data buttons: save a backup, restore one, save brews as a spreadsheet.

bool _busy = false; // one at a time; a second tap while a file dialog is open does nothing

Future<void> _run(BuildContext context, Future<void> Function(ScaffoldMessengerState say) action) async {
  if (_busy) return;
  _busy = true;
  final messenger = ScaffoldMessenger.of(context); // outlives the Settings page
  try {
    await action(messenger);
  } on FormatException catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(e.message)));
  } catch (_) {
    messenger.showSnackBar(const SnackBar(content: Text('Something went wrong. Nothing was changed.')));
  } finally {
    _busy = false;
  }
}

String get _today => DateFormat('yyyy-MM-dd').format(DateTime.now());

// "1 bag", "3 bags".
String _n(int count, String one, [String? many]) => '$count ${count == 1 ? one : (many ?? '${one}s')}';

Future<void> exportBackup(BuildContext context) => _run(context, (say) async {
      final db = DatabaseHelper.instance;
      final tables = await db.dumpTables(backupTables);
      final photos = await BagPhotos.readAll([for (final b in tables['Bean']!) b['photo'] as String?]);
      final bytes = buildBackup(tables: tables, settings: AppSettings.instance.toJson(), photos: photos, dbVersion: dbVersion);
      final saved = await FilePicker.saveFile(
        fileName: 'coffeelog-backup-$_today.zip',
        bytes: bytes,
        mimeType: 'application/zip',
        dialogTitle: 'Save CoffeeLog backup',
      );
      if (saved != null) {
        say.showSnackBar(SnackBar(
          content: Text('Backup saved: ${_n(tables['Bean']!.length, 'bag')}, ${_n(tables['Brew']!.length, 'brew')}, '
              '${_n(photos.length, 'photo')}'),
        ));
      }
    });

Future<void> exportCsv(BuildContext context) => _run(context, (say) async {
      final db = DatabaseHelper.instance;
      final csv = brewsCsv(
        beans: await db.getBeans(),
        brews: await db.getBrews(),
        ratings: await db.getTasteRatings(),
        equipment: await db.getEquipmentNamesByBrew(),
      );
      final saved = await FilePicker.saveFile(
        fileName: 'coffeelog-brews-$_today.csv',
        bytes: utf8.encode(csv),
        mimeType: 'text/csv',
        dialogTitle: 'Save brews as a spreadsheet',
      );
      if (saved != null) say.showSnackBar(const SnackBar(content: Text('Spreadsheet saved')));
    });

// Pick a backup, show what's in it, and only after a clear yes replace everything.
Future<void> restoreBackup(BuildContext context) => _run(context, (say) async {
      final picked = await FilePicker.pickFiles(
        dialogTitle: 'Choose a CoffeeLog backup',
        type: FileType.custom,
        allowedExtensions: ['zip'],
      );
      if (picked.isEmpty) return;
      final backup = readBackup(await picked.first.readAsBytes(), currentDbVersion: dbVersion);
      if (!context.mounted) return;

      final when = backup.exportedAt == null ? '' : ' from ${DateFormat('d MMM yyyy, HH:mm').format(backup.exportedAt!)}';
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Restore this backup?'),
          content: Text('Backup$when:\n'
              '${_n(backup.count('Bean'), 'bag')}, ${_n(backup.count('Brew'), 'brew')}, '
              '${_n(backup.count('TasteRating'), 'rating')}, ${_n(backup.count('Equipment'), 'piece', 'pieces')} of equipment, '
              '${_n(backup.photos.length, 'photo')}.\n\n'
              'Everything in the app now is replaced by it. Save a backup first if you want to keep the current data.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Replace and restore')),
          ],
        ),
      );
      if (ok != true) return;

      // Data first, in one transaction: if it fails, photos and settings are left as they were too.
      await DatabaseHelper.instance.replaceAllData(backupTables, backup.tables);
      await BagPhotos.replaceAll(backup.photos);
      await AppSettings.instance.applyJson(backup.settings);
      say.showSnackBar(SnackBar(content: Text('Backup restored: ${_n(backup.count('Bean'), 'bag')}, ${_n(backup.count('Brew'), 'brew')}')));
      if (context.mounted) Navigator.pop(context); // back to Pantry, which reloads with the restored data
    });
