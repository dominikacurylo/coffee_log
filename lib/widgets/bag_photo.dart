import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../bag_photos.dart';
import '../theme.dart';

const _placeholder = 'assets/images/bean_placeholder.jpg';

// A bag's photo (its file name, Bean.photo), or the shared placeholder when there is none
// or the file is gone.
class BagImage extends StatelessWidget {
  const BagImage(this.photo, {super.key, this.fit = BoxFit.cover, this.cacheWidth = 400, this.width, this.height, this.grey = false});

  final String? photo;
  final BoxFit fit;
  final int cacheWidth; // decode no bigger than needed: saves memory on the shelf
  final double? width, height;
  final bool grey; // finished bags

  @override
  Widget build(BuildContext context) {
    final placeholder = Image.asset(_placeholder, fit: fit, width: width, height: height, cacheWidth: cacheWidth);
    final file = BagPhotos.file(photo);
    final image = file == null
        ? placeholder
        : Image.file(file, fit: fit, width: width, height: height, cacheWidth: cacheWidth, errorBuilder: (_, _, _) => placeholder);
    return grey ? ColorFiltered(colorFilter: greyscale, child: image) : image;
  }
}

// What the photo sheet returned.
sealed class PhotoChoice {}

class NewPhoto extends PhotoChoice {
  NewPhoto(this.name);
  final String name;
}

class RemovePhoto extends PhotoChoice {}

// "Take photo / Choose from gallery / Remove photo". Null when dismissed or cancelled.
Future<PhotoChoice?> askForPhoto(BuildContext context, {required bool hasPhoto}) async {
  final c = context.pantry;
  final action = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(
          leading: Icon(Icons.photo_camera_outlined, color: c.accent),
          title: const Text('Take a photo'),
          onTap: () => Navigator.pop(ctx, 'camera'),
        ),
        ListTile(
          leading: Icon(Icons.photo_library_outlined, color: c.accent),
          title: const Text('Choose from gallery'),
          onTap: () => Navigator.pop(ctx, 'gallery'),
        ),
        if (hasPhoto)
          ListTile(
            leading: Icon(Icons.hide_image_outlined, color: c.muted),
            title: const Text('Remove photo'),
            onTap: () => Navigator.pop(ctx, 'remove'),
          ),
      ]),
    ),
  );
  if (action == null) return null;
  if (action == 'remove') return RemovePhoto();
  try {
    final name = await BagPhotos.pick(action == 'camera' ? ImageSource.camera : ImageSource.gallery);
    return name == null ? null : NewPhoto(name);
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(action == 'camera' ? "Couldn't open the camera" : "Couldn't open the gallery"),
      ));
    }
    return null;
  }
}
