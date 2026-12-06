import 'dart:ffi';

import 'package:ffi/ffi.dart';

import 'uvc_camera_api.dart';

/// Largest buffer [readNativeJson] grows to before it gives up.
const int maxNativeJsonLength = 16 * 1024 * 1024;

/// Reads the JSON a native writer copies into a caller buffer.
///
/// The writer returns the bytes written, 0 when it has nothing, or
/// UVC_ERROR_OVERFLOW when the JSON does not fit. On overflow the buffer
/// doubles, starting from [initialLength], until the JSON fits. Returns null
/// when the writer has nothing, and throws [UvcException] with
/// [UvcErrorCode.overflow] past [maxNativeJsonLength].
String? readNativeJson(
  int initialLength,
  int Function(Pointer<Uint8> buffer, int bufferLength) nativeCall,
) {
  for (
    int bufferLength = initialLength;
    bufferLength <= maxNativeJsonLength;
    bufferLength *= 2
  ) {
    final Pointer<Uint8> nativeBuffer = calloc<Uint8>(bufferLength);
    try {
      final int result = nativeCall(nativeBuffer, bufferLength);
      if (result > 0) {
        return nativeBuffer.cast<Utf8>().toDartString(length: result);
      }
      if (result != UvcErrorCode.overflow.nativeValue) return null;
    } finally {
      calloc.free(nativeBuffer);
    }
  }
  throw UvcException.fromNativeCode(
    UvcErrorCode.overflow.nativeValue,
    message: 'native JSON is larger than $maxNativeJsonLength bytes',
  );
}
