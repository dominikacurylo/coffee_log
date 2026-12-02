import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'models/bean.dart';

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

  // Opens the camera or the gallery and copies the picture into app storage. Returns the new file
  // name, or null when cancelled. Throws if the camera/gallery can't be opened.
  static Future<String?> pick(ImageSource source) async {
    final picked = await ImagePicker().pickImage(source: source, maxWidth: 1600, imageQuality: 85);
    if (picked == null || _dir == null) return null;
    final ext = p.extension(picked.path).isEmpty ? '.jpg' : p.extension(picked.path);
    final name = 'bag_${DateTime.now().microsecondsSinceEpoch}$ext';
    await File(picked.path).copy(p.join(_dir!, name));
    return name;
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
