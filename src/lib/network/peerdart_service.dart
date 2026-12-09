// ==========================================
// Abyss Chat - PeerDart Service (Global WebRTC)
// ==========================================
// Version: 1.2.0
// Description:
//   Manages robust WebRTC P2P connections over the internet using STUN/TURN
//   servers. This serves as the fallback/global communication layer when
//   devices are not on the same local network.
// ==========================================
import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:peerdart/peerdart.dart';
import 'package:abyss_chat/features/chat/domain/models/message.dart';
import 'package:uuid/uuid.dart';
import 'package:abyss_chat/core/constants/app_constants.dart';
import 'package:abyss_chat/core/utils/shared_prefs_helper.dart';

// --- SERVICE DEFINITION ---

class PeerDartService {
  Peer? _peer;
  final Map<String, DataConnection> _activeConnections = {};
  final Set<String> _pendingConnections = {};
  final Map<String, List<StreamSubscription>> _subscriptions = {};
  bool _isDisposed = false;
  bool _isPeerOpen = false;
  final List<String> _connectionQueue = [];
  int _reconnectAttempts = 0;
  final Map<String, Timer> _pingTimers = {};
  final Map<String, int> _pingMisses = {};

  final Set<String> _knownPeers = {};

  // Stream controllers for different events
  final StreamController<Message> _incomingMessages =
      StreamController<Message>.broadcast();
  Stream<Message> get onMessageReceived => _incomingMessages.stream;

  final StreamController<String> _connectionStatus =
      StreamController<String>.broadcast();
  Stream<String> get onConnectionStatus => _connectionStatus.stream;

  final StreamController<MediaConnection> _incomingCalls =
      StreamController<MediaConnection>.broadcast();
  Stream<MediaConnection> get onCallReceived => _incomingCalls.stream;

  // New streams for receipts and typing
  final StreamController<Map<String, dynamic>> _deliveryReceipts =
      StreamController<Map<String, dynamic>>.broadcast();
  Stream<Map<String, dynamic>> get onDeliveryReceipt =>
      _deliveryReceipts.stream;

  final StreamController<Map<String, dynamic>> _readReceipts =
      StreamController<Map<String, dynamic>>.broadcast();
  Stream<Map<String, dynamic>> get onReadReceipt => _readReceipts.stream;

  final StreamController<String> _typingIndicators =
      StreamController<String>.broadcast();
  Stream<String> get onTypingReceived => _typingIndicators.stream;

  final StreamController<String> _connectionOpened =
      StreamController<String>.broadcast();
  Stream<String> get onConnectionOpened => _connectionOpened.stream;

  final StreamController<Map<String, dynamic>> _profileSyncs =
      StreamController<Map<String, dynamic>>.broadcast();
  Stream<Map<String, dynamic>> get onProfileSyncReceived =>
      _profileSyncs.stream;

  final StreamController<Map<String, dynamic>> _callRequests =
      StreamController<Map<String, dynamic>>.broadcast();
  Stream<Map<String, dynamic>> get onCallRequest => _callRequests.stream;

  final StreamController<String> _callEnded =
      StreamController<String>.broadcast();
  Stream<String> get onCallEnded => _callEnded.stream;

  final StreamController<Map<String, dynamic>> _mediaStatus =
      StreamController<Map<String, dynamic>>.broadcast();
  Stream<Map<String, dynamic>> get onMediaStatus => _mediaStatus.stream;

  final StreamController<Map<String, dynamic>> _dataMessages =
      StreamController<Map<String, dynamic>>.broadcast();
  Stream<Map<String, dynamic>> get onDataMessage => _dataMessages.stream;

  String? _myId;
  String? get myId => _myId;

