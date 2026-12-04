# CoffeeLog

A coffee brewing journal for Android, built with Flutter.

People who brew coffee at home change many things at once: the beans, the grind setting, the amounts,
the temperature and the time. Without notes, a great cup is hard to repeat and a bad cup teaches
nothing. CoffeeLog keeps every bag of coffee and every brew together with a taste rating, then uses
those ratings to suggest what to brew next.

Prepared by Dominika Curyło and Adrianna Ujma.

## What it does

**Pantry.** Your coffee bags stand on a shelf, each with its own photo (taken or picked, then cropped).
Every bag shows its average score, number of brews and best recipe. Bags are named by roaster and
country, for example "Kafar · Burundi", unless you give the coffee a name. A finished bag moves to
the Finished shelf as history and stops counting in the statistics. Buying the same coffee again
starts a fresh bag that remembers the best recipe from the earlier ones.

**Logging a brew.** Pick the bag, the method (filter, espresso or cold brew) and enter the grind
setting and amounts. Each method asks only for what fits it: drink weight for espresso, water
temperature for filter, steep time in hours for cold brew. The ratio is shown as you type but never
changes your numbers. A built-in timer, the equipment you used and free-text notes complete the brew.
A warning appears when a bag's roast doesn't suit the method, such as an espresso roast brewed as filter.

**Repeat.** Any past brew, or simply the last one, can be repeated with one tap. The form opens filled in.

**Rating.** An overall score from 0 to 100, taste sliders (acidity, sweetness, bitterness, body,
strength), flavour tags you can extend, and "next time" notes: grind finer or coarser, brew shorter
or longer, stronger or weaker, hotter or cooler.

**Next brew suggestions.** From the scores and the "next time" notes, the app works out the next
recipe for each coffee and method. It applies what you noted (one grind step, learnt from your own
settings), repeats a brew you would keep, goes back to your best, or tells you the coffee is
dialed in. "Brew this" opens the form already filled in.

**Insights.** Beans ranked by score, preferences by origin, process and roast, a grind-versus-score
chart and what the last change did. Everything is kept per brewing method, and black coffee is never
compared with milk drinks.

**Tools.** A brew timer that keeps running across screens, a ratio calculator, and a button that logs
a brew with what you measured.

**Settings.** Light, dark or system theme. The default method, usual ratios, and which way your
grinder counts: "finer" can mean a lower or a higher number, set for the whole app or per grinder in
My equipment.

**Your data.** Everything stays on the phone (SQLite). Settings → Your data saves a backup of all
bags, brews, ratings, equipment, photos and settings in one `.zip` file, restores it on any phone,
and exports brews as a CSV spreadsheet.

## Built with

- Flutter and Dart
- SQLite on the phone (`sqflite`)
- `shared_preferences` for settings
- `image_picker` and `image_cropper` for bag photos
- `file_picker` and `archive` for backup and export
- `google_fonts` with the fonts bundled in the app (DM Sans and Newsreader, OFL licence), so it looks the same offline

## Running it

You need the Flutter SDK and an Android emulator or a phone with USB debugging turned on.

```
flutter pub get
flutter run
```

Run the tests:

```
flutter test
```

Check the code for problems:

```
flutter analyze
```

## Project structure

```
lib/
  main.dart              app start: settings, photo folder, theme
  theme.dart             colours for light and dark mode, fonts
  settings.dart          app-wide settings
  database/              SQLite tables, migrations, queries
  models/                Bean (a bag), Brew, TasteRating, Equipment
  brew_stats.dart        per-bag statistics, freshness, roast warnings
  insights.dart          rankings, grind parsing, "last change"
  suggest.dart           next brew suggestions
  bag_photos.dart        storing and cropping bag photos
  backup.dart            backup file format and CSV export
  backup_actions.dart    the Save / Restore / Spreadsheet buttons
  screens/               one file per screen
  widgets/               pieces shared between screens
test/                    unit tests for the logic above
assets/                  images (Unsplash, see assets/CREDITS.md) and bundled fonts
```

## Database

The database has a version number (`dbVersion` in `lib/database/database_helper.dart`). When a table
changes, the version goes up by one and a migration step in `_upgradeTables` updates existing data
on the phone, so nothing is lost. Backups store the version they were made with: older backups can
be restored by newer versions of the app, but not the other way round.

## Plan

| Phase | Dates | Status |
|---|---|---|
| Setup & data model | Oct 15 – Oct 21, 2026 | Done |
| MVP | Oct 22 – Nov 4, 2026 | Done |
| Core features | Nov 5 – Nov 26, 2026 | Done |
| Insights | Nov 27 – Dec 11, 2026 | Done |
| Additional tools | Dec 12 – Dec 26, 2026 | Done |
| Testing | Dec 27, 2026 – Jan 7, 2027 | Final testing on a real phone |

## Working on it

Each feature is built on its own branch (`feature/...`) and merged into `main` through a pull request.
