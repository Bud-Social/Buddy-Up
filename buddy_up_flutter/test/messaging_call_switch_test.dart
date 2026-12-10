import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:buddy_up_flutter/features/messaging/providers/livekit_call_provider.dart';

void main() {
  group('voice→video switch (provider-owned)', () {
    late ProviderContainer container;
    late LiveKitCallController controller;

    setUp(() {
      container = ProviderContainer();
      addTearDown(container.dispose);
      controller = container.read(liveKitCallProvider.notifier);
    });

    test('requestVideoSwitch marks pending, callType stays audio', () {
      controller.requestVideoSwitch();
      final state = container.read(liveKitCallProvider);
      expect(state.videoSwitchPending, isTrue);
      expect(state.callType, 'audio');
      expect(state.videoSwitchRequestFrom, isNull);
    });

    test('acceptVideoSwitch flips callType to video immediately', () {
      controller.requestVideoSwitch();
      controller.acceptVideoSwitch();
      final state = container.read(liveKitCallProvider);
      expect(state.callType, 'video');
      expect(state.videoSwitchPending, isFalse);
    });

    test('setCamera(true) flips callType even without a room yet', () async {
      // Regression: the old flow published the camera track but never
      // updated callType, so the controls stayed in audio mode.
      await controller.setCamera(true);
      expect(container.read(liveKitCallProvider).callType, 'video');
    });

    test('resolveVideoSwitchResponse(false) clears pending only', () {
      controller.requestVideoSwitch();
      controller.resolveVideoSwitchResponse(false);
      final state = container.read(liveKitCallProvider);
      expect(state.videoSwitchPending, isFalse);
      expect(state.callType, 'audio');
    });

    test('offer + decline clears the banner, call stays audio', () {
      controller.offerVideoSwitch('Sam Rivera');
      expect(
        container.read(liveKitCallProvider).videoSwitchRequestFrom,
        'Sam Rivera',
      );
      controller.declineVideoSwitchOffer();
      final state = container.read(liveKitCallProvider);
      expect(state.videoSwitchRequestFrom, isNull);
      expect(state.callType, 'audio');
    });

    test('offer + accept clears banner and flips to video', () {
      controller.offerVideoSwitch('Sam Rivera');
      controller.acceptVideoSwitch();
      final state = container.read(liveKitCallProvider);
      expect(state.videoSwitchRequestFrom, isNull);
      expect(state.callType, 'video');
    });

    test('pending request expires after timeout (flag rollback only)', () async {
      controller.requestVideoSwitch(
        timeout: const Duration(milliseconds: 30),
      );
      expect(container.read(liveKitCallProvider).videoSwitchPending, isTrue);
      await Future<void>.delayed(const Duration(milliseconds: 90));
      final state = container.read(liveKitCallProvider);
      expect(state.videoSwitchPending, isFalse);
      expect(state.callType, 'audio');
    });

    test('double request is a no-op (single pending flag)', () {
      controller.requestVideoSwitch();
      controller.requestVideoSwitch();
      expect(container.read(liveKitCallProvider).videoSwitchPending, isTrue);
      controller.resolveVideoSwitchResponse(false);
      expect(container.read(liveKitCallProvider).videoSwitchPending, isFalse);
    });
  });
}
