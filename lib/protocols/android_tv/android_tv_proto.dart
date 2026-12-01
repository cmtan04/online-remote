import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// Bộ mã hóa/giải mã Protobuf wire format tối giản cho Android TV Remote v2.
abstract final class AndroidTvProto {
  static const int keycodeHome = 3;
  static const int keycodeBack = 4;
  static const int keycodeDpadUp = 19;
  static const int keycodeDpadDown = 20;
  static const int keycodeDpadLeft = 21;
  static const int keycodeDpadRight = 22;
  static const int keycodeDpadCenter = 23;
  static const int keycodeVolumeUp = 24;
  static const int keycodeVolumeDown = 25;
  static const int keycodePower = 26;
  static const int keycodeVolumeMute = 164;
  static const int keycodeTvInput = 178;

  static Uint8List encodeVarint(int value) {
    final out = <int>[];
    var v = value;
    while (v >= 0x80) {
      out.add((v & 0x7F) | 0x80);
      v >>= 7;
    }
    out.add(v);
    return Uint8List.fromList(out);
  }

  static ({int value, int bytesRead}) readVarint(Uint8List data, int offset) {
    var result = 0;
    var shift = 0;
    var index = offset;
    while (index < data.length) {
      final byte = data[index++];
      result |= (byte & 0x7F) << shift;
      if ((byte & 0x80) == 0) {
        return (value: result, bytesRead: index - offset);
      }
      shift += 7;
    }
    throw const FormatException('Varint chưa hoàn chỉnh.');
  }

  static Uint8List wrapLengthDelimited(List<int> body) {
    final len = encodeVarint(body.length);
    return Uint8List.fromList([...len, ...body]);
  }

  static Uint8List _fieldString(int fieldNumber, String value) {
    final bytes = utf8.encode(value);
    return _fieldBytes(fieldNumber, bytes);
  }

  static Uint8List _fieldBytes(int fieldNumber, List<int> bytes) {
    final tag = encodeVarint((fieldNumber << 3) | 2);
    final len = encodeVarint(bytes.length);
    return Uint8List.fromList([...tag, ...len, ...bytes]);
  }

  static Uint8List _fieldVarint(int fieldNumber, int value) {
    final tag = encodeVarint((fieldNumber << 3) | 0);
    final val = encodeVarint(value);
    return Uint8List.fromList([...tag, ...val]);
  }

  /// PairingMessage { protocol_version=2, status=200, pairing_request (field 10) }
  static Uint8List encodePairingRequest({
    required String serviceName,
    required String clientName,
  }) {
    final reqBody = <int>[
      ..._fieldString(1, serviceName),
      ..._fieldString(2, clientName),
    ];
    final outer = <int>[
      ..._fieldVarint(1, 2),
      ..._fieldVarint(2, 200),
      ..._fieldBytes(10, reqBody),
    ];
    return wrapLengthDelimited(outer);
  }

  /// PairingMessage { protocol_version=2, status=200, pairing_secret (field 40) }
  static Uint8List encodePairingSecret({
    required String pinHex,
    required List<int> serverNonce,
  }) {
    final normalizedPin = pinHex.trim().toUpperCase();
    final pinBytes = <int>[];
    for (var i = 0; i < normalizedPin.length; i += 2) {
      pinBytes.add(int.parse(normalizedPin.substring(i, i + 2), radix: 16));
    }
    final digest = sha256.convert([...serverNonce, ...pinBytes]).bytes;
    final secretMsg = _fieldBytes(1, digest);
    final outer = <int>[
      ..._fieldVarint(1, 2),
      ..._fieldVarint(2, 200),
      ..._fieldBytes(40, secretMsg),
    ];
    return wrapLengthDelimited(outer);
  }

  /// RemoteMessage { remote_key_inject (field 10): { key_code=1, direction=3 (SHORT) } }
  static Uint8List encodeRemoteKeyInject({
    required int keyCode,
    int direction = 3,
  }) {
    final keyInject = <int>[
      ..._fieldVarint(1, keyCode),
      ..._fieldVarint(2, direction),
    ];
    return wrapLengthDelimited(_fieldBytes(10, keyInject));
  }

  /// RemoteMessage { remote_ime_batch_edit (field 20): { ime_field_edit -> text } }
  static Uint8List encodeRemoteImeText(String text) {
    final textField = _fieldString(2, text);
    final batchEdit = _fieldBytes(3, textField);
    return wrapLengthDelimited(_fieldBytes(20, batchEdit));
  }
}
