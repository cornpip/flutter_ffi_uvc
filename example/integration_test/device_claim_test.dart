// Manual test of the device claim with two real cameras.
//
// Checks that two UvcCamera instances never hold one device, that the claim
// lasts until the device is closed, and that two devices stream at once. It
// needs two UVC cameras attached, uses the first two listed, and is not part
// of CI. Not for iPadOS, which streams one camera at a time.
//
// ignore_for_file: avoid_print

import 'dart:io';

import 'package:flutter_ffi_uvc/flutter_ffi_uvc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('device claim with two cameras', (WidgetTester tester) async {
    final Stopwatch clock = Stopwatch()..start();
    void log(String message) =>
        print('[claim ${clock.elapsedMilliseconds}ms] $message');

    Future<UvcErrorCode?> openCode(UvcCamera camera, int deviceId) async {
      try {
        await camera.openUsbDevice(deviceId);
        return null;
      } on UvcException catch (error) {
        return error.code;
      }
    }

    final UvcCamera a = UvcCamera();
    final UvcCamera b = UvcCamera();
    final UvcCamera c = UvcCamera();
    try {
      expect(await a.ensureCameraPermission(), isTrue);
      final List<UvcUsbDevice> devices = await a.listUsbDevices();
      for (final UvcUsbDevice device in devices) {
        log('device ${device.deviceId}: ${device.displayName}');
      }
      expect(
        devices.length,
        greaterThanOrEqualTo(2),
        reason: 'two cameras are needed',
      );
      final int x = devices[0].deviceId;
      final int y = devices[1].deviceId;

      // One device, two instances.
      await a.openUsbDevice(x);
      expect(await openCode(b, x), UvcErrorCode.busy);
      expect(b.openedDeviceId, isNull);
      log('B busy on X while A holds it');

      // The same instance may open its own device again.
      await a.openUsbDevice(x);
      expect(a.openedDeviceId, x);
      log('A reopened X');

      // Two devices stream at once.
      await b.openUsbDevice(y);
      final UvcAutoPreviewResult startedA = await a.startPreviewAuto();
      final UvcAutoPreviewResult startedB = await b.startPreviewAuto();
      log('A preview ${startedA.mode?.label} success=${startedA.success}');
      log('B preview ${startedB.mode?.label} success=${startedB.success}');
      expect(startedA.success, isTrue);
      expect(startedB.success, isTrue);
      final int seqA = a.latestFrameSequence();
      final int seqB = b.latestFrameSequence();
      await Future<void>.delayed(const Duration(seconds: 2));
      final int framesA = a.latestFrameSequence() - seqA;
      final int framesB = b.latestFrameSequence() - seqB;
      log('frames in 2s: A=$framesA B=$framesB');
      expect(framesA, greaterThan(0));
      expect(framesB, greaterThan(0));
      expect(a.copyLatestFrame(), isNotNull);
      expect(b.copyLatestFrame(), isNotNull);

      // The claim lasts until the close has run, not until it was asked for.
      final Future<void> closing = a.closeUsbDevice();
      final UvcErrorCode? early = await openCode(c, x);
      log('C on X right after an un-awaited close of A: ${early ?? 'opened'}');
      expect(early, UvcErrorCode.busy);
      await closing;
      expect(await openCode(c, x), isNull);
      log('C opened X once A had closed it');

      // A failed busy open leaves the device the instance holds alone.
      expect(await openCode(b, x), UvcErrorCode.busy);
      expect(b.openedDeviceId, y);
      expect(b.isPreviewing, isTrue);
      log('B kept Y and its preview after a busy open of X');

      // Switching devices lets the old one go.
      await b.closeUsbDevice();
      await c.openUsbDevice(y);
      expect(c.openedDeviceId, y);
      expect(await openCode(a, x), isNull);
      log('C switched X to Y, and A could take X back');

      // Disposing lets the device go.
      await a.dispose();
      expect(await openCode(b, x), isNull);
      log('B opened X after A was disposed');
    } finally {
      await a.dispose();
      await b.dispose();
      await c.dispose();
    }
  }, skip: Platform.isIOS);
}