  Future<void> initialize(String? customId) async {
    if (_isDisposed) return;
    _myId = customId ?? const Uuid().v4();
    _isPeerOpen = false;
    // Inject reliable free TURN/STUN servers to bypass strict NAT/Hairpinning
    // without requiring users to change browser mDNS flags
    final prefs = await SharedPrefsHelper.instance;
    final customUrl = prefs.getString('customTurnUrl');
    final customUser = prefs.getString('customTurnUsername');
    final customPass = prefs.getString('customTurnPassword');
    final bool useTurnRelay = (prefs.getBool('videoCallEnabled') ?? false) ||
        (prefs.getBool('fileTransferEnabled') ?? false);

    final List<Map<String, dynamic>> iceServersList = [
      // Tier 1: Google STUN (fastest, most reliable, direct P2P)
      {
        'urls': [
          'stun:stun.l.google.com:19302',
          'stun:stun1.l.google.com:19302',
        ],
      },
      // Tier 2: Cloudflare STUN (fast CDN-backed fallback)
      {
        'urls': ['stun:stun.cloudflare.com:3478'],
      },
    ];

    // Inject User's Custom TURN Server if provided
    if (customUrl != null && customUrl.isNotEmpty) {
      final Map<String, dynamic> customTurnConfig = {
        'urls': [customUrl],
      };
      if (customUser != null && customUser.isNotEmpty) {
        customTurnConfig['username'] = customUser;
      }
      if (customPass != null && customPass.isNotEmpty) {
        customTurnConfig['credential'] = customPass;
      }
      iceServersList.add(customTurnConfig);
    }

    // Tier 3: OpenRelayProject TURN (free relay for strict NATs)
    if (useTurnRelay) {
      iceServersList.add({
        'urls': [
          'turn:openrelay.metered.ca:80',
          'turn:openrelay.metered.ca:443',
          'turn:openrelay.metered.ca:443?transport=tcp',
        ],
        'username': 'openrelayproject',
        'credential': 'openrelayproject',
      });
    }

    final customConfig = {
      'iceServers': iceServersList,
      'sdpSemantics': 'unified-plan',
    };

    _peer = Peer(
      id: _myId,
      options: PeerOptions(config: customConfig),
    );

    _peer!.on("open").listen((id) {
      if (_isDisposed) return;
      _isPeerOpen = true;
      _reconnectAttempts = 0;
      _knownPeers.remove(_myId);
      _pendingConnections.clear();
      _connectionQueue.clear();
      debugPrint('✅ Connected to Signaling Server. My ID: $id');
      Future.microtask(() {
        if (!_connectionStatus.isClosed) {
          _connectionStatus.add('Connected as $id');
        }
      });

      for (final peerId in _connectionQueue) {
        connectToPeer(peerId);
      }
      _connectionQueue.clear();

      for (final peerId in _knownPeers) {
        if (!_activeConnections.containsKey(peerId) &&
            !_pendingConnections.contains(peerId)) {
          debugPrint('🔄 Auto-reconnecting to known peer: $peerId');
          connectToPeer(peerId);
        }
      }
    });

    _peer!.on("connection").listen((connection) {
      if (_isDisposed) return;
      final DataConnection conn = connection as DataConnection;
      if (!_pendingConnections.contains(conn.peer) &&
          !_activeConnections.containsKey(conn.peer)) {
        _pendingConnections.add(conn.peer);
      }
      _setupConnection(conn);

      // Process any urgent signals embedded in the connection metadata
      try {
        dynamic meta = conn.metadata;
        if (meta is String) {
          meta = jsonDecode(meta);
        }
        if (meta != null && meta is Map && meta.containsKey('urgent_signal')) {
          final decoded = meta['urgent_signal'];
          if (decoded is Map) {
            _processDecodedPayload(
              conn.peer,
              Map<String, dynamic>.from(decoded),
            );
          } else if (decoded is String) {
            _processDecodedPayload(conn.peer, jsonDecode(decoded));
          }
        }
      } catch (e) {
        debugPrint('Failed to process urgent signal from metadata: $e');
      }
    });

    _peer?.on("disconnected").listen((_) {
      if (_isDisposed) return;
      _isPeerOpen = false;
      _reconnectAttempts++;
      final backoffSeconds = (1 << _reconnectAttempts).clamp(1, 30);
      debugPrint(
        '⚠️ Disconnected from signaling server. Reconnecting in $backoffSeconds seconds... (Attempt $_reconnectAttempts)',
      );

      Future.delayed(Duration(seconds: backoffSeconds), () {
        if (_isDisposed) return;
        if (_peer != null && !_peer!.destroyed && _peer!.disconnected) {
          _peer!.reconnect();
        }
      });
    });

    _peer!.on("call").listen((call) {
      if (_isDisposed) return;
      final mediaCall = call as MediaConnection;
      debugPrint('📞 Incoming call from ${mediaCall.peer}');
      Future.microtask(() {
        if (!_incomingCalls.isClosed) _incomingCalls.add(mediaCall);
      });
    });

    _peer!.on("error").listen((err) {
      if (_isDisposed) return;
      debugPrint('❌ Peer Error: $err');

      // Handle hot-reload zombie connections
      if (err.toString().toLowerCase().contains('taken')) {
        debugPrint(
          'ID is taken. Server still holds the zombie connection. Retrying in 5 seconds...',
        );
        if (kIsWeb) {
          debugPrint(
            '⏳ Waiting for signaling server to release zombie connection...',
          );
        }
        Future.delayed(const Duration(seconds: 5), () {
          if (_isDisposed) return;
          if (!_connectionStatus.isClosed) {
            for (final subs in _subscriptions.values) {
              for (final sub in subs) {
                sub.cancel();
              }
            }
            _subscriptions.clear();
            for (final timer in _pingTimers.values) {
              timer.cancel();
            }
            _pingTimers.clear();
            _pingMisses.clear();
            _activeConnections.clear();

            _peer?.dispose();
            _peer = null;
            initialize(_myId); // Retry with SAME ID
          }
        });
      }

      // Handle peer unavailable errors clearing pending state
      final errStr = err.toString();
      if (errStr.contains('Could not connect to peer')) {
        final parts = errStr.split('peer');
        if (parts.length > 1) {
          final failedPeerId = parts.last.trim();
          _pendingConnections.remove(failedPeerId);
          debugPrint(
            'Cleared $failedPeerId from pending connections due to peer offline.',
          );
        }
      }

      Future.microtask(() {
        if (!_connectionStatus.isClosed) _connectionStatus.add('Error: $err');
      });
    });
  }

