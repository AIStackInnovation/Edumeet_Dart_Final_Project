// ============================================================
// EduMeet - Live class room (WebRTC mesh over Socket.IO)
// Ported from apps/web/src/pages/LiveClassRoom.tsx.
// Enrollment is enforced server-side on join.
//
// Notes on platform parity (see README):
//  - Screen share replaces the outgoing camera track with the screen track.
//    The web build composited a camera picture-in-picture into a canvas; that
//    browser-only path is replaced with a direct screen track here.
//  - Local audio-level "is speaking" highlighting was driven by the Web Audio
//    API; flutter_webrtc has no portable equivalent, so it is omitted.
//  - Browser MediaRecorder screen recording is not available natively; the
//    record controls and host approval flow are preserved and surface a notice.
// ============================================================

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:go_router/go_router.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../services/auth_provider.dart';
import '../services/courses_api.dart';
import '../services/socket_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_button.dart';
import '../widgets/spinner.dart';
import '../widgets/toast.dart';

enum _Status { connecting, prompt, waiting, prep, live, denied, ended }

const Map<String, dynamic> _rtcConfig = {
  'iceServers': [
    {'urls': 'stun:stun.l.google.com:19302'},
    {'urls': 'stun:stun1.l.google.com:19302'},
  ],
};

class _ChatMsg {
  final String id;
  final String userId;
  final String? dbUserId;
  final String senderName;
  final String message;
  final int timestamp;
  final bool isPrivate;
  final String? targetUserId;
  final String? targetName;
  _ChatMsg({
    required this.id,
    required this.userId,
    this.dbUserId,
    required this.senderName,
    required this.message,
    required this.timestamp,
    this.isPrivate = false,
    this.targetUserId,
    this.targetName,
  });
  factory _ChatMsg.fromMap(Map m) => _ChatMsg(
        id: (m['id'] ?? DateTime.now().microsecondsSinceEpoch).toString(),
        userId: (m['userId'] ?? '').toString(),
        dbUserId: m['dbUserId']?.toString(),
        senderName: (m['senderName'] ?? 'Guest').toString(),
        message: (m['message'] ?? '').toString(),
        timestamp: m['timestamp'] is int
            ? m['timestamp'] as int
            : int.tryParse('${m['timestamp']}') ??
                DateTime.now().millisecondsSinceEpoch,
        isPrivate: m['isPrivate'] == true,
        targetUserId: m['targetUserId']?.toString(),
        targetName: m['targetName']?.toString(),
      );
}

class _WaitingUser {
  final String socketId;
  final String name;
  final bool isHost;
  _WaitingUser(this.socketId, this.name, this.isHost);
}

class _RemotePeer {
  final String id;
  final String socketId;
  String displayName;
  bool isHost;
  bool? micOn;
  bool? camOn;
  bool handRaised;
  bool? isScreenSharing;
  MediaStream? stream;
  final RTCVideoRenderer renderer;
  _RemotePeer({
    required this.id,
    required this.socketId,
    required this.displayName,
    required this.isHost,
    required this.renderer,
    this.micOn,
    this.camOn,
    this.handRaised = false,
    this.isScreenSharing,
  });
}

class _FloatReaction {
  final String id;
  final String emoji;
  _FloatReaction(this.id, this.emoji);
}

class LiveClassRoom extends StatefulWidget {
  final String lectureId;
  const LiveClassRoom({super.key, required this.lectureId});

  @override
  State<LiveClassRoom> createState() => _LiveClassRoomState();
}

class _LiveClassRoomState extends State<LiveClassRoom> {
  final dynamic socket = getSocket();

  _Status _status = _Status.connecting;
  String _title = 'Live class';
  bool _isHost = false;
  LectureType _lectureType = LectureType.live;
  String _deniedReason = '';

  // connection details
  String _roomName = '';
  bool _isStreamFlag = false;
  int _scheduledMs = 0;
  int _waitTime = 0;
  int _timeLeft = 0;
  Timer? _countdownTimer;
  Timer? _autoJoinTimer;

  List<_WaitingUser> _waitingUsers = [];
  final Map<String, RTCPeerConnection> _peerConns = {};
  final List<_RemotePeer> _peers = [];
  final List<_ChatMsg> _messages = [];
  final List<_FloatReaction> _reactions = [];

  // local media
  final RTCVideoRenderer _localRenderer = RTCVideoRenderer();
  final RTCVideoRenderer _screenRenderer = RTCVideoRenderer();
  MediaStream? _localStream;
  MediaStream? _screenStream;

  // controls
  bool _micOn = true;
  bool _camOn = true;
  String _facingMode = 'user';
  bool _handRaised = false;
  bool _micLocked = false;
  bool _camLocked = false;
  bool _isScreenSharing = false;
  bool _isRecording = false;
  bool _reactionsDisabled = false;
  int _interactiveLimit = 50;
  int _streamLimit = 1000;

  // ui panels
  bool _showChat = false;
  String? _pinnedUser;
  String _chatRecipient = 'everyone';
  final TextEditingController _chatInput = TextEditingController();
  final ScrollController _chatScroll = ScrollController();

  int _lastReactionMs = 0;
  bool _signalingReady = false;
  bool _disposed = false;

