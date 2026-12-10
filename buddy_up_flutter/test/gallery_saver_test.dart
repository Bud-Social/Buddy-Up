import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:buddy_up_flutter/core/media/gallery_saver.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('gal');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  File tempFile(String name) {
    final file = File('${Directory.systemTemp.path}/gallery_saver_test_$name');
    file.writeAsBytesSync([1, 2, 3]);
    return file;
  }

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
  });

  test(
    'image save reports gallery success when the platform accepts it',
    () async {
      String? seenMethod;
      String? seenAlbum;
      messenger.setMockMethodCallHandler(channel, (call) async {
        seenMethod = call.method;
        seenAlbum = call.arguments['album'] as String?;
        return null;
      });

      final outcome = await saveImageFileToGallery(tempFile('a.png'));

      expect(seenMethod, 'putImage');
      expect(seenAlbum, kBuddyGalleryAlbum);
      expect(outcome.savedToGallery, isTrue);
      expect(outcome.fallbackFile, isNull);
    },
  );

  test('image save falls back to the file when the platform refuses', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      throw PlatformException(code: 'PERMISSION_DENIED');
    });
    final file = tempFile('b.png');

    final outcome = await saveImageFileToGallery(file);

    expect(outcome.savedToGallery, isFalse);
    expect(outcome.fallbackFile?.path, file.path);
  });

  test('video save uses putVideo into the BuddyUp Fit album', () async {
    String? seenAlbum;
    messenger.setMockMethodCallHandler(channel, (call) async {
      seenAlbum = call.arguments['album'] as String?;
      return null;
    });

    final outcome = await saveVideoFileToGallery(tempFile('c.mp4'));

    expect(seenAlbum, kBuddyGalleryAlbum);
    expect(outcome.savedToGallery, isTrue);
  });
}
