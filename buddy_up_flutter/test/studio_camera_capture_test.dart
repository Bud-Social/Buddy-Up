import 'dart:async';

import 'package:camera_platform_interface/camera_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:buddy_up_flutter/core/analytics/analytics_service.dart';
import 'package:buddy_up_flutter/features/feed/models/composer_media.dart';
import 'package:buddy_up_flutter/features/feed/screens/bud_press_studio_screen.dart';

/// Minimal in-memory camera platform: two lenses, instant init event,
/// canned picture. Lets the studio's capture mode build in widget tests.
class FakeCameraPlatform extends CameraPlatform
    with MockPlatformInterfaceMixin {
  final StreamController<CameraInitializedEvent> _initEvents =
      StreamController<CameraInitializedEvent>.broadcast();
  int _nextId = 0;

  @override
  Future<List<CameraDescription>> availableCameras() async => const [
    CameraDescription(
      name: 'back',
      lensDirection: CameraLensDirection.back,
      sensorOrientation: 90,
    ),
    CameraDescription(
      name: 'front',
      lensDirection: CameraLensDirection.front,
      sensorOrientation: 270,
    ),
  ];

  @override
  Future<int> createCamera(
    CameraDescription cameraDescription,
    ResolutionPreset? resolutionPreset, {
    bool enableAudio = false,
  }) async => ++_nextId;

  @override
  Future<void> initializeCamera(
    int cameraId, {
    ImageFormatGroup? imageFormatGroup,
  }) async {
    _initEvents.add(
      CameraInitializedEvent(
        cameraId,
        1280,
        720,
        ExposureMode.auto,
        true,
        FocusMode.auto,
        true,
      ),
    );
  }

  @override
  Stream<CameraInitializedEvent> onCameraInitialized(int cameraId) =>
      _initEvents.stream.where((e) => e.cameraId == cameraId);

  @override
  Future<void> dispose(int cameraId) async {}
}

void main() {
  setUpAll(() {
    // Pre-create the analytics singleton in the real async zone so its
    // periodic flush timer doesn't trip the fake-async pending check.
    AnalyticsService.instance;
    SharedPreferences.setMockInitialValues({});
    CameraPlatform.instance = FakeCameraPlatform();
  });

  testWidgets('capture mode shows TikTok-style chrome over the fake camera', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: BudPressStudioScreen(initialLayers: [])),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('CAMERA'), findsWidgets);
    expect(find.text('CREATE'), findsWidgets);
    expect(find.text('Timer'), findsWidgets);
    expect(find.text('Retouch'), findsWidgets);
    expect(find.text('Teleprompter'), findsWidgets);
    expect(find.textContaining('Layout'), findsWidgets);
    expect(find.textContaining('Ratio'), findsWidgets);
  });

  testWidgets('preview rail + timeline tray render with an existing layer', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: BudPressStudioScreen(
            initialLayers: [
              ComposerMedia(
                path: '',
                name: 'Clip',
                type: 'video',
                editMeta: {},
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Preview right rail (labels expanded by default).
    expect(find.text('Templates'), findsWidgets);
    expect(find.text('Captions'), findsWidgets);
    expect(find.text('Save'), findsWidgets);
    expect(find.text('Next'), findsWidgets);

    // Edit opens the timeline editor with its tool tray.
    await tester.tap(find.text('Edit').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('Split'), findsWidgets);
    expect(find.textContaining('Speed'), findsWidgets);
  });
}