  User? get _user => context.read<AuthProvider>().user;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    await _localRenderer.initialize();
    await _screenRenderer.initialize();
    _start();
  }

  @override
  void dispose() {
    _disposed = true;
    _countdownTimer?.cancel();
    _autoJoinTimer?.cancel();
    _cleanup();
    try { _localRenderer.dispose(); } catch (_) {}
    try { _screenRenderer.dispose(); } catch (_) {}
    _chatInput.dispose();
    _chatScroll.dispose();
    super.dispose();
  }

  void _safeSetState(VoidCallback fn) {
    if (!_disposed && mounted) setState(fn);
  }

  // ---------------------------------------------------------------
  // Lifecycle: access check + routing into waiting/prep/live
  // ---------------------------------------------------------------
  Future<void> _start() async {
    LectureAccess r;
    try {
      r = await LecturesApi.access(widget.lectureId);
    } on Object catch (e) {
      _safeSetState(() {
        _status = _Status.denied;
        _deniedReason = e.toString().isEmpty
            ? 'You do not have access to this class.'
            : e.toString();
      });
      return;
    }
    if (_disposed) return;

    final lec = r.lecture;
    _title = lec.title;
    _isHost = r.isHost;
    _isStreamFlag = lec.type == LectureType.stream;
    _lectureType = lec.type;
    _roomName = (lec.roomName != null && lec.roomName!.isNotEmpty)
        ? lec.roomName!
        : 'live-${widget.lectureId}';
    if (lec.scheduledAt != null) {
      _scheduledMs = lec.scheduledAt!.millisecondsSinceEpoch;
      _waitTime = _scheduledMs;
    }
    if (_lectureType == LectureType.stream) _showChat = true;

    final now = DateTime.now().millisecondsSinceEpoch;
    final isOver = lec.status == LectureStatus.ended ||
        (_scheduledMs > 0 && now - _scheduledMs > 2 * 60 * 60 * 1000);

    if (isOver) {
      _safeSetState(() => _status = _Status.ended);
    } else if (_isHost) {
      if (lec.status == LectureStatus.live) {
        _confirmJoin('live');
      } else {
        _confirmJoin('waiting');
      }
    } else if (lec.status == LectureStatus.live) {
      _confirmJoin(_isStreamFlag ? 'live' : 'waiting');
    } else if (_scheduledMs > now) {
      _confirmJoin('waiting');
    } else {
      _confirmJoin(_isStreamFlag ? 'live' : 'waiting');
    }
  }

  Future<void> _confirmJoin(String promptType) async {
    if (promptType == 'waiting') {
      socket.emit('join-waiting-room', {'roomName': _roomName});
      socket.on('waiting-room-update', (data) {
        final users = (_asMap(data)['users'] as List? ?? []);
        _safeSetState(() {
          _waitingUsers = users
              .map((u) => _WaitingUser(
                    (_asMap(u)['socketId'] ?? '').toString(),
                    (_asMap(u)['name'] ?? '').toString(),
                    _asMap(u)['isHost'] == true,
                  ))
              .toList();
        });
      });

      if (_isHost) {
        _safeSetState(() => _status = _Status.prep);
        _startCountdown();
        try {
          await [Permission.camera, Permission.microphone].request();
          final stream = await navigator.mediaDevices.getUserMedia({
            'audio': true,
            'video': true,
          });
          if (_disposed) {
            await _stopStream(stream);
            return;
          }
          _localStream = stream;
          _localRenderer.srcObject = stream;
          _safeSetState(() {});
        } catch (_) {
          toast.error('Camera/microphone permission is required.');
        }
      } else {
        _safeSetState(() => _status = _Status.waiting);
        _startCountdown();
        if (_isStreamFlag) {
          final now = DateTime.now().millisecondsSinceEpoch;
          _autoJoinTimer = Timer(
            Duration(milliseconds: (_scheduledMs - now).clamp(0, 1 << 31)),
            () => _leaveWaitingAndConnect(),
          );
          socket.on('class-started', (_) => _leaveWaitingAndConnect());
        } else {
          socket.on('user-admitted', (_) => _leaveWaitingAndConnect());
          socket.on('user-rejected', (_) {
            socket.emit('leave-waiting-room', {'roomName': _roomName});
            socket.off('waiting-room-update');
            socket.off('user-admitted');
            socket.off('user-rejected');
            _safeSetState(() {
              _status = _Status.denied;
              _deniedReason = 'The host declined your request to join.';
            });
          });
        }
      }
    } else {
      if (_isHost) {
        socket.emit('join-waiting-room', {'roomName': _roomName});
        socket.on('waiting-room-update', (data) {
          final users = (_asMap(data)['users'] as List? ?? []);
          final newUsersCount = users.where((u) => _asMap(u)['isHost'] != true).length;
          _safeSetState(() {
            final oldUsersCount = _waitingUsers.where((u) => !u.isHost).length;
            if (newUsersCount > oldUsersCount) {
              toast.info('A participant is waiting to join.');
            }
            _waitingUsers = users
                .map((u) => _WaitingUser(
                      (_asMap(u)['socketId'] ?? '').toString(),
                      (_asMap(u)['name'] ?? '').toString(),
                      _asMap(u)['isHost'] == true,
                    ))
                .toList();
          });
        });
      }
      _safeSetState(() => _status = _Status.connecting);
      _connectMediaAndSocket();
    }
  }

  void _leaveWaitingAndConnect() {
    if (_disposed) return;
    _autoJoinTimer?.cancel();
    socket.emit('leave-waiting-room', {'roomName': _roomName});
    socket.off('waiting-room-update');
    socket.off('class-started');
    socket.off('user-admitted');
    socket.off('user-rejected');
    _safeSetState(() => _status = _Status.connecting);
    _connectMediaAndSocket();
  }

  Future<void> _connectMediaAndSocket() async {
    if (_disposed) return;
    final streamViewerOnly = _isStreamFlag && !_isHost;
    if (!streamViewerOnly && _localStream == null) {
      try {
        await [Permission.camera, Permission.microphone].request();
        final stream = await navigator.mediaDevices.getUserMedia({
          'audio': true,
          'video': {'facingMode': _facingMode},
        });
        if (_disposed) {
          await _stopStream(stream);
          return;
        }
        _localStream = stream;
        _localRenderer.srcObject = stream;
      } catch (_) {
        toast.error('Camera/microphone permission is required to join.');
      }
    }
    _setupSignaling();
    socket.emit('join-room', {'roomName': _roomName});
  }

  void _setupSignaling() {
    if (_signalingReady) return;
    _signalingReady = true;

    socket.on('join-approved', (data) {
      final m = _asMap(data);
      _safeSetState(() {
        _status = _Status.live;
        if (m['interactiveLimit'] != null) {
          _interactiveLimit = _asInt(m['interactiveLimit'], _interactiveLimit);
        }
        if (m['streamLimit'] != null) {
          _streamLimit = _asInt(m['streamLimit'], _streamLimit);
        }
      });
    });
    socket.on('room-limits-updated', (data) {
      final m = _asMap(data);
      _safeSetState(() {
        if (m['interactiveLimit'] != null) {
          _interactiveLimit = _asInt(m['interactiveLimit'], _interactiveLimit);
        }
        if (m['streamLimit'] != null) {
          _streamLimit = _asInt(m['streamLimit'], _streamLimit);
        }
      });
    });
    socket.on('join-denied', (data) {
      _safeSetState(() {
        _status = _Status.denied;
        _deniedReason = (_asMap(data)['reason'] ?? '').toString();
      });
    });

    socket.on('waiting-room', (data) {
      final msg = (_asMap(data)['reason'] ?? 'Waiting for host to admit you...').toString();
      _safeSetState(() {
        _status = _Status.waiting;
        _deniedReason = msg;
      });
      socket.emit('join-waiting-room', {'roomName': _roomName});
      socket.on('user-admitted', (_) => _leaveWaitingAndConnect());
      socket.on('user-rejected', (_) {
        socket.emit('leave-waiting-room', {'roomName': _roomName});
        socket.off('waiting-room-update');
        socket.off('user-admitted');
        socket.off('user-rejected');
        _safeSetState(() {
          _status = _Status.denied;
          _deniedReason = 'The host declined your request to rejoin.';
        });
      });
    });

    socket.on('user-connected', (data) async {
      final m = _asMap(data);
      final socketId = (m['userId'] ?? '').toString();
      final dbUserId = (m['dbUserId'] ?? '').toString();
      final name = (m['displayName'] ?? 'Guest').toString();
      final remoteHost = m['isHost'] == true;
      toast.success('$name joined');
      final pc = await _createPeer(dbUserId, socketId, name, remoteHost);
      final offer = await pc.createOffer(
          {'offerToReceiveAudio': true, 'offerToReceiveVideo': true});
      await pc.setLocalDescription(offer);
      socket.emit('webrtc-offer', {
        'target': socketId,
        'offer': {'type': offer.type, 'sdp': offer.sdp},
      });
    });

    socket.on('webrtc-offer', (data) async {
      final m = _asMap(data);
      final sender = (m['sender'] ?? '').toString();
      final dbUserId = (m['dbUserId'] ?? '').toString();
      final name = (m['displayName'] ?? 'Guest').toString();
      final remoteHost = m['isHost'] == true;
      final offer = _asMap(m['offer']);
      final pc = _peerConns[sender] ??
          await _createPeer(dbUserId, sender, name, remoteHost);
      await pc.setRemoteDescription(
          RTCSessionDescription(offer['sdp']?.toString(),
              offer['type']?.toString()));
      final answer = await pc.createAnswer();
      await pc.setLocalDescription(answer);
      socket.emit('webrtc-answer', {
        'target': sender,
        'answer': {'type': answer.type, 'sdp': answer.sdp},
      });
    });

    socket.on('webrtc-answer', (data) async {
      final m = _asMap(data);
      final sender = (m['sender'] ?? '').toString();
      final answer = _asMap(m['answer']);
      final pc = _peerConns[sender];
      if (pc != null) {
        await pc.setRemoteDescription(RTCSessionDescription(
            answer['sdp']?.toString(), answer['type']?.toString()));
      }
    });

    socket.on('webrtc-candidate', (data) async {
      final m = _asMap(data);
      final sender = (m['sender'] ?? '').toString();
      final c = _asMap(m['candidate']);
      final pc = _peerConns[sender];
      if (pc != null && c['candidate'] != null) {
        try {
          await pc.addCandidate(RTCIceCandidate(
            c['candidate']?.toString(),
            c['sdpMid']?.toString(),
            _asInt(c['sdpMLineIndex'], 0),
          ));
        } catch (_) {}
      }
    });

    socket.on('user-disconnected', (data) {
      final userId = (_asMap(data)['userId'] ?? '').toString();
      final idx = _peers.indexWhere((p) => p.id == userId);
      if (idx >= 0) toast.info('${_peers[idx].displayName} left');
      _closePeer(userId);
    });

    socket.on('chat-history', (data) {
      final list = (_asMap(data)['messages'] as List? ?? []);
      _safeSetState(() {
        _messages
          ..clear()
          ..addAll(list.map((e) => _ChatMsg.fromMap(_asMap(e))));
      });
      _scrollChat();
    });
    socket.on('chat-message', (data) {
      _safeSetState(() => _messages.add(_ChatMsg.fromMap(_asMap(data))));
      _scrollChat();
    });
    socket.on('chat-error', (data) {
      toast.error((_asMap(data)['message'] ?? 'Chat error').toString());
    });
    socket.on('reaction', (data) {
      _spawnReaction((_asMap(data)['emoji'] ?? '').toString());
    });
    socket.on('reactions-toggled', (data) {
      final disabled = _asMap(data)['disabled'] == true;
      _safeSetState(() => _reactionsDisabled = disabled);
      toast.info(disabled
          ? 'Reactions have been disabled by the host.'
          : 'Reactions have been enabled by the host.');
    });
    socket.on('media-state', (data) {
      final m = _asMap(data);
      final userId = (m['userId'] ?? '').toString();
      _updatePeer(userId, (p) {
        p.micOn = m['micOn'] == true;
        p.camOn = m['camOn'] == true;
        p.isScreenSharing = m['isScreenSharing'] == true;
      });
    });
    socket.on('hand-raised', (data) {
      _updatePeer((_asMap(data)['userId'] ?? '').toString(),
          (p) => p.handRaised = true);
    });
    socket.on('hand-lowered', (data) {
      _updatePeer((_asMap(data)['userId'] ?? '').toString(),
          (p) => p.handRaised = false);
    });
    socket.on('class-ended', (_) {
      toast.info('The session has been ended.');
      _leave();
    });
    socket.on('user-kicked', (data) {
      if ((_asMap(data)['dbUserId'] ?? '').toString() == _user?.id) {
        _safeSetState(() {
          _status = _Status.denied;
          _deniedReason = 'You have been kicked from this session by the host.';
        });
      }
    });
    socket.on('user-muted', (data) {
      final m = _asMap(data);
      if ((m['dbUserId'] ?? '').toString() == _user?.id) {
        toast.error('You have been muted by the host.');
      }
    });
    socket.on('user-unmuted', (data) {
      if ((_asMap(data)['dbUserId'] ?? '').toString() == _user?.id) {
        toast.success('You have been unmuted by the host.');
      }
    });
    socket.on('force-mute', (data) {
      if (!_isHost) {
        final isGlobal = _asMap(data)['global'] == true;
        _safeSetState(() {
          _micLocked = isGlobal;
          _micOn = false;
        });
        _localStream?.getAudioTracks().forEach((t) => t.enabled = false);
        socket.emit('media-state', {
          'roomName': _roomName,
          'micOn': false,
          'camOn': _camOn,
          'isScreenSharing': _isScreenSharing,
        });
        toast.error(isGlobal
            ? 'The host has muted everyone.'
            : 'The host has muted your microphone.');
      }
    });
    socket.on('mics-unlocked', (_) {
      if (!_isHost) {
        _safeSetState(() => _micLocked = false);
        toast.success('The host has unlocked microphones.');
      }
    });
    socket.on('force-cam-off', (_) {
      if (!_isHost) {
        _safeSetState(() {
          _camLocked = true;
          _camOn = false;
        });
        _localStream?.getVideoTracks().forEach((t) => t.enabled = false);
        socket.emit('media-state', {
          'roomName': _roomName,
          'micOn': _micOn,
          'camOn': false,
          'isScreenSharing': _isScreenSharing,
        });
        toast.error('The host has turned off your camera.');
      }
    });
    socket.on('device-response', (data) {
      final m = _asMap(data);
      final type = (m['type'] ?? '').toString();
      final approved = m['approved'] == true;
      final label =
          type == 'mic' ? 'microphone' : (type == 'cam' ? 'camera' : 'recording');
      if (approved) {
        toast.success('Host approved your $label request!');
        if (type == 'mic') {
          _safeSetState(() {
            _micLocked = false;
            _micOn = true;
          });
          _localStream?.getAudioTracks().forEach((t) => t.enabled = true);
          socket.emit('media-state', {
            'roomName': _roomName,
            'micOn': true,
            'camOn': _camOn,
            'isScreenSharing': _isScreenSharing,
          });
        } else if (type == 'cam') {
          _safeSetState(() {
            _camLocked = false;
            _camOn = true;
          });
          _localStream?.getVideoTracks().forEach((t) => t.enabled = true);
          socket.emit('media-state', {
            'roomName': _roomName,
            'micOn': _micOn,
            'camOn': true,
            'isScreenSharing': _isScreenSharing,
          });
        } else if (type == 'record') {
          _toggleRecording(true);
        }
      } else {
        toast.error('Host denied your $label request.');
      }
    });
    socket.on('mic-request', (data) => _enqueueDeviceReq('mic', data));
    socket.on('cam-request', (data) => _enqueueDeviceReq('cam', data));
    socket.on('record-request', (data) => _enqueueDeviceReq('record', data));
    socket.on('screen-share-request', (data) {
      final m = _asMap(data);
      _safeSetState(() {
        _screenShareReq = _DeviceReq(
          'screen',
          (m['userId'] ?? '').toString(),
          (m['displayName'] ?? 'A participant').toString(),
        );
      });
      _maybeShowRequests();
    });
    socket.on('screen-share-response', (data) {
      if (_asMap(data)['approved'] == true) {
        toast.success('Screen share approved! Select what to share.');
        _startScreenShare();
      } else {
        toast.error('Screen share request was denied by the host.');
      }
    });
  }

  // ---------------------------------------------------------------
  // Peer connection helpers
  // ---------------------------------------------------------------
  Future<RTCPeerConnection> _createPeer(
      String remoteId, String socketId, String displayName, bool remoteHost) async {
    final existing = _peerConns[socketId];
    if (existing != null) return existing;

    final renderer = RTCVideoRenderer();
    await renderer.initialize();
    final peer = _RemotePeer(
      id: remoteId,
      socketId: socketId,
      displayName: displayName,
      isHost: remoteHost,
      renderer: renderer,
    );
    _safeSetState(() {
      if (!_peers.any((p) => p.socketId == socketId)) _peers.add(peer);
    });

    final pc = await createPeerConnection(_rtcConfig);

    final sendTrack =
        _isScreenSharing ? _screenStream?.getVideoTracks() : null;
    _localStream?.getTracks().forEach((track) {
      if (track.kind == 'video' &&
          sendTrack != null &&
          sendTrack.isNotEmpty) {
        pc.addTrack(sendTrack.first, _localStream!);
      } else {
        pc.addTrack(track, _localStream!);
      }
    });

    pc.onIceCandidate = (RTCIceCandidate c) {
      if (c.candidate != null) {
        socket.emit('webrtc-candidate', {
          'target': socketId,
          'candidate': {
            'candidate': c.candidate,
            'sdpMid': c.sdpMid,
            'sdpMLineIndex': c.sdpMLineIndex,
          },
        });
      }
    };

    pc.onAddStream = (MediaStream stream) {
      _updatePeer(socketId, (p) {
        p.stream = stream;
        p.renderer.srcObject = stream;
        p.isHost = remoteHost;
      });
    };

    pc.onTrack = (RTCTrackEvent e) {
      if (e.streams.isNotEmpty) {
        final stream = e.streams.first;
        _updatePeer(socketId, (p) {
          p.stream = stream;
          p.renderer.srcObject = stream;
          p.isHost = remoteHost;
        });
      } else if (e.track.kind == 'video') {
        // Fallback for when streams array is empty (flutter_webrtc Unified Plan bug)
        _updatePeer(socketId, (p) async {
          if (p.stream == null) {
            p.stream = await createLocalMediaStream('remote_video_fallback');
          }
          p.stream!.addTrack(e.track);
          p.renderer.srcObject = p.stream;
          p.isHost = remoteHost;
        });
      } else if (e.track.kind == 'audio') {
        _updatePeer(socketId, (p) async {
          if (p.stream == null) {
            p.stream = await createLocalMediaStream('remote_audio_fallback');
          }
          p.stream!.addTrack(e.track);
          p.isHost = remoteHost;
        });
      }
    };

    _peerConns[socketId] = pc;
    return pc;
  }

  Future<void> _closePeer(String socketId) async {
    final pc = _peerConns.remove(socketId);
    await pc?.close();
    final idx = _peers.indexWhere((p) => p.socketId == socketId);
    if (idx >= 0) {
      final peer = _peers[idx];
      _safeSetState(() => _peers.removeAt(idx));
      try {
        peer.renderer.srcObject = null;
        await peer.renderer.dispose();
      } catch (_) {}
    }
  }

  void _updatePeer(String socketId, void Function(_RemotePeer) fn) {
    final idx = _peers.indexWhere((p) => p.socketId == socketId);
    if (idx >= 0) {
      _safeSetState(() => fn(_peers[idx]));
    }
  }

  // ---------------------------------------------------------------
  // Cleanup
  // ---------------------------------------------------------------
  Future<void> _cleanup() async {
    if (_roomName.isNotEmpty) {
      socket.emit('leave-room', {'roomName': _roomName});
      socket.emit('leave-waiting-room', {'roomName': _roomName});
    }
    for (final pc in _peerConns.values) {
      await pc.close();
    }
    _peerConns.clear();
    for (final p in _peers) {
      try {
        p.renderer.srcObject = null;
        await p.renderer.dispose();
      } catch (_) {}
    }
    await _stopStream(_localStream);
    _localStream = null;
    await _stopStream(_screenStream);
    _screenStream = null;
    for (final ev in const [
      'join-approved', 'join-denied', 'user-connected', 'webrtc-offer',
      'webrtc-answer', 'webrtc-candidate', 'user-disconnected', 'chat-history',
      'chat-message', 'chat-error', 'reaction', 'reactions-toggled',
      'media-state', 'hand-raised', 'hand-lowered', 'class-ended', 'user-kicked',
      'user-muted', 'user-unmuted', 'force-mute', 'mics-unlocked',
      'force-cam-off', 'device-response', 'mic-request', 'cam-request',
      'record-request', 'screen-share-request', 'screen-share-response',
      'waiting-room-update', 'class-started', 'user-admitted', 'user-rejected',
      'room-limits-updated',
    ]) {
      socket.off(ev);
    }
  }

  Future<void> _stopStream(MediaStream? s) async {
    if (s == null) return;
    for (final t in s.getTracks()) {
      await t.stop();
    }
    await s.dispose();
  }

  // ---------------------------------------------------------------
  // Controls
  // ---------------------------------------------------------------
  Future<void> _ensureMediaStream() async {
    if (_localStream != null || _disposed) return;
    try {
      await [Permission.camera, Permission.microphone].request();
      final stream = await navigator.mediaDevices.getUserMedia({
        'audio': true,
        'video': {'facingMode': _facingMode},
      });
      if (_disposed) {
        await _stopStream(stream);
        return;
      }
      _safeSetState(() {
        _localStream = stream;
        _localRenderer.srcObject = stream;
      });
      // Update tracks based on current UI state
      _localStream?.getAudioTracks().forEach((t) => t.enabled = _micOn && !_micLocked);
      _localStream?.getVideoTracks().forEach((t) => t.enabled = _camOn && !_camLocked);
      
      // Add to existing peers
      for (final pc in _peerConns.values) {
        _localStream?.getTracks().forEach((track) => pc.addTrack(track, _localStream!));
      }
    } catch (_) {
      toast.error('Failed to access camera/mic');
    }
  }

  void _toggleMic() async {
    if (_micLocked) {
      toast.info('Requesting host to unlock your microphone...');
      socket.emit('mic-request', {'roomName': _roomName});
      return;
    }
    await _ensureMediaStream();
    final next = !_micOn;
    _safeSetState(() => _micOn = next);
    _localStream?.getAudioTracks().forEach((t) => t.enabled = next);
    socket.emit('media-state', {
      'roomName': _roomName,
      'micOn': next,
      'camOn': _camOn,
      'isScreenSharing': _isScreenSharing,
    });
  }

  void _toggleCam() async {
    if (_camLocked) {
      toast.info('Requesting host to unlock your camera...');
      socket.emit('cam-request', {'roomName': _roomName});
      return;
    }
    await _ensureMediaStream();
    final next = !_camOn;
    _safeSetState(() => _camOn = next);
    _localStream?.getVideoTracks().forEach((t) => t.enabled = next);
    socket.emit('media-state', {
      'roomName': _roomName,
      'micOn': _micOn,
      'camOn': next,
      'isScreenSharing': _isScreenSharing,
    });
  }

  Future<void> _switchCamera() async {
    if (!_camOn || _camLocked) return;
    final track = _localStream?.getVideoTracks();
    if (track == null || track.isEmpty) return;
    try {
      await Helper.switchCamera(track.first);
      _facingMode = _facingMode == 'user' ? 'environment' : 'user';
    } catch (_) {
      toast.error('Could not switch camera');
    }
  }

  void _toggleHand() {
    final next = !_handRaised;
    _safeSetState(() => _handRaised = next);
    socket.emit(next ? 'raise-hand' : 'lower-hand', {'roomName': _roomName});
  }

  void _sendReaction(String emoji) {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - _lastReactionMs < 1000) {
      toast.error('Wait a moment before reacting again');
      return;
    }
    _lastReactionMs = now;
    _spawnReaction(emoji);
    socket.emit('reaction', {'roomName': _roomName, 'emoji': emoji});
  }

  void _spawnReaction(String emoji) {
    if (emoji.isEmpty) return;
    final id = now36();
    _safeSetState(() => _reactions.add(_FloatReaction(id, emoji)));
    Timer(const Duration(milliseconds: 2600), () {
      _safeSetState(() => _reactions.removeWhere((r) => r.id == id));
    });
  }

  void _sendChat() {
    final msg = _chatInput.text.trim();
    if (msg.isEmpty) return;
    final target =
        _isHost && _chatRecipient != 'everyone' ? _chatRecipient : null;
    socket.emit('chat-message', {
      'roomName': _roomName,
      'message': msg,
      if (target != null) 'targetUserId': target,
    });
    _chatInput.clear();
  }

  void _scrollChat() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_chatScroll.hasClients) {
        _chatScroll.animateTo(
          _chatScroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _startScreenShare() async {
    try {
      final stream = await navigator.mediaDevices.getDisplayMedia({
        'video': true,
        'audio': false,
      });
      _screenStream = stream;
      _screenRenderer.srcObject = stream;
      final screenTrack = stream.getVideoTracks().first;
      screenTrack.onEnded = () => _stopScreenShare();
      _safeSetState(() => _isScreenSharing = true);
      socket.emit('media-state', {
        'roomName': _roomName,
        'micOn': _micOn,
        'camOn': _camOn,
        'isScreenSharing': true,
      });
      for (final pc in _peerConns.values) {
        final senders = await pc.getSenders();
        for (final s in senders) {
          if (s.track?.kind == 'video') {
            await s.replaceTrack(screenTrack);
          }
        }
      }
    } catch (_) {
      toast.error('Could not share screen');
    }
  }

  Future<void> _stopScreenShare() async {
    await _stopStream(_screenStream);
    _screenStream = null;
    _screenRenderer.srcObject = null;
    final camTrack = _localStream?.getVideoTracks();
    if (camTrack != null && camTrack.isNotEmpty) {
      for (final pc in _peerConns.values) {
        final senders = await pc.getSenders();
        for (final s in senders) {
          if (s.track?.kind == 'video') {
            await s.replaceTrack(camTrack.first);
          }
        }
      }
    }
    _safeSetState(() => _isScreenSharing = false);
    socket.emit('media-state', {
      'roomName': _roomName,
      'micOn': _micOn,
      'camOn': _camOn,
      'isScreenSharing': false,
    });
  }

  void _muteAll() {
    Navigator.pop(context);
    if (_isHost) {
      socket.emit('mute-everyone', {'roomName': _roomName});
      toast.success('Muted all participants');
    }
  }

  void _unlockMics() {
    Navigator.pop(context);
    if (_isHost) {
      socket.emit('unlock-mics', {'roomName': _roomName});
      toast.success('Unlocked all microphones');
    }
  }

  void _camOffEveryone() {
    Navigator.pop(context);
    if (_isHost) {
      socket.emit('cam-off-everyone', {'roomName': _roomName});
    }
  }

  void _toggleRecording([bool force = false]) {
    if (!_isHost && !_isRecording && !force) {
      toast.info('Requesting host permission to record...');
      socket.emit('record-request', {'roomName': _roomName});
      return;
    }
    _safeSetState(() => _isRecording = !_isRecording);
    if (_isRecording) {
      toast.success('Recording started');
    } else {
      toast.info('Recording saved. (Simulated)');
    }
  }

  void _handleModerate(String targetDbUserId, String action, [int? durationMs]) {
    socket.emit('moderate-user', {
      'roomName': _roomName,
      'targetDbUserId': targetDbUserId,
      'action': action,
      if (durationMs != null) 'durationMs': durationMs,
    });
    _safeSetState(() => _modMenuFor = null);
    toast.success(action == 'kick'
        ? 'Kicked user successfully.'
        : action == 'unmute'
            ? 'Unmuted user successfully.'
            : 'Muted user successfully.');
  }

  Future<void> _leave() async {
    await _cleanup();
    if (mounted) context.go('/');
  }

  Future<void> _endForAll() async {
    socket.emit('end-class', {'roomName': _roomName});
    try {
      await LecturesApi.end(widget.lectureId);
    } catch (_) {}
    await _leave();
  }

  Future<void> _goLiveNow() async {
    if (_lectureType == LectureType.stream) {
      socket.emit('leave-waiting-room', {'roomName': _roomName});
      socket.off('waiting-room-update');
    }
    _safeSetState(() => _status = _Status.connecting);
    try {
      await LecturesApi.goLive(widget.lectureId);
    } catch (_) {}
    _setupSignaling();
    socket.emit('join-room', {'roomName': _roomName});
  }

  // device + screen request queues
  final List<_DeviceReq> _deviceReqs = [];
  _DeviceReq? _screenShareReq;
  _ModTarget? _modMenuFor;

  bool _isShowingReqDialog = false;

  void _enqueueDeviceReq(String type, dynamic data) {
    final m = _asMap(data);
    _safeSetState(() => _deviceReqs.add(_DeviceReq(
          type,
          (m['userId'] ?? '').toString(),
          (m['displayName'] ?? 'A participant').toString(),
        )));
    _maybeShowRequests();
  }

  // ---------------------------------------------------------------
  // Countdown
  // ---------------------------------------------------------------
  void _startCountdown() {
    _countdownTimer?.cancel();
    if (_waitTime <= 0) return;
    void tick() {
      final remaining = ((_waitTime - DateTime.now().millisecondsSinceEpoch) /
              1000)
          .floor();
      _safeSetState(() => _timeLeft = remaining < 0 ? 0 : remaining);
    }

    tick();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) => tick());
  }

  String get _mmss {
    final mins = (_timeLeft ~/ 60).toString().padLeft(2, '0');
    final secs = (_timeLeft % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  // ---------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    switch (_status) {
      case _Status.denied:
        return _centeredCard(
          emoji: '\u{1F512}',
          title: 'Access denied',
          body: _deniedReason.isEmpty
              ? 'You are not enrolled in this course.'
              : _deniedReason,
          action: Column(
            children: [
              AppButton(
                onPressed: () => context.go('/catalog'),
                child: const Text('Browse Catalog'),
              ),
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: () {
                  _safeSetState(() => _status = _Status.connecting);
                  _connectMediaAndSocket();
                },
                child: const Text('Rejoin Waiting Room'),
              ),
            ],
          ),
        );
      case _Status.ended:
        return _centeredCard(
          emoji: '\u{1F44B}',
          title: 'Class ended',
          body: 'Thanks for joining! See you next time.',
          action: AppButton(
            onPressed: () => context.go('/library'),
            child: const Text('Back to library'),
          ),
        );
      case _Status.connecting:
        return const Scaffold(
          backgroundColor: AppColors.canvas,
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Spinner(size: 32),
                SizedBox(height: 16),
                Text('Connecting to session...',
                    style: TextStyle(
                        color: AppColors.ink600, fontWeight: FontWeight.w500)),
              ],
            ),
          ),
        );
      case _Status.waiting:
        return _waitingScreen();
      case _Status.prep:
        return _prepScreen();
      case _Status.live:
        return _liveScreen();
      case _Status.prompt:
        return const SizedBox.shrink();
    }
  }

  static const Color _bgDark = Color(0xFF0F172A);

  Widget _waitingScreen() {
    final others = _waitingUsers.where((u) => !u.isHost).length;
    final hostInWaiting = _waitingUsers.any((u) => u.isHost);
    final isStream = _lectureType == LectureType.stream;
    return Scaffold(
      backgroundColor: _bgDark,
      body: SafeArea(
        child: Column(
          children: [
            _roomHeader(
              tag: 'WAITING ROOM',
              tagColor: AppColors.orange,
              trailing: isStream
                  ? _countdownPill('Host will be live in')
                  : null,
            ),
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('\u{231B}',
                          style: TextStyle(fontSize: 56)),
                      const SizedBox(height: 16),
                      Text(
                        isStream ? 'Starts in $_mmss' : 'Waiting for Host',
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 26,
                            fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        isStream
                            ? 'The class will begin automatically when the timer reaches zero.'
                            : 'Please wait until the host admits you into the session.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white60),
                      ),
                      const SizedBox(height: 20),
                      if (hostInWaiting)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 8),
                          decoration: BoxDecoration(
                            color: AppColors.green500.withOpacity(0.18),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: const Text('Host is preparing the stream',
                              style: TextStyle(
                                  color: AppColors.green500,
                                  fontWeight: FontWeight.w600)),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Text('\u{1F465} $others student(s) waiting',
                      style: const TextStyle(color: Colors.white54)),
                  const SizedBox(height: 12),
                  AppButton(
                    variant: ButtonVariant.secondary,
                    onPressed: () => context.go('/catalog'),
                    child: const Text('Leave'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _prepScreen() {
    final others = _waitingUsers.where((u) => !u.isHost).length;
    return Scaffold(
      backgroundColor: _bgDark,
      body: SafeArea(
        child: Column(
          children: [
            _roomHeader(
              tag: 'PREPARING',
              tagColor: AppColors.orange,
              trailing: _countdownPill('Going live in'),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.xl),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Container(color: Colors.black),
                      if (_camOn)
                        RTCVideoView(_localRenderer,
                            mirror: true,
                            objectFit: RTCVideoViewObjectFit
                                .RTCVideoViewObjectFitContain)
                      else
                        _cameraOffPlaceholder(_user?.name ?? 'H'),
                      Positioned(
                        left: 16,
                        bottom: 12,
                        child: Text('\u2B50 ${_user?.name ?? 'You'} (Host)',
                            style: const TextStyle(
                                color: Colors.white70,
                                fontWeight: FontWeight.w500)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Text('\u{1F465} $others student(s) waiting',
                style: const TextStyle(color: Colors.white54)),
            const SizedBox(height: 8),
            _controlsBar(
              children: [
                _miniControl(_micOn, Icons.mic, Icons.mic_off, 'Mic', _toggleMic),
                _miniControl(
                    _camOn, Icons.videocam, Icons.videocam_off, 'Cam', _toggleCam),
                _miniControl(true, Icons.cameraswitch, Icons.cameraswitch,
                    'Flip', _switchCamera),
              ],
              trailing: Row(
                children: [
                  AppButton(
                    size: ButtonSize.sm,
                    onPressed: _goLiveNow,
                    child: const Text('\u{1F680} Go Live Now'),
                  ),
                  const SizedBox(width: 8),
                  AppButton(
                    size: ButtonSize.sm,
                    variant: ButtonVariant.danger,
                    onPressed: _leave,
                    child: const Text('Leave'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _liveScreen() {
    final isStreamMode = _lectureType == LectureType.stream;
    final isStreamViewer = isStreamMode && !_isHost;
    final visiblePeers =
        _peers.where((p) => !isStreamMode || p.isHost).toList();

    return Scaffold(
      backgroundColor: _bgDark,
      body: SafeArea(
        child: Column(
          children: [
            _liveHeader(isStreamMode),
            Expanded(
              child: Row(
                children: [
                  Expanded(
                    child: Stack(
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(12),
                          child: isStreamMode
                              ? _streamTheater(visiblePeers)
                              : _galleryGrid(visiblePeers),
                        ),
                        ..._reactions.map(_floatingReaction),
                      ],
                    ),
                  ),
                  if (_showChat) _chatPanel(),
                ],
              ),
            ),
            _liveControls(isStreamViewer),
          ],
        ),
      ),
    );
  }

  Widget _galleryGrid(List<_RemotePeer> visiblePeers) {
    final tiles = <Widget>[
      _localTile(),
      ...visiblePeers.map(_remoteTile),
    ];
    final count = tiles.length;

    // Handle Pinned User Layout
    if (_pinnedUser != null) {
      final isLocalPinned = _pinnedUser == 'local';
      final pinnedIdx = isLocalPinned ? -1 : visiblePeers.indexWhere((p) => p.id == _pinnedUser);
      
      if (isLocalPinned || pinnedIdx != -1) {
        final pinnedTile = isLocalPinned ? _localTile(big: true) : _remoteTile(visiblePeers[pinnedIdx], big: true);
        final otherTiles = isLocalPinned 
            ? visiblePeers.map(_remoteTile).toList()
            : [
                _localTile(),
                ...visiblePeers.where((p) => p.id != _pinnedUser).map(_remoteTile)
              ];

        final isPortrait = MediaQuery.of(context).orientation == Orientation.portrait;
        if (isPortrait) {
          return Column(
            children: [
              Expanded(flex: 4, child: pinnedTile),
              if (otherTiles.isNotEmpty)
                Container(
                  height: 120,
                  margin: const EdgeInsets.only(top: 12),
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: otherTiles.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 12),
                    itemBuilder: (_, i) => SizedBox(width: 100, child: otherTiles[i]),
                  ),
                ),
            ],
          );
        } else {
          return Row(
            children: [
              Expanded(flex: 4, child: pinnedTile),
              if (otherTiles.isNotEmpty)
                Container(
                  width: 160,
                  margin: const EdgeInsets.only(left: 12),
                  child: ListView.separated(
                    scrollDirection: Axis.vertical,
                    itemCount: otherTiles.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (_, i) => SizedBox(height: 120, child: otherTiles[i]),
                  ),
                ),
            ],
          );
        }
      } else {
        // Pinned user is gone, clear it
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _safeSetState(() => _pinnedUser = null);
        });
      }
    }

    // Regular dynamic grid
    final isPortrait = MediaQuery.of(context).orientation == Orientation.portrait;

    if (count == 1) {
      return tiles[0];
    } else if (count == 2) {
      if (isPortrait) {
        return Column(
          children: [
            Expanded(child: tiles[0]),
            const SizedBox(height: 12),
            Expanded(child: tiles[1]),
          ],
        );
      } else {
        return Row(
          children: [
            Expanded(child: tiles[0]),
            const SizedBox(width: 12),
            Expanded(child: tiles[1]),
          ],
        );
      }
    } else if (count == 3) {
      if (isPortrait) {
        return Column(
          children: [
            Expanded(flex: 5, child: tiles[0]),
            const SizedBox(height: 12),
            Expanded(
              flex: 4,
              child: Row(
                children: [
                  Expanded(child: tiles[1]),
                  const SizedBox(width: 12),
                  Expanded(child: tiles[2]),
                ],
              ),
            ),
          ],
        );
      } else {
        return Row(
          children: [
            Expanded(flex: 5, child: tiles[0]),
            const SizedBox(width: 12),
            Expanded(
              flex: 4,
              child: Column(
                children: [
                  Expanded(child: tiles[1]),
                  const SizedBox(height: 12),
                  Expanded(child: tiles[2]),
                ],
              ),
            ),
          ],
        );
      }
    } else {
      final cols = count <= 4 ? 2 : (isPortrait ? 2 : 3);
      final aspect = isPortrait ? 0.8 : 1.33;
      return GridView.count(
        crossAxisCount: cols,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: aspect,
        children: tiles,
      );
    }
  }

  Widget _streamTheater(List<_RemotePeer> visiblePeers) {
    Widget stage;
    if (_isHost) {
      stage = _localTile(big: true);
    } else {
      final host = visiblePeers.where((p) => p.isHost).toList();
      if (host.isNotEmpty) {
        stage = _remoteTile(host.first, big: true);
      } else {
        stage = Container(
          decoration: BoxDecoration(
            color: Colors.black,
            borderRadius: BorderRadius.circular(AppRadius.xl),
          ),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('\u{1F4FA}', style: TextStyle(fontSize: 48)),
                const SizedBox(height: 12),
                const Text('Waiting for host to start the stream...',
                    style: TextStyle(
                        color: Colors.white70,
                        fontWeight: FontWeight.w600)),
                const SizedBox(height: 12),
                _countdownPill('Host will be live in'),
              ],
            ),
          ),
        );
      }
    }
    return Column(
      children: [
        Expanded(child: stage),
        if (!_isHost && !_reactionsDisabled) ...[
          const SizedBox(height: 10),
          _reactionBar(const ['\u{1F44D}', '\u2764\uFE0F', '\u{1F602}', '\u{1F389}', '\u{1F914}', '\u{1F525}']),
        ],
        if (!_isHost && _reactionsDisabled)
          const Padding(
            padding: EdgeInsets.only(top: 10),
            child: Text('Reactions are disabled',
                style: TextStyle(color: Colors.white38, fontSize: 12)),
          ),
      ],
    );
  }

  Widget _localTile({bool big = false}) {
    final showScreen = _isScreenSharing;
    return _Tile(
      label: '${_user?.name ?? 'You'} ${_isHost ? '(Host)' : '(Student)'}',
      isHost: _isHost,
      micOn: _micOn,
      camOn: _camOn || showScreen,
      handRaised: _handRaised,
      isPinned: _pinnedUser == 'local',
      onPin: () => _safeSetState(() => _pinnedUser = _pinnedUser == 'local' ? null : 'local'),
      child: showScreen
          ? RTCVideoView(_screenRenderer,
              objectFit:
                  RTCVideoViewObjectFit.RTCVideoViewObjectFitContain)
          : (_camOn
              ? RTCVideoView(_localRenderer,
                  mirror: true,
                  objectFit:
                      RTCVideoViewObjectFit.RTCVideoViewObjectFitCover)
              : _cameraOffPlaceholder(_user?.name ?? 'Y')),
      presenting: showScreen,
    );
  }

  Widget _remoteTile(_RemotePeer p, {bool big = false}) {
    final camOn = p.camOn != false;
    return _Tile(
      label: '${p.displayName} ${p.isHost ? '(Host)' : '(Student)'}',
      isHost: p.isHost,
      micOn: p.micOn != false,
      camOn: camOn,
      handRaised: p.handRaised,
      isPinned: _pinnedUser == p.id,
      onPin: () => _safeSetState(() => _pinnedUser = _pinnedUser == p.id ? null : p.id),
      child: camOn
          ? RTCVideoView(p.renderer,
              objectFit: p.isScreenSharing == true 
                  ? RTCVideoViewObjectFit.RTCVideoViewObjectFitContain
                  : RTCVideoViewObjectFit.RTCVideoViewObjectFitCover)
          : _cameraOffPlaceholder(p.displayName),
      presenting: p.isScreenSharing == true,
    );
  }

  Widget _cameraOffPlaceholder(String name) {
    return Container(
      color: const Color(0xFF1E293B),
      child: Center(
        child: Container(
          width: 72,
          height: 72,
          decoration: const BoxDecoration(
            gradient: kBrandGradient,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: Text(
            (name.isNotEmpty ? name[0] : 'U').toUpperCase(),
            style: const TextStyle(
                color: Colors.white,
                fontSize: 28,
                fontWeight: FontWeight.w700),
          ),
        ),
      ),
    );
  }

  Widget _floatingReaction(_FloatReaction r) {
    return Positioned(
      bottom: 20,
      left: 0,
      right: 0,
      child: IgnorePointer(
        child: TweenAnimationBuilder<double>(
          key: ValueKey(r.id),
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 2400),
          builder: (_, t, child) => Opacity(
            opacity: (1 - t).clamp(0.0, 1.0),
            child: Transform.translate(
              offset: Offset(0, -160 * t),
              child: child,
            ),
          ),
          child: Center(
            child: Text(r.emoji, style: const TextStyle(fontSize: 40)),
          ),
        ),
      ),
    );
  }

  Widget _reactionBar(List<String> emojis) {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.06),
        borderRadius: BorderRadius.circular(AppRadius.xl),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final e in emojis)
            InkWell(
              onTap: () => _sendReaction(e),
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Text(e, style: const TextStyle(fontSize: 20)),
              ),
            ),
        ],
      ),
    );
  }

  // ---- Headers ----
  Widget _roomHeader(
      {required String tag, required Color tagColor, Widget? trailing}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: const BoxDecoration(
        color: Color(0xCC0F172A),
        border: Border(bottom: BorderSide(color: Colors.white10)),
      ),
      child: Row(
        children: [
          _pulseTag(tag, tagColor),
          const SizedBox(width: 12),
          Expanded(
            child: Text(_title,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    color: Colors.white, fontWeight: FontWeight.w600)),
          ),
          if (trailing != null) trailing,
        ],
      ),
    );
  }

  Widget _liveHeader(bool isStreamMode) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: const BoxDecoration(
        color: Color(0xCC0F172A),
        border: Border(bottom: BorderSide(color: Colors.white10)),
      ),
      child: Row(
        children: [
          _pulseTag(isStreamMode ? 'STREAMING' : 'LIVE', AppColors.red500),
          const SizedBox(width: 12),
          Expanded(
            child: Text(_title,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    color: Colors.white, fontWeight: FontWeight.w600)),
          ),
          if (!(isStreamMode && !_isHost))
            _participantsButton(),
          IconButton(
            tooltip: 'Chat',
            onPressed: () => _safeSetState(() => _showChat = !_showChat),
            icon: const Icon(Icons.chat_bubble_outline, color: Colors.white70),
          ),
        ],
      ),
    );
  }

  Widget _participantsButton() {
    final waitingCount = _waitingUsers.where((u) => !u.isHost).length;
    return PopupMenuButton<String>(
      tooltip: 'Participants',
      color: Colors.white,
      itemBuilder: (_) {
        final items = <PopupMenuEntry<String>>[];
        if (_isHost && _lectureType != LectureType.stream) {
          items.add(PopupMenuItem(
            enabled: false,
            child: Row(
              children: [
                Expanded(
                    child: TextButton(
                        onPressed: _muteAll,
                        child: const Text('Mute All'))),
                Expanded(
                    child: TextButton(
                        onPressed: _unlockMics,
                        child: const Text('Unlock'))),
                Expanded(
                    child: TextButton(
                        onPressed: _camOffEveryone,
                        child: const Text('Cams Off'))),
              ],
            ),
          ));
          final waiting =
              _waitingUsers.where((u) => !u.isHost).toList();
          for (final wu in waiting) {
            items.add(PopupMenuItem(
              enabled: false,
              child: Row(
                children: [
                  Expanded(child: Text(wu.name)),
                  TextButton(
                    onPressed: () {
                        Navigator.pop(context);
                        socket.emit('admit-user',
                            {'roomName': _roomName, 'targetSocketId': wu.socketId});
                        _safeSetState(() {
                          _waitingUsers.removeWhere((u) => u.socketId == wu.socketId);
                        });
                        toast.info('Admitted ${wu.name}. Waiting for them to connect...');
                    },
                    child: const Text('Admit'),
                  ),
                  TextButton(
                    onPressed: () {
                        Navigator.pop(context);
                        socket.emit('reject-user',
                            {'roomName': _roomName, 'targetSocketId': wu.socketId});
                        _safeSetState(() {
                          _waitingUsers.removeWhere((u) => u.socketId == wu.socketId);
                        });
                    },
                    child: const Text('Reject'),
                  ),
                ],
              ),
            ));
          }
        }
        items.add(PopupMenuItem(
          enabled: false,
          child: Text('You ${_isHost ? '(Host)' : ''} ${_handRaised ? '\u270B' : ''}'),
        ));
        for (final p in _peers) {
          items.add(PopupMenuItem(
            enabled: false,
            child: Row(
              children: [
                Expanded(
                    child: Text(
                        '${p.displayName} ${p.isHost ? '(Host)' : ''} ${p.handRaised ? '\u270B' : ''}')),
                if (_isHost && !p.isHost) ...[
                  IconButton(
                    iconSize: 18,
                    onPressed: () {
                        Navigator.pop(context);
                        socket.emit('force-mute-user', {'targetUserId': p.socketId});
                        _updatePeer(p.socketId, (peer) => peer.micOn = false);
                        toast.success('Muted ${p.displayName}');
                    },
                    icon: Icon(
                        p.micOn != false ? Icons.mic : Icons.mic_off,
                        color: p.micOn != false
                            ? AppColors.ink600
                            : AppColors.red500),
                  ),
                  IconButton(
                    iconSize: 18,
                    onPressed: () {
                        Navigator.pop(context);
                        socket.emit('force-cam-off', {'targetUserId': p.socketId});
                        _updatePeer(p.socketId, (peer) => peer.camOn = false);
                        toast.success('Turned off camera for ${p.displayName}');
                    },
                    icon: Icon(
                        p.camOn != false
                            ? Icons.videocam
                            : Icons.videocam_off,
                        color: p.camOn != false
                            ? AppColors.ink600
                            : AppColors.red500),
                  ),
                  IconButton(
                    iconSize: 18,
                    onPressed: () {
                        Navigator.pop(context);
                        socket.emit('kick-user-by-socket',
                            {'roomName': _roomName, 'targetSocketId': p.socketId});
                    },
                    icon: const Icon(Icons.person_remove,
                        color: AppColors.red500),
                  ),
                ],
              ],
            ),
          ));
        }
        return items;
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                const Icon(Icons.people_outline, color: Colors.white70),
                if (waitingCount > 0)
                  Positioned(
                    right: -2,
                    top: -2,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: const BoxDecoration(
                        color: AppColors.red500,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 8),
            Text('${_peers.length + 1} in call',
                style: const TextStyle(color: Colors.white60, fontSize: 13)),
          ],
        ),
      ),
    );
  }

  Widget _pulseTag(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.9),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: const BoxDecoration(
                color: Colors.white, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(label,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }

  Widget _countdownPill(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.1),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: Colors.white10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label,
              style: const TextStyle(color: Colors.white60, fontSize: 11)),
          const SizedBox(width: 8),
          Text(_mmss,
              style: const TextStyle(
                  color: AppColors.orange,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  fontFeatures: [FontFeature.tabularFigures()])),
        ],
      ),
    );
  }

  // ---- Controls bar ----
  Widget _controlsBar({required List<Widget> children, Widget? trailing}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: const BoxDecoration(
        color: Color(0xE60F172A),
        border: Border(top: BorderSide(color: Colors.white10)),
      ),
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: children),
            ),
          ),
          if (trailing != null) trailing,
        ],
      ),
    );
  }

  Widget _liveControls(bool isStreamViewer) {
    final children = <Widget>[];
    if (isStreamViewer) {
      children.add(_miniControl(
          true, Icons.chat_bubble, Icons.chat_bubble, 'Chat',
          () => _safeSetState(() => _showChat = !_showChat)));
      children.add(_miniControl(_isRecording, Icons.fiber_manual_record,
          Icons.fiber_manual_record, _isRecording ? 'Stop Rec' : 'Record', () {
        if (_isRecording) {
          _toggleRecording();
        } else {
          _showRecordConfirm();
        }
      }));
    } else {
      children.add(_miniControl(
          _micOn, Icons.mic, Icons.mic_off, 'Mic', _toggleMic));
      children.add(_miniControl(
          _camOn, Icons.videocam, Icons.videocam_off, 'Cam', _toggleCam));
      children.add(_miniControl(true, Icons.cameraswitch, Icons.cameraswitch,
          'Flip', _switchCamera));
      if (_isHost) {
        children.add(_miniControl(_isScreenSharing, Icons.present_to_all,
            Icons.present_to_all, 'Present',
            _isScreenSharing ? _stopScreenShare : _startScreenShare));
        children.add(_miniControl(_isRecording, Icons.fiber_manual_record,
            Icons.fiber_manual_record, _isRecording ? 'Stop Rec' : 'Record',
            _toggleRecording));
        children.add(_miniControl(!_reactionsDisabled, Icons.celebration,
            Icons.block, _reactionsDisabled ? 'Enable' : 'Disable', () {
          socket.emit('toggle-reactions',
              {'roomName': _roomName, 'disabled': !_reactionsDisabled});
        }));
      } else {
        if (_user?.role != Role.teacher) {
          children.add(_miniControl(_handRaised, Icons.back_hand,
              Icons.back_hand, 'Hand', _toggleHand));
        }
        children.add(_miniControl(_isScreenSharing, Icons.present_to_all,
            Icons.present_to_all, 'Present', () {
          if (_isScreenSharing) {
            _stopScreenShare();
          } else {
            socket.emit('screen-share-request', {'roomName': _roomName});
          }
        }));
        children.add(_miniControl(_isRecording, Icons.fiber_manual_record,
            Icons.fiber_manual_record, _isRecording ? 'Stop Rec' : 'Record', () {
          if (_isRecording) {
            _toggleRecording();
          } else {
            _showRecordConfirm();
          }
        }));
        if (!_reactionsDisabled) {
          children.add(Padding(
            padding: const EdgeInsets.only(left: 8),
            child: _reactionBar(const [
              '\u{1F44D}', '\u2764\uFE0F', '\u{1F602}', '\u{1F389}', '\u{1F914}'
            ]),
          ));
        }
      }
    }
    return _controlsBar(
      children: children,
      trailing: AppButton(
        size: ButtonSize.sm,
        variant: ButtonVariant.danger,
        onPressed: _isHost ? _showLeaveOptions : _leave,
        child: const Text('Leave'),
      ),
    );
  }

  Widget _miniControl(bool active, IconData on, IconData off, String label,
      VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        child: Container(
          width: 60,
          height: 56,
          decoration: BoxDecoration(
            color: active
                ? Colors.white.withOpacity(0.15)
                : AppColors.red500.withOpacity(0.85),
            borderRadius: BorderRadius.circular(AppRadius.xl),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(active ? on : off, color: Colors.white, size: 20),
              const SizedBox(height: 2),
              Text(label,
                  style: const TextStyle(
                      color: Colors.white70, fontSize: 10)),
            ],
          ),
        ),
      ),
    );
  }

  // ---- Chat panel ----
  Widget _chatPanel() {
    return Container(
      width: 320,
      color: AppColors.surface,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: AppColors.line)),
            ),
            child: Row(
              children: [
                const Text('Class chat',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                const Spacer(),
                IconButton(
                  onPressed: () => _safeSetState(() => _showChat = false),
                  icon: const Icon(Icons.close, size: 18),
                ),
              ],
            ),
          ),
          Expanded(
            child: _messages.isEmpty
                ? const Center(
                    child: Text('No messages yet. Say hello!',
                        style: TextStyle(color: AppColors.ink400)))
                : ListView.builder(
                    controller: _chatScroll,
                    padding: const EdgeInsets.all(16),
                    itemCount: _messages.length,
                    itemBuilder: (_, i) => _chatBubble(_messages[i]),
                  ),
          ),
          if (_isHost) _chatRecipientBar(),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: AppColors.line)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _chatInput,
                    onSubmitted: (_) => _sendChat(),
                    decoration: InputDecoration(
                      hintText: 'Type a message...',
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        borderSide:
                            const BorderSide(color: AppColors.line),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                AppButton(
                    size: ButtonSize.sm,
                    onPressed: _sendChat,
                    child: const Text('Send')),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _chatBubble(_ChatMsg m) {
    final ts = DateTime.fromMillisecondsSinceEpoch(m.timestamp);
    final time =
        '${ts.hour.toString().padLeft(2, '0')}:${ts.minute.toString().padLeft(2, '0')}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(
                child: Text(m.senderName,
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.brand600)),
              ),
              if (m.isPrivate)
                Container(
                  margin: const EdgeInsets.only(left: 6),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(
                    color: AppColors.purple500.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    m.userId == _socketId
                        ? 'Private to ${m.targetName ?? ''}'
                        : 'Private to You',
                    style: const TextStyle(
                        fontSize: 10, color: AppColors.purple500),
                  ),
                ),
              const Spacer(),
              if (_isHost && m.dbUserId != null && m.dbUserId != _user?.id)
                InkWell(
                  onTap: () => _openModMenu(m),
                  child: const Padding(
                    padding: EdgeInsets.all(2),
                    child: Icon(Icons.more_vert,
                        size: 16, color: AppColors.ink400),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 2),
          Text(m.message,
              style: const TextStyle(
                  fontSize: 14, color: AppColors.ink700)),
          Text(time,
              style: const TextStyle(
                  fontSize: 10, color: AppColors.ink400)),
        ],
      ),
    );
  }

  Widget _chatRecipientBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      color: AppColors.canvas,
      child: Row(
        children: [
          const Text('Send to:',
              style: TextStyle(
                  fontSize: 12,
                  color: AppColors.ink500,
                  fontWeight: FontWeight.w500)),
          const SizedBox(width: 8),
          Expanded(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _peers.any((p) => p.id == _chatRecipient)
                    ? _chatRecipient
                    : 'everyone',
                isExpanded: true,
                isDense: true,
                items: [
                  const DropdownMenuItem(
                      value: 'everyone', child: Text('Everyone')),
                  for (final p in _peers)
                    DropdownMenuItem(value: p.id, child: Text(p.displayName)),
                ],
                onChanged: (v) =>
                    _safeSetState(() => _chatRecipient = v ?? 'everyone'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _openModMenu(_ChatMsg m) async {
    final action = await showModalBottomSheet<List<dynamic>>(
      context: context,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text('Moderate ${m.senderName}',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
            ListTile(
                title: const Text('Mute 1 min'),
                onTap: () => Navigator.pop(context, ['mute', 60 * 1000])),
            ListTile(
                title: const Text('Mute 5 min'),
                onTap: () => Navigator.pop(context, ['mute', 5 * 60 * 1000])),
            ListTile(
                title: const Text('Mute forever'),
                onTap: () => Navigator.pop(context, ['mute', null])),
            ListTile(
                title: const Text('Unmute user',
                    style: TextStyle(color: AppColors.green500)),
                onTap: () => Navigator.pop(context, ['unmute', null])),
            ListTile(
                title: const Text('Kick user',
                    style: TextStyle(color: AppColors.red500)),
                onTap: () => Navigator.pop(context, ['kick', null])),
          ],
        ),
      ),
    );
    if (action != null && m.dbUserId != null) {
      _handleModerate(m.dbUserId!, action[0] as String, action[1] as int?);
    }
  }

  void _showRecordConfirm() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Record Session'),
        content: const Text(
            'Do you want to request host approval to start recording this session?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('No')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Yes')),
        ],
      ),
    );
    if (ok == true) {
      socket.emit('record-request', {'roomName': _roomName});
      toast.info('Sent recording request to host...');
    }
  }

  void _showLeaveOptions() async {
    final choice = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        title: const Text('Leave Class',
            style: TextStyle(color: Colors.white)),
        content: const Text(
          'You are the host. Do you want to just leave the meeting, or end the class for everyone?',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, 'cancel'),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(context, 'leave'),
              child: const Text('Leave Meeting')),
          TextButton(
              onPressed: () => Navigator.pop(context, 'end'),
              child: const Text('End for All',
                  style: TextStyle(color: AppColors.red500))),
        ],
      ),
    );
    if (choice == 'leave') {
      _leave();
    } else if (choice == 'end') {
      _endForAll();
    }
  }

  // host approval listeners surfaced as dialogs
  void _maybeShowRequests() {
    if (!_isHost || _isShowingReqDialog) return;
    if (_screenShareReq != null) {
      final req = _screenShareReq!;
      _screenShareReq = null;
      _isShowingReqDialog = true;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        final approved = await _askApproval(
            'Screen Share Request', '${req.displayName} wants to share their screen. Allow?');
        socket.emit('screen-share-response',
            {'targetUserId': req.userId, 'approved': approved});
        _isShowingReqDialog = false;
        _maybeShowRequests();
      });
      return;
    }
    if (_deviceReqs.isNotEmpty) {
      final req = _deviceReqs.removeAt(0);
      _isShowingReqDialog = true;
      final what = req.type == 'record'
          ? 'record the session'
          : 'turn on their ${req.type == 'mic' ? 'microphone' : 'camera'}';
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        final approved =
            await _askApproval('Device Request', '${req.displayName} wants to $what. Allow?');
        socket.emit('device-response', {
          'targetUserId': req.userId,
          'type': req.type,
          'approved': approved,
        });
        _isShowingReqDialog = false;
        _maybeShowRequests();
      });
    }
  }

  Future<bool> _askApproval(String title, String body) async {
    final res = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Deny')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Approve')),
        ],
      ),
    );
    return res == true;
  }

  Widget _centeredCard({
    required String emoji,
    required String title,
    required String body,
    required Widget action,
  }) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: Center(
        child: Container(
          margin: const EdgeInsets.all(24),
          padding: const EdgeInsets.all(36),
          constraints: const BoxConstraints(maxWidth: 420),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            boxShadow: AppShadows.card,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(emoji, style: const TextStyle(fontSize: 48)),
              const SizedBox(height: 16),
              Text(title,
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Text(body,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.ink500)),
              const SizedBox(height: 24),
              action,
            ],
          ),
        ),
      ),
    );
  }

  String? get _socketId {
    try {
      return socket.id as String?;
    } catch (_) {
      return null;
    }
  }

  // ---- small parse helpers ----
  static Map _asMap(dynamic v) => v is Map ? v : const {};
  static int _asInt(dynamic v, int fallback) =>
      v is int ? v : int.tryParse('$v') ?? fallback;
}

