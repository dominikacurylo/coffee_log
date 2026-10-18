import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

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
}


