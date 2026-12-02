import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'bag_photos.dart';
import 'screens/main_navigation.dart';
import 'settings.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppSettings.load(); // the theme is known before the first frame, so there is no flash
  await BagPhotos.init();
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
    return ListenableBuilder(
      listenable: AppSettings.instance, // the theme switch in Settings applies straight away
      builder: (context, _) => MaterialApp(
        title: 'CoffeeLog',
        theme: buildAppTheme(Brightness.light),
        darkTheme: buildAppTheme(Brightness.dark),
        themeMode: AppSettings.instance.themeMode,
        home: const MainNavigation(),
      ),
    );
  }
}
