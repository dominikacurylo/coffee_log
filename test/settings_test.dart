import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:coffee_log/settings.dart';

void main() {
  test('defaults when nothing is saved', () async {
    SharedPreferences.setMockInitialValues({});
    await AppSettings.load();
    final s = AppSettings.instance;
    expect(s.themeMode, ThemeMode.system);
    expect(s.higherIsFiner, isFalse);
    expect(s.defaultMethod, 'Filter');
    expect(s.ratio('Filter'), 16);
  });

  test('broken or out-of-range saved values fall back safely', () async {
    SharedPreferences.setMockInitialValues({'theme': 'purple', 'defaultMethod': 'Moka', 'ratio_Espresso': 99.0});
    await AppSettings.load();
    final s = AppSettings.instance;
    expect(s.themeMode, ThemeMode.system);
    expect(s.defaultMethod, 'Filter');
    expect(s.ratio('Espresso'), 4); // clamped to the allowed range
  });

  test('changes are readable straight away and tell listeners', () async {
    SharedPreferences.setMockInitialValues({});
    await AppSettings.load();
    final s = AppSettings.instance;
    var told = 0;
    s.addListener(() => told++);
    s.themeMode = ThemeMode.dark;
    s.setRatio('Filter', 15);
    expect(s.themeMode, ThemeMode.dark);
    expect(s.ratio('Filter'), 15);
    expect(told, 2);
  });
}
