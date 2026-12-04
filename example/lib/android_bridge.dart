import 'package:flutter/services.dart';

class AndroidBridge {
  const AndroidBridge({
    this._channel = const MethodChannel('flutter_ffi_uvc_example/gallery'),
  });

  final MethodChannel _channel;

  Future<String?> saveImageToGallery(
    List<int> bytes, {
    required String displayName,
    String mimeType = 'image/png',
  }) {
    return _channel.invokeMethod<String>(
      'saveImageToGallery',
      <String, Object?>{
        'bytes': bytes,
        'displayName': displayName,
        'mimeType': mimeType,
      },
    );
  }

  /// Moves a finished video file into the device gallery (MediaStore).
  ///
  /// The source file is deleted after a successful copy.
  Future<String?> saveVideoToGallery(
    String path, {
    required String displayName,
    String mimeType = 'video/mp4',
  }) {
    return _channel.invokeMethod<String>(
      'saveVideoToGallery',
      <String, Object?>{
        'path': path,
        'displayName': displayName,
        'mimeType': mimeType,
      },
    );
  }
}