  bool isConnected(String peerId) {
    return _activeConnections.containsKey(peerId) &&
        _activeConnections[peerId]!.open;
  }

  void connectToPeer(String peerId, {dynamic metadata}) {
    if (_peer == null) return;
    if (peerId == _myId) {
      debugPrint('⚠️ Refusing to connect to self ($peerId).');
      return;
    }

    if (_peer!.disconnected || _peer!.destroyed) {
      debugPrint('Peer is disconnected or destroyed. Re-initializing...');
      if (_peer!.destroyed) {
        initialize(_myId).then((_) {
          // It will be queued because _isPeerOpen is false
          connectToPeer(peerId);
        });
      } else {
        _peer?.reconnect();
        Future.delayed(AppConstants.webrtcSignalingTimeout, () {
          connectToPeer(peerId);
        });
      }
      return;
    }

    if (!_isPeerOpen) {
      if (!_connectionQueue.contains(peerId)) {
        debugPrint(
          '⏳ Queuing connection to $peerId until signaling server is ready.',
        );
        _connectionQueue.add(peerId);
      }
      return;
    }

    if (_activeConnections.containsKey(peerId)) {
      // If we already have a connection object (even if it's currently negotiating ICE),
      // DO NOT overwrite it! This prevents Glare collisions where we instantly kill
      // an incoming connection just because we also want to send a message to them.
      debugPrint(
        '⏳ Connection with $peerId is already negotiating or open. Yielding.',
      );
      return;
    }

    if (_pendingConnections.contains(peerId)) {
      debugPrint(
        '⏳ Already attempting to connect to $peerId. Ignoring duplicate request.',
      );
      return;
    }

    _pendingConnections.add(peerId);
    debugPrint('🔄 Attempting to connect to $peerId...');
    try {
      final options = metadata != null
          ? PeerConnectOption(metadata: metadata)
          : null;
      final conn = _peer!.connect(peerId, options: options);
      _setupConnection(conn);
    } catch (e) {
      _pendingConnections.remove(peerId);
      debugPrint('❌ Peer connect exception: $e');
      if (e.toString().contains('disconnected')) {
        try {
          _peer?.reconnect();
        } catch (_) {}
        // Wait and retry
        Future.delayed(const Duration(milliseconds: 500), () {
          if (_peer != null && !_peer!.disconnected) {
            connectToPeer(peerId);
          }
        });
      }
    }
  }

  void _cancelSubscriptions(String peerId) {
    if (_subscriptions.containsKey(peerId)) {
      for (final sub in _subscriptions[peerId]!) {
        sub.cancel();
      }
      _subscriptions.remove(peerId);
    }
    _pingTimers[peerId]?.cancel();
    _pingTimers.remove(peerId);
    _pingMisses.remove(peerId);
  }

