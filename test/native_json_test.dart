import 'dart:convert';
import 'dart:ffi';

import 'package:flutter_ffi_uvc/flutter_ffi_uvc.dart';
import 'package:flutter_ffi_uvc/src/native_json.dart';
import 'package:flutter_test/flutter_test.dart';

/// A native writer that copies [json] the way the backends do: the bytes
/// written when it fits with room for the terminator, overflow otherwise.
int Function(Pointer<Uint8>, int) _writer(String json, List<int> calls) {
  final List<int> bytes = utf8.encode(json);
  return (Pointer<Uint8> buffer, int bufferLength) {
    calls.add(bufferLength);
    if (bytes.length >= bufferLength) return UvcErrorCode.overflow.nativeValue;
    buffer.asTypedList(bufferLength).setRange(0, bytes.length, bytes);
    return bytes.length;
  };
}

void main() {
  test('reads JSON that fits the first buffer', () {
    final List<int> calls = <int>[];
    expect(readNativeJson(64, _writer('[1,2,3]', calls)), '[1,2,3]');
    expect(calls, <int>[64]);
  });

  test('grows the buffer until the JSON fits', () {
    final List<int> calls = <int>[];
    final String json = '[${List<String>.filled(100, '"mode"').join(',')}]';
    expect(readNativeJson(64, _writer(json, calls)), json);
    expect(calls, <int>[64, 128, 256, 512, 1024]);
  });

  test('returns null when the writer has nothing', () {
    expect(readNativeJson(64, (_, _) => 0), isNull);
  });

  test('returns null on errors other than overflow', () {
    expect(
      readNativeJson(64, (_, _) => UvcErrorCode.noDevice.nativeValue),
      isNull,
    );
  });

  test('throws overflow past the largest buffer', () {
    final List<int> calls = <int>[];
    expect(
      () => readNativeJson(maxNativeJsonLength, (_, int bufferLength) {
        calls.add(bufferLength);
        return UvcErrorCode.overflow.nativeValue;
      }),
      throwsA(
        isA<UvcException>().having(
          (UvcException e) => e.code,
          'code',
          UvcErrorCode.overflow,
        ),
      ),
    );
    expect(calls, <int>[maxNativeJsonLength]);
  });
}
