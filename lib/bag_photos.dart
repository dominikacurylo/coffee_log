import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show Color;
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'models/bean.dart';

// Colours for the crop screen, so it matches the app's light or dark theme.
typedef CropLook = ({Color bar, Color onBar, Color accent, bool light});

// Bag photos live in the app's own folder (bag_photos/). The database keeps only the file name,
// so the folder can move (new phone, backup) without breaking the links.
class BagPhotos {
  static String? _dir; // null until init(), e.g. in tests: every photo then shows the placeholder

  static Future<void> init() async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docs.path, 'bag_photos'));
    await dir.create(recursive: true);
    _dir = dir.path;
  }

  // The file for a saved name, or null when there is no photo (or storage isn't ready).
  static File? file(String? name) => name == null || name.isEmpty || _dir == null ? null : File(p.join(_dir!, name));

  // Opens the camera or the gallery, then the crop screen, and saves the result in app storage.
  // Returns the new file name, or null when cancelled at either step. Throws if the camera,
  // gallery or crop screen can't be opened.
  static Future<String?> pick(ImageSource source, CropLook look) async {
    final picked = await ImagePicker().pickImage(source: source, maxWidth: 2400, imageQuality: 92);
    if (picked == null) return null;
    return _crop(picked.path, look);
  }

  // Crops a saved photo again ("Adjust photo"). The old file is left for the caller to clean up.
  static Future<String?> adjust(String name, CropLook look) async {
    final f = file(name);
    if (f == null || !await f.exists()) return null;
    return _crop(f.path, look);
  }

  // Bags are tall, so the frame is a fixed 4:5 portrait: every bag fills the shelf the same way.
  static Future<String?> _crop(String path, CropLook look) async {
    if (_dir == null) return null;
    final cropped = await ImageCropper().cropImage(
      sourcePath: path,
      aspectRatio: const CropAspectRatio(ratioX: 4, ratioY: 5),
      maxWidth: 1600,
      maxHeight: 2000,
      compressQuality: 85,
      uiSettings: [
        AndroidUiSettings(
          toolbarTitle: 'Centre the bag',
          toolbarColor: look.bar,
          statusBarLight: look.light,
          toolbarWidgetColor: look.onBar,
          backgroundColor: look.bar,
          activeControlsWidgetColor: look.accent,
          lockAspectRatio: true,
          hideBottomControls: false, // keeps rotate and zoom
        ),
      ],
    );
    if (cropped == null) return null;
    final name = 'bag_${DateTime.now().microsecondsSinceEpoch}.jpg';
    // flush: written to storage now, not left in memory (a crash or flat battery would leave an empty file).
    await File(p.join(_dir!, name)).writeAsBytes(await File(cropped.path).readAsBytes(), flush: true);
    try {
      await File(cropped.path).delete(); // the cropper's copy sits in the cache folder
    } catch (_) {}
    return name;
  }

  // The photo files the bags point to (name -> bytes), for a backup. Missing files are skipped.
  static Future<Map<String, Uint8List>> readAll(Iterable<String?> names) async {
    final out = <String, Uint8List>{};
    for (final name in {...names}) {
      final f = file(name);
      if (f != null && await f.exists()) out[name!] = await f.readAsBytes();
    }
    return out;
  }

  // Restoring a backup: the photo folder then holds exactly the backup's photos.
  static Future<void> replaceAll(Map<String, Uint8List> photos) async {
    if (_dir == null) return;
    final dir = Directory(_dir!);
    await for (final f in dir.list()) {
      if (f is File) await f.delete();
    }
    for (final e in photos.entries) {
      await File(p.join(_dir!, e.key)).writeAsBytes(e.value, flush: true);
    }
  }

  // Deletes the file unless one of [beans] still uses it (a re-bought bag shares its photo).
  static Future<void> deleteIfUnused(String? name, List<Bean> beans) async {
    final f = file(name);
    if (f == null || beans.any((b) => b.photo == name)) return;
    try {
      if (await f.exists()) await f.delete();
    } catch (_) {
      // A leftover file is harmless; never fail the user's action over it.
    }
  }
}
