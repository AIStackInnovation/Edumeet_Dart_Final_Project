import 'package:socket_io_client/socket_io_client.dart' as io;

import '../config.dart';
import 'api.dart';

/// Singleton Socket.IO client — ported from apps/web/src/services/socket.ts.
/// The server authenticates the handshake via `auth.token` (the JWT).
io.Socket? _socket;

io.Socket getSocket() {
  if (_socket != null) return _socket!;
  _socket = io.io(
    AppConfig.socketUrl,
    io.OptionBuilder()
        .setTransports(['websocket', 'polling'])
        .setAuth({'token': Api.token})
        .enableForceNew()
        .build(),
  );
  return _socket!;
}

/// Re-apply the latest token to the handshake and reconnect.
void refreshSocketAuth() {
  final s = _socket;
  if (s == null) return;
  s.auth = {'token': Api.token};
  if (s.connected) {
    s.disconnect();
  }
  s.connect();
}

void disconnectSocket() {
  _socket?.dispose();
  _socket = null;
}
