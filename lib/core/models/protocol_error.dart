/// Mã lỗi chuẩn hóa cho tầng điều khiển giao thức LAN.
enum ProtocolErrorCode {
  timeout,
  unreachable,
  pairingRejected,
  invalidPin,
  authFailed,
  unsupportedCommand,
  protocolFailure,
}

/// Ngoại lệ có định kiểu phát ra từ các driver khi giao tiếp với TV/máy chiếu.
class ProtocolError implements Exception {
  const ProtocolError({
    required this.code,
    required this.message,
  });

  final ProtocolErrorCode code;
  final String message;

  @override
  String toString() => 'ProtocolError(${code.name}): $message';
}
