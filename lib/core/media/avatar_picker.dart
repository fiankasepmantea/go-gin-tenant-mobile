import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';

/// A picture the user chose.
class PickedImage {
  const PickedImage({required this.bytes, required this.name});

  final Uint8List bytes;
  final String name;
}

/// Chooses a picture. A function, so a test can replace it (see [avatarPickerProvider]).
typedef AvatarPicker = Future<PickedImage?> Function();

/// The gallery of the phone. The picture is made small by the picker itself (512 px, JPEG): a profile picture
/// needs no more, and the upload stays a few tens of kilobytes on a mobile connection.
Future<PickedImage?> pickAvatarFromGallery() async {
  final file = await ImagePicker().pickImage(
    source: ImageSource.gallery,
    maxWidth: 512,
    maxHeight: 512,
    imageQuality: 85,
  );
  if (file == null) return null;
  return PickedImage(bytes: await file.readAsBytes(), name: file.name.isEmpty ? 'avatar.jpg' : file.name);
}