String now36() =>
    DateTime.now().microsecondsSinceEpoch.toRadixString(36) +
    (1000 + DateTime.now().millisecond).toRadixString(36);

class _DeviceReq {
  final String type;
  final String userId;
  final String displayName;
  _DeviceReq(this.type, this.userId, this.displayName);
}

class _ModTarget {
  final String dbUserId;
  final String name;
  _ModTarget(this.dbUserId, this.name);
}

class _Tile extends StatelessWidget {
  final String label;
  final bool isHost;
  final bool micOn;
  final bool camOn;
  final bool handRaised;
  final bool presenting;
  final Widget child;
  final bool isPinned;
  final VoidCallback? onPin;
  const _Tile({
    required this.label,
    required this.isHost,
    required this.micOn,
    required this.camOn,
    required this.handRaised,
    required this.child,
    this.presenting = false,
    this.isPinned = false,
    this.onPin,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.xl),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Container(color: const Color(0xFF334155)),
          child,
          if (handRaised)
            Positioned(
              top: 8,
              left: 8,
              child: Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: AppColors.orange.withOpacity(0.9),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: const Text('\u270B',
                    style: TextStyle(fontSize: 14)),
              ),
            ),
          if (presenting)
            Positioned(
              top: 8,
              right: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.green500.withOpacity(0.9),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Text('Presenting',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w700)),
              ),
            ),
          if (onPin != null)
            Positioned(
              top: 8,
              right: presenting ? 80 : 8,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: onPin,
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: isPinned ? AppColors.brand500 : Colors.black45,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isPinned ? Icons.push_pin : Icons.push_pin_outlined,
                      color: Colors.white,
                      size: 18,
                    ),
                  ),
                ),
              ),
            ),
          Positioned(
            left: 8,
            bottom: 8,
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.5),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!micOn)
                    const Padding(
                      padding: EdgeInsets.only(right: 4),
                      child: Icon(Icons.mic_off,
                          size: 13, color: Colors.white),
                    ),
                  if (isHost)
                    const Padding(
                      padding: EdgeInsets.only(right: 4),
                      child: Text('\u2B50',
                          style: TextStyle(fontSize: 11)),
                    ),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 150),
                    child: Text(label,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Colors.white, fontSize: 12)),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
