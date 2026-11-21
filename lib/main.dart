import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'screens/main_navigation.dart';
import 'theme.dart';

void main() {
  // Fonts ship inside the app (assets/google_fonts), so nothing is downloaded and offline looks the same.
  GoogleFonts.config.allowRuntimeFetching = false;
  // The fonts' licence (OFL) must travel with them; it shows on Flutter's licence page.
  LicenseRegistry.addLicense(() async* {
    for (final font in ['DMSans', 'Newsreader']) {
      yield LicenseEntryWithLineBreaks(['google_fonts'], await rootBundle.loadString('assets/google_fonts/OFL-$font.txt'));
    }
  });
  runApp(const CoffeeLogApp());
}
class CoffeeLogApp extends StatelessWidget {
  const CoffeeLogApp({super.key}); //Constructor

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CoffeeLog',
      theme: buildAppTheme(Brightness.light),
      darkTheme: buildAppTheme(Brightness.dark),
      themeMode: ThemeMode.system, // follows the phone's light/dark setting
      home: const MainNavigation(),
    );
  }
}