  // --- CONNECTION MANAGEMENT ---
  void _setupConnection(DataConnection conn) {
    _cancelSubscriptions(conn.peer);
    final subs = <StreamSubscription>[];

    subs.add(
      conn.on("open").listen((_) {
        if (_activeConnections.containsKey(conn.peer) &&
            _activeConnections[conn.peer] != conn) {
          // Just remove from map, don't forcefully close to avoid Bad State exception
          _activeConnections.remove(conn.peer);
        }
        debugPrint('🤝 Data connection established with ${conn.peer}');
        _activeConnections[conn.peer] = conn;
        _pendingConnections.remove(conn.peer);
        if (conn.peer != _myId) _knownPeers.add(conn.peer);

        // Start ping/pong health check
        _pingMisses[conn.peer] = 0;
        _pingTimers[conn.peer]?.cancel();
        _pingTimers[conn.peer] = Timer.periodic(const Duration(seconds: 5), (
          timer,
        ) {
          if (!_activeConnections.containsKey(conn.peer) ||
              !_activeConnections[conn.peer]!.open) {
            timer.cancel();
            return;
          }

          _pingMisses[conn.peer] = (_pingMisses[conn.peer] ?? 0) + 1;
          if ((_pingMisses[conn.peer] ?? 0) > 3) {
            debugPrint(
              '⏱️ Ping timeout for ${conn.peer}, attempting reconnect',
            );
            _activeConnections.remove(conn.peer);
            _cancelSubscriptions(conn.peer);
            timer.cancel();
            // Queue reconnection attempt after brief cooldown
            Future.delayed(const Duration(seconds: 2), () {
              if (!_isDisposed &&
                  _isPeerOpen &&
                  !_activeConnections.containsKey(conn.peer)) {
                connectToPeer(conn.peer);
              }
            });
            return;
          }

          _sendPayload(conn.peer, {'type': 'ping'});
        });

        Future.microtask(() {
          if (!_connectionStatus.isClosed) {
            _connectionStatus.add('Connected to ${conn.peer}');
          }
        });
        Future.microtask(() {
          if (!_connectionOpened.isClosed) _connectionOpened.add(conn.peer);
        });
      }),
    );

    subs.add(
      conn.on("data").listen((data) {
        try {
          String payload;
          if (data is String) {
            payload = data;
          } else {
            try {
              payload = (data as dynamic).text;
            } catch (_) {
              payload = data.toString();
            }
          }
          final decoded = jsonDecode(payload);
          _processDecodedPayload(conn.peer, decoded);
        } catch (e) {
          debugPrint('Error parsing incoming P2P data: $e');
        }
      }),
    );

    subs.add(
      conn.on("close").listen((_) {
        debugPrint('🛑 Connection closed with ${conn.peer}');
        _activeConnections.remove(conn.peer);
        _pendingConnections.remove(conn.peer);
        _cancelSubscriptions(conn.peer);
      }),
    );

    subs.add(
      conn.on("error").listen((err) {
        debugPrint('❌ Connection error with ${conn.peer}: $err');
        _activeConnections.remove(conn.peer);
        _pendingConnections.remove(conn.peer);
        _cancelSubscriptions(conn.peer);
      }),
    );

    _subscriptions[conn.peer] = subs;
  }

  void _processDecodedPayload(
    String sourcePeerId,
    Map<String, dynamic> decoded,
  ) {
    final type = decoded['type'];

    if (type == 'p2p_message') {
      final msg = Message.fromJson(decoded['payload']);
      // Fallback: If we don't have the connection object handy in this scope (e.g. from metadata), we rely on msg.senderId
      msg.networkSenderId = msg.senderId;
      Future.microtask(() {
        if (!_incomingMessages.isClosed) _incomingMessages.add(msg);
      });
      // Auto-send delivery receipt
      _sendPayload(msg.senderId, {
        'type': 'delivery_receipt',
        'messageId': msg.id,
        'peerId': _myId,
      });
    } else if (type == 'delivery_receipt') {
      Future.microtask(() {
        if (!_deliveryReceipts.isClosed) _deliveryReceipts.add(decoded);
      });
    } else if (type == 'read_receipt') {
      Future.microtask(() {
        if (!_readReceipts.isClosed) _readReceipts.add(decoded);
      });
    } else if (type == 'call_ended') {
      Future.microtask(() {
        if (!_callEnded.isClosed) _callEnded.add(decoded['peerId']);
      });
    } else if (type == 'media_status') {
      Future.microtask(() {
        if (!_mediaStatus.isClosed) _mediaStatus.add(decoded);
      });
    } else if (type == 'typing') {
      Future.microtask(() {
        if (!_typingIndicators.isClosed) _typingIndicators.add(decoded['peerId']);
      });
    } else if (type == 'profile_sync') {
      Future.microtask(() {
        if (!_profileSyncs.isClosed) _profileSyncs.add(decoded);
      });
    } else if (type == 'call_request') {
      Future.microtask(() {
        if (!_callRequests.isClosed) _callRequests.add(decoded);
      });
    } else if (type == 'ping') {
      // Respond with pong to keep connection alive
      _sendPayload(sourcePeerId, {'type': 'pong'});
    } else if (type == 'pong') {
      _pingMisses[sourcePeerId] = 0;
    } else {
      // Broadcast unhandled raw JSON for generic listeners (e.g., custom call signaling)
      Future.microtask(() {
        if (!_dataMessages.isClosed) _dataMessages.add(decoded);
      });
    }
  }

