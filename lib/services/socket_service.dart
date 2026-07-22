import 'package:socket_io_client/socket_io_client.dart' as io;

import '../config.dart';
import 'api.dart';

/// Singleton Socket.IO client — ported from apps/web/src/services/socket.ts.
/// The server authenticates the handshake via `auth.token` (the JWT).
import 'package:flutter/foundation.dart';
import 'sound_service.dart';

io.Socket? _socket;

io.Socket getSocket() {
  if (_socket != null) return _socket!;
  _socket = io.io(
    AppConfig.socketUrl,
    io.OptionBuilder()
        .setTransports(['websocket', 'polling'])
        .setAuth({'token': Api.token})
        .enableForceNew()
        // Keep the socket alive longer so brief backgrounding (e.g. opening
        // the system screen-share picker) does NOT trigger a disconnect.
        // timeout: how long before an unresponsive connection is closed (ms)
        // reconnectionDelay: initial wait before reconnect attempt
        // reconnectionDelayMax: max wait between retries
        .setTimeout(60000)
        .setReconnectionDelay(1000)
        .setReconnectionDelayMax(5000)
        .enableReconnection()
        .build(),
  );

  // Hook global incoming events for the notification sound
  _socket!.on('chat:new-message', (data) {
    if (data == null) return;
    try {
      final senderId = data['senderId']?.toString();
      // Safely ignore if sent by self
      if (senderId != null) {
        SoundService.playNotification();
      }
    } catch (e) {
      if (kDebugMode) debugPrint('Socket notification error: $e');
    }
  });

  _socket!.on('notification', (data) {
    SoundService.playNotification();
  });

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
