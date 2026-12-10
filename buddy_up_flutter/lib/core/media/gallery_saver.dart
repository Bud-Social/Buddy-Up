import 'dart:io';

import 'package:flutter/foundation.dart' show Uint8List;
import 'package:gal/gal.dart';
import 'package:path_provider/path_provider.dart';

/// The gallery album every BuddyUp capture lands in ("BuddyUp Fit" in the
/// system gallery / Photos app).
const String kBuddyGalleryAlbum = 'BuddyUp Fit';

/// Outcome of a gallery save: [savedToGallery] is true when the OS media
/// library accepted the file (MediaStore on Android — visible in every OEM
/// gallery app — or PhotoKit on iOS). [fallbackFile] is the app-storage copy
/// callers keep for sharing when the gallery insert was refused.
class GallerySaveOutcome {
  final bool savedToGallery;
  final File? fallbackFile;

  const GallerySaveOutcome({required this.savedToGallery, this.fallbackFile});
}

/// Directory for fallback copies: `<external storage>/Pictures/BuddyUp Fit`
/// so the file is at least browsable in a file manager when the gallery
/// insert is denied (app documents on platforms without external storage).
Future<Directory> buddyGalleryFallbackDirectory() async {
  final base =
      await getExternalStorageDirectory() ??
      await getApplicationDocumentsDirectory();
  final dir = Directory('${base.path}/Pictures/BuddyUp Fit');
  if (!await dir.exists()) await dir.create(recursive: true);
  return dir;
}

/// Copy [file] into the system gallery album. Never throws: on refusal the
/// original file is returned as the fallback (it is already on disk).
Future<GallerySaveOutcome> saveImageFileToGallery(
  File file, {
  String album = kBuddyGalleryAlbum,
}) async {
  try {
    await Gal.putImage(file.path, album: album);
    return const GallerySaveOutcome(savedToGallery: true);
  } catch (_) {
    return GallerySaveOutcome(savedToGallery: false, fallbackFile: file);
  }
}

/// Copy a video [file] into the system gallery album. Never throws.
Future<GallerySaveOutcome> saveVideoFileToGallery(
  File file, {
  String album = kBuddyGalleryAlbum,
}) async {
  try {
    await Gal.putVideo(file.path, album: album);
    return const GallerySaveOutcome(savedToGallery: true);
  } catch (_) {
    return GallerySaveOutcome(savedToGallery: false, fallbackFile: file);
  }
}

/// Save raw image [bytes] to the gallery; on refusal, writes a fallback
/// file under [buddyGalleryFallbackDirectory] and returns it.
Future<GallerySaveOutcome> saveImageBytesToGallery(
  Uint8List bytes, {
  required String name,
  String album = kBuddyGalleryAlbum,
}) async {
  try {
    await Gal.putImageBytes(bytes, name: name, album: album);
    return const GallerySaveOutcome(savedToGallery: true);
  } catch (_) {
    final dir = await buddyGalleryFallbackDirectory();
    final file = File('${dir.path}/$name.png');
    await file.writeAsBytes(bytes, flush: true);
    return GallerySaveOutcome(savedToGallery: false, fallbackFile: file);
  }
}