  bool _sendPayload(String peerId, Map<String, dynamic> payload) {
    final conn = _activeConnections[peerId];
    if (conn != null && conn.open) {
      conn.send(jsonEncode(payload));
      return true;
    }
    return false;
  }

  bool sendMessage(String peerId, Message message) {
    final success = _sendPayload(peerId, {
      'type': 'p2p_message',
      'payload': message.toJson(),
    });

    if (success) {
      debugPrint('📤 Sent message to $peerId via WebRTC');
      return true;
    } else {
      debugPrint('⚠️ Cannot send message. Not connected to $peerId');
      return false;
    }
  }

  bool sendCustomData(String peerId, Map<String, dynamic> payload) {
    final success = _sendPayload(peerId, payload);
    return success;
  }

  /// Sends a payload, and if the data channel is closed, it immediately initiates a
  /// new connection with the payload embedded in the PeerJS SDP metadata.
  /// This ensures delivery even if ICE candidates fail to resolve (Native->Web on LAN).
  void sendUrgentSignal(String peerId, Map<String, dynamic> payload) {
    final success = _sendPayload(peerId, payload);
    if (!success && _peer != null) {
      debugPrint('🚀 Sending urgent signal via PeerJS metadata to $peerId');
      connectToPeer(peerId, metadata: jsonEncode({'urgent_signal': payload}));
    }
  }

  void sendReadReceipt(String peerId, List<String> messageIds) {
    _sendPayload(peerId, {
      'type': 'read_receipt',
      'messageIds': messageIds,
      'peerId': _myId,
    });
  }

  void sendCallRequest(String peerId, bool isVideo, String callerName) {
    _sendPayload(peerId, {
      'type': 'call_request',
      'peerId': _myId,
      'callerName': callerName,
      'isVideo': isVideo,
    });
  }

  void sendCallEnded(String peerId) {
    _sendPayload(peerId, {'type': 'call_ended', 'peerId': _myId});
  }

  void sendMediaStatus(
    String peerId, {
    required bool videoEnabled,
    required bool audioEnabled,
  }) {
    _sendPayload(peerId, {
      'type': 'media_status',
      'peerId': _myId,
      'videoEnabled': videoEnabled,
      'audioEnabled': audioEnabled,
    });
  }

  void sendTypingIndicator(String peerId) {
    _sendPayload(peerId, {'type': 'typing', 'peerId': _myId});
  }

  void sendProfileSync(String peerId, Map<String, dynamic> profileData) {
    _sendPayload(peerId, {
      'type': 'profile_sync',
      'peerId': _myId,
      'profile': profileData,
    });
  }

  MediaConnection? makeCall(String peerId, MediaStream stream) {
    if (_peer == null) return null;
    debugPrint('🎥 Initiating call to $peerId...');
    try {
      return _peer!.call(peerId, stream);
    } catch (e) {
      debugPrint('Error initiating call: $e');
      return null;
    }
  }

  void dispose() {
    _isDisposed = true;
    _peer?.dispose();
    _incomingMessages.close();
    _connectionStatus.close();
    _incomingCalls.close();
    _deliveryReceipts.close();
    _readReceipts.close();
    _typingIndicators.close();
    _connectionOpened.close();
    _profileSyncs.close();
    _callRequests.close();
    _callEnded.close();
    _mediaStatus.close();

    for (final subs in _subscriptions.values) {
      for (final sub in subs) {
        sub.cancel();
      }
    }
    _subscriptions.clear();
  }
}
