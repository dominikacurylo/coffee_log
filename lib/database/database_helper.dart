import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/bean.dart';
import '../models/brew.dart';
import '../models/equipment.dart';
import '../models/taste_rating.dart';

const dbVersion = 8; // bump with every migration in _upgradeTables; backups store it

class DatabaseHelper{
  static final DatabaseHelper instance = DatabaseHelper._internal();
  static Future<Database>? _database;

  DatabaseHelper._internal();

// Opens the database on first use. The Future itself is kept, so two screens asking at the same
// moment share one open instead of opening the file twice.
Future<Database> get database => _database ??= _initDatabase();

Future<Database> _initDatabase() async { //go to the right folder and find right file, if it's not there - create it
  final dbPath = await getDatabasesPath(); //asks OS where to store database
  final path = join(dbPath, 'coffee_log.db');

  return await openDatabase(
    path,
    version: dbVersion,
    onCreate: _createTables,
    onUpgrade: _upgradeTables,
    // Runs after create/upgrade, so the migration below is not blocked by foreign keys
    onOpen: (db) => db.execute('PRAGMA foreign_keys = ON'),
  );
}

// v1 -> v2: Brew.beanId was NOT NULL, but the app lets you save a brew without a bean.
// SQLite cannot change a column constraint, so rebuild the table and copy the rows over.
Future<void> _upgradeTables(Database db, int oldVersion, int newVersion) async {
  if (oldVersion < 2) {
    await db.execute('''
CREATE TABLE Brew_new (
id INTEGER PRIMARY KEY AUTOINCREMENT,
method TEXT NOT NULL,
beanId INTEGER,
date TEXT,
grindSetting TEXT NOT NULL,
coffeeGrams REAL,
waterGrams REAL,
waterTemp REAL,
waterType TEXT,
brewTimeSeconds INTEGER,
yieldGrams REAL,
notes TEXT,
FOREIGN KEY (beanId) REFERENCES Bean(id)
)
''');
    await db.execute('INSERT INTO Brew_new SELECT * FROM Brew');
    await db.execute('DROP TABLE Brew');
    await db.execute('ALTER TABLE Brew_new RENAME TO Brew');
  }
  // v2 -> v3: finished bags move to a separate shelf.
  if (oldVersion < 3) {
    await db.execute('ALTER TABLE Bean ADD COLUMN isFinished INTEGER NOT NULL DEFAULT 0');
  }
  // v3 -> v4: milk drinks are kept apart from black coffee.
  if (oldVersion < 4) {
    await db.execute('ALTER TABLE Brew ADD COLUMN withMilk INTEGER NOT NULL DEFAULT 0');
  }
  // v4 -> v5: overall score goes from 1-10 to 0-100, and ratings get a "next time" note.
  // Runs once per database, so old scores are multiplied exactly once.
  if (oldVersion < 5) {
    await db.execute('UPDATE TasteRating SET overallScore = overallScore * 10 WHERE overallScore IS NOT NULL');
    await db.execute('ALTER TABLE TasteRating ADD COLUMN nextTime TEXT');
  }
  // v5 -> v6: each bag is its own row. A re-bought bag points at the bag before it.
  // No foreign key on previousBeanId, so deleting an old bag never blocks or breaks the newer one.
  if (oldVersion < 6) {
    await db.execute('ALTER TABLE Bean ADD COLUMN finishedAt TEXT');
    await db.execute('ALTER TABLE Bean ADD COLUMN previousBeanId INTEGER');
  }
  // v6 -> v7: a photo per bag (file name only; the file sits in the app's bag_photos folder).
  if (oldVersion < 7) {
    await db.execute('ALTER TABLE Bean ADD COLUMN photo TEXT');
  }
  // v7 -> v8: each grinder can count its own way (null = the app-wide setting).
  if (oldVersion < 8) {
    await db.execute('ALTER TABLE Equipment ADD COLUMN higherIsFiner INTEGER');
  }
}
Future<void> _createTables(Database db, int version) async {
  await db.execute('''
CREATE TABLE Bean(
id INTEGER PRIMARY KEY AUTOINCREMENT,
brand TEXT NOT NULL,
name TEXT,
country TEXT NOT NULL,
region TEXT,
altitude TEXT,
process TEXT,
roastLevel TEXT NOT NULL,
roastDate TEXT NOT NULL,
isBlend INTEGER NOT NULL,
notes TEXT,
isFinished INTEGER NOT NULL DEFAULT 0,
finishedAt TEXT,
previousBeanId INTEGER,
photo TEXT
)
''');

await db.execute('''
CREATE TABLE Equipment (
id INTEGER PRIMARY KEY AUTOINCREMENT,
type TEXT NOT NULL,
brand TEXT NOT NULL,
name TEXT NOT NULL,
notes TEXT,
higherIsFiner INTEGER
)
''');

await db.execute('''
CREATE TABLE Brew (
id INTEGER PRIMARY KEY AUTOINCREMENT,
method TEXT NOT NULL,
beanId INTEGER,
date TEXT,
grindSetting TEXT NOT NULL,
coffeeGrams REAL,
waterGrams REAL,
waterTemp REAL,
waterType TEXT,
brewTimeSeconds INTEGER,
yieldGrams REAL,
notes TEXT,
withMilk INTEGER NOT NULL DEFAULT 0,
FOREIGN KEY (beanId) REFERENCES Bean(id)
)
''');

await db.execute('''
CREATE TABLE TasteRating (
id INTEGER PRIMARY KEY AUTOINCREMENT,
brewId INTEGER NOT NULL,
overallScore INTEGER,
acidity INTEGER,
sweetness INTEGER,
bitterness INTEGER,
body INTEGER,
aftertaste INTEGER,
strength INTEGER,
favourite INTEGER,
milk INTEGER,
flavorTaste TEXT,
notes TEXT,
nextTime TEXT,
FOREIGN KEY (brewId) REFERENCES Brew(id)
)
''');

await db.execute('''
CREATE TABLE Brew_Equipment (
brewId INTEGER NOT NULL,
equipmentId INTEGER NOT NULL,
FOREIGN KEY (brewId) REFERENCES Brew(id),
FOREIGN KEY (equipmentId) REFERENCES Equipment(id)
)
''');
}
// Every row of the backed-up tables, as stored.
Future<Map<String, List<Map<String, Object?>>>> dumpTables(List<String> tables) async {
  final db = await instance.database;
  return {for (final t in tables) t: await db.query(t)};
}

// Replaces all data with [tables] (inserted in the given order), in one transaction: if any row
// fails, nothing changes. Columns the current schema doesn't know are dropped, and columns an
// older backup lacks get their defaults, so old backups restore into newer versions of the app.
Future<void> replaceAllData(List<String> order, Map<String, List<Map<String, Object?>>> tables) async {
  final db = await instance.database;
  await db.transaction((txn) async {
    for (final t in order.reversed) {
      await txn.delete(t); // children first, so foreign keys never point at a deleted row
    }
    for (final t in order) {
      final columns = {for (final c in await txn.rawQuery('PRAGMA table_info($t)')) c['name'] as String};
      for (final row in tables[t] ?? const <Map<String, Object?>>[]) {
        await txn.insert(t, {for (final e in row.entries) if (columns.contains(e.key)) e.key: e.value});
      }
    }
  });
}

Future<int> insertBean(Bean bean) async {
  Database db = await instance.database;
  return await db.insert(
    'Bean',
    bean.toMap(),
    conflictAlgorithm: ConflictAlgorithm.replace,
    );
}
Future<int> insertBrew(Brew brew) async {
  Database db = await instance.database;
  return await db.insert(
    'Brew',
    brew.toMap(),
    conflictAlgorithm: ConflictAlgorithm.replace,
  );
}

Future<List<Bean>> getBeans() async { //Provides a list of saved beans when user creates new bean
  Database db = await instance.database;
  final List<Map<String, dynamic>> maps = await db.query('Bean');
  return List.generate(maps.length, (i) { //lop
    return Bean.fromMap(maps[i]);
  });
}

// Brews of a deleted bean are kept (they show as "No bean"), only the link is cleared.
// A later bag that followed this one now follows the bag before it (1 -> 2 -> 3 becomes 1 -> 3).
Future<int> deleteBean(int id) async {
  Database db = await instance.database;
  return await db.transaction((txn) async {
    final row = await txn.query('Bean', columns: ['previousBeanId'], where: 'id = ?', whereArgs: [id]);
    final before = row.isEmpty ? null : row.first['previousBeanId'];
    await txn.update('Bean', {'previousBeanId': before}, where: 'previousBeanId = ?', whereArgs: [id]);
    await txn.update('Brew', {'beanId': null}, where: 'beanId = ?', whereArgs: [id]);
    return await txn.delete('Bean', where: 'id = ?', whereArgs: [id]);
  });
}

// Deletes the brew together with its rating and equipment links.
Future<int> deleteBrew(int id) async {
  Database db = await instance.database;
  return await db.transaction((txn) async {
    await txn.delete('TasteRating', where: 'brewId = ?', whereArgs: [id]);
    await txn.delete('Brew_Equipment', where: 'brewId = ?', whereArgs: [id]);
    return await txn.delete('Brew', where: 'id = ?', whereArgs: [id]);
  });
}

Future<int> updateBean(Bean bean) async {
  Database db = await instance.database;
  return await db.update(
    'Bean',
    bean.toMap(),
    where: 'id = ?',
    whereArgs: [bean.id],
  );
}

Future<List<Brew>> getBrews() async {
  Database db = await instance.database;
  final List<Map<String, dynamic>> maps = await db.query('Brew');
  return List.generate(maps.length, (i) {
    return Brew.fromMap(maps[i]);
  });
}

Future<int> updateBrew(Brew brew) async {
    Database db = await instance.database;
    return await db.update(
      'Brew', 
      brew.toMap(), 
      where: 'id = ?', 
      whereArgs: [brew.id],
    );
  }

Future<int> insertEquipment(Equipment equipment) async {
  Database db = await instance.database;
  return await db.insert(
    'Equipment',
    equipment.toMap(),
    conflictAlgorithm: ConflictAlgorithm.replace, 
  );
}
Future<List<Equipment>> getEquipment() async {
  Database db = await instance.database;
  final List<Map<String, dynamic>> maps = await db.query('Equipment');
  return List.generate(maps.length, (i){
    return Equipment.fromMap(maps[i]);
  });
}

Future<int> updateEquipment(Equipment equipment) async {
  Database db = await instance.database;
  return await db.update(
    'Equipment',
    equipment.toMap(),
    where: 'id = ?',
    whereArgs: [equipment.id],
  );
}

// Also removes the links to brews; the brews themselves are kept.
Future<int> deleteEquipment(int id) async {
  Database db = await instance.database;
  return await db.transaction((txn) async {
    await txn.delete('Brew_Equipment', where: 'equipmentId = ?', whereArgs: [id]);
    return await txn.delete('Equipment', where: 'id = ?', whereArgs: [id]);
  });
}

Future<List<int>> getEquipmentIdsForBrew(int brewId) async {
  Database db = await instance.database;
  final rows = await db.query('Brew_Equipment', where: 'brewId = ?', whereArgs: [brewId]);
  return rows.map((r) => r['equipmentId'] as int).toList();
}

// brewId -> equipment names, for showing on brew cards.
Future<Map<int, List<String>>> getEquipmentNamesByBrew() async {
  Database db = await instance.database;
  final rows = await db.rawQuery('''
    SELECT be.brewId, e.brand, e.name
    FROM Brew_Equipment be JOIN Equipment e ON e.id = be.equipmentId
  ''');
  final result = <int, List<String>>{};
  for (final r in rows) {
    result.putIfAbsent(r['brewId'] as int, () => []).add('${r['brand']} ${r['name']}');
  }
  return result;
}

// brewId -> true/false for brews made with a grinder that has its own direction set.
Future<Map<int, bool>> getGrinderDirectionByBrew() async {
  Database db = await instance.database;
  final rows = await db.rawQuery('''
    SELECT be.brewId, e.higherIsFiner
    FROM Brew_Equipment be JOIN Equipment e ON e.id = be.equipmentId
    WHERE e.type = 'Grinder' AND e.higherIsFiner IS NOT NULL
  ''');
  return {for (final r in rows) r['brewId'] as int: r['higherIsFiner'] == 1};
}

// Replaces the brew's equipment list with the given ids.
Future<void> setBrewEquipment(int brewId, Iterable<int> equipmentIds) async {
  Database db = await instance.database;
  await db.transaction((txn) async {
    await txn.delete('Brew_Equipment', where: 'brewId = ?', whereArgs: [brewId]);
    for (final id in equipmentIds) {
      await txn.insert('Brew_Equipment', {'brewId': brewId, 'equipmentId': id});
    }
  });
}

Future<int> insertTasteRating(TasteRating rating) async {
  Database db = await instance.database;
  return await db.insert(
    'TasteRating',
    rating.toMap(),
    conflictAlgorithm: ConflictAlgorithm.replace,
  );
}

Future<List<TasteRating>> getTasteRatings() async {
  Database db = await instance.database;
  final List<Map<String, dynamic>> maps = await db.query('TasteRating');
  return List.generate(maps.length, (i){
    return TasteRating.fromMap(maps[i]);
  });
}
Future<int> updateTasteRating(TasteRating rating) async {
    Database db = await instance.database;
    return await db.update(
      'TasteRating', 
      rating.toMap(), 
      where: 'id = ?', 
      whereArgs: [rating.id],
    );
  }
}


