import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

const brewMethods = ['Filter', 'Espresso', 'Cold Brew'];
// Usual ratio per method (grams out per gram of coffee) and how far it can be set.
const defaultRatios = {'Filter': 16.0, 'Espresso': 2.0, 'Cold Brew': 8.0};
const ratioLimits = {'Filter': (10.0, 20.0), 'Espresso': (1.0, 4.0), 'Cold Brew': (4.0, 20.0)};

// App-wide settings, saved on the phone. Screens read AppSettings.instance; the app rebuilds
// (theme) when it changes. A missing or broken saved value falls back to the default.
class AppSettings extends ChangeNotifier {
  AppSettings._(this._prefs);

  static late AppSettings instance;
  final SharedPreferences _prefs;

  static Future<void> load() async => instance = AppSettings._(await SharedPreferences.getInstance());

  ThemeMode get themeMode =>
      ThemeMode.values.where((m) => m.name == _prefs.getString('theme')).firstOrNull ?? ThemeMode.system;
  set themeMode(ThemeMode m) => _set(() => _prefs.setString('theme', m.name));

  // Most grinders get finer as the number goes down; some (e.g. counted from the finest point
  // the other way) work the opposite. The Next brew suggestions follow this.
  bool get higherIsFiner => _prefs.getBool('higherIsFiner') ?? false;
  set higherIsFiner(bool v) => _set(() => _prefs.setBool('higherIsFiner', v));

  // The method a new brew starts on.
  String get defaultMethod {
    final m = _prefs.getString('defaultMethod');
    return brewMethods.contains(m) ? m! : brewMethods.first;
  }

  set defaultMethod(String m) => _set(() => _prefs.setString('defaultMethod', m));

  double ratio(String method) {
    final (min, max) = ratioLimits[method] ?? (1.0, 30.0);
    return (_prefs.getDouble('ratio_$method') ?? defaultRatios[method] ?? 16).clamp(min, max).toDouble();
  }

  void setRatio(String method, double v) => _set(() => _prefs.setDouble('ratio_$method', v));

  // For backups: every setting the user changed, by its saved key.
  Map<String, Object?> toJson() => {for (final k in _prefs.getKeys()) k: _prefs.get(k)};

  // Restores settings from a backup. Unknown keys and wrong types are skipped; the getters above
  // already fall back to defaults for anything out of range.
  Future<void> applyJson(Map<String, Object?> json) async {
    for (final e in json.entries) {
      final k = e.key, v = e.value;
      if (k == 'theme' || k == 'defaultMethod') {
        if (v is String) await _prefs.setString(k, v);
      } else if (k == 'higherIsFiner') {
        if (v is bool) await _prefs.setBool(k, v);
      } else if (k.startsWith('ratio_')) {
        if (v is num) await _prefs.setDouble(k, v.toDouble());
      }
    }
    notifyListeners();
  }

  void _set(Future<bool> Function() write) {
    write(); // saved in the background; the value is readable straight away
    notifyListeners();
  }
}
