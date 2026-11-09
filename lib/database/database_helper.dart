import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/bean.dart';
import '../models/brew.dart';
import '../models/equipment.dart';
import '../models/taste_rating.dart';

class DatabaseHelper{
  static final DatabaseHelper instance = DatabaseHelper._internal();
  static Database? _database;

  DatabaseHelper._internal();

  factory DatabaseHelper() {
    return instance;
  }
Future<Database> get database async { // open database when needed
  if(_database != null) return _database!; // if already open return it immediately
  _database = await _initDatabase(); //if not - open and wait
  return _database!;
}

Future<Database> _initDatabase() async { //go to the right folder and find right file, if it's not there - create it
  final dbPath = await getDatabasesPath(); //asks OS where to store database
  final path = join(dbPath, 'coffee_log.db');

  return await openDatabase(
    path,
    version: 1,
    onCreate: _createTables,
  );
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
notes TEXT
)
''');

await db.execute('''
CREATE TABLE Equipment (
id INTEGER PRIMARY KEY AUTOINCREMENT,
type TEXT NOT NULL,
brand TEXT NOT NULL,
name TEXT NOT NULL,
notes TEXT
)
''');

await db.execute('''
CREATE TABLE Brew (
id INTEGER PRIMARY KEY AUTOINCREMENT,
method TEXT NOT NULL,
beanId INTEGER NOT NULL,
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

Future<int> deleteBean(int id) async {
  Database db = await instance.database;
  return await db.delete(
    'Bean',
    where: 'id = ?',
    whereArgs: [id],
  );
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


