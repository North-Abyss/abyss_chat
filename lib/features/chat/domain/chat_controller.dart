// ==========================================
// Abyss Chat - Chat Controller
// ==========================================
// Version: 1.2.0
// Description:
//   The core state manager for all chat threads, messages, and contact sync.
//   Orchestrates message routing between local LAN WebSockets and global
//   PeerDart connections for seamless P2P messaging.
// ==========================================
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:abyss_chat/features/chat/domain/models/chat_thread.dart';
import 'package:abyss_chat/features/chat/domain/models/message.dart';
import 'package:abyss_chat/features/chat/domain/models/message_outbox.dart';
import 'package:abyss_chat/features/contacts/domain/models/user.dart';
import "package:abyss_chat/network/mdns_service.dart";
import 'package:abyss_chat/features/chat/presentation/screens/chat_screen.dart';
import 'package:abyss_chat/network/peerdart_service.dart';
import 'package:abyss_chat/network/lan_messenger.dart';
import 'package:abyss_chat/network/notification_service.dart';

import 'package:abyss_chat/features/games/domain/game_controller.dart';
import 'package:abyss_chat/network/local_webrtc_service.dart';
import 'package:abyss_chat/network/file_transfer_service.dart';
import 'package:abyss_chat/features/calling/domain/call_controller.dart';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import 'package:abyss_chat/features/chat/data/chat_repository.dart';
import 'package:abyss_chat/features/contacts/domain/contacts_controller.dart';

final lanMessengerProvider = Provider<LanMessenger>((ref) {
  final service = LanMessenger();
  ref.onDispose(() => service.dispose());
  return service;
});

final localWebrtcServiceProvider = Provider<LocalWebrtcService>((ref) {
  final lanMessenger = ref.read(lanMessengerProvider);
  return LocalWebrtcService(
    lanMessenger,
    () => ref.read(chatThreadsProvider.notifier).myId ?? 'unknown',
  );
});

final peerServiceProvider = Provider<PeerDartService>((ref) {
  final service = PeerDartService();
  ref.onDispose(() => service.dispose());
  return service;
});

final fileTransferProvider = Provider<FileTransferService>((ref) {
  final service = FileTransferService((peerId, payload) {
    if (!ref.read(lanMessengerProvider).sendCustomData(peerId, payload)) {
      return ref.read(peerServiceProvider).sendCustomData(peerId, payload);
    }
    return true;
  });
  ref.onDispose(() => service.dispose());
  return service;
});

class SelectedThreadIdNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void select(String? id) {
    state = id;
  }
}

final selectedThreadIdProvider =
    NotifierProvider<SelectedThreadIdNotifier, String?>(
      () => SelectedThreadIdNotifier(),
    );

final myProfileProvider = FutureProvider<User?>((ref) async {
  final data = await ref.read(storageServiceProvider).loadUserProfile();
  if (data == null) return null;
  return User(
    id: data['id'],
    name: data['name'],
    avatarIcon: data['avatarIcon'],
    avatarColor: data['avatarColor'],
    profileImagePath: data['profileImagePath'],
  );
});

class ChatThreadsNotifier extends AsyncNotifier<List<ChatThread>> {
  String? get myId => ref.read(peerServiceProvider).myId;
  String? _myName;
  String? get myName => _myName;
  Timer? _retryTimer;
  final Map<String, DateTime> _lastConnectAttempt = {};
  final Set<String> _initiatedConnections = {};
  List<OutboxEntry> _outbox = [];

  @override
  Future<List<ChatThread>> build() async {
    final storage = ref.read(storageServiceProvider);

    // Subscribe to incoming messages
    final lan = ref.read(lanMessengerProvider);
    final peer = ref.read(peerServiceProvider);

    final sub1 = lan.onMessageReceived.listen(_handleIncomingMessage);
    final sub2 = peer.onMessageReceived.listen(_handleIncomingMessage);
    final subWebrtc = ref
        .read(localWebrtcServiceProvider)
        .onMessageReceived
        .listen(_handleIncomingMessage);

    final sub3 = lan.onDeliveryReceipt.listen(_handleDeliveryReceipt);
    final sub4 = peer.onDeliveryReceipt.listen(_handleDeliveryReceipt);

    final sub5 = lan.onReadReceipt.listen(_handleReadReceipt);
    final sub6 = peer.onReadReceipt.listen(_handleReadReceipt);

    final sub7 = peer.onConnectionOpened.listen(_handleConnectionOpened);
    final sub8 = peer.onProfileSyncReceived.listen(_handleProfileSync);

    // Activity sync and reverse connect handler
    void handleTunneledSignal(Map<String, dynamic> data) {
      if (data['type'] == 'activity_sync') {
        _handleActivitySync(data);
      } else if (data['type'] == 'history_sync') {
        _handleHistorySync(data);
      } else if (data['type'] == 'file_meta' || data['type'] == 'file_chunk' || data['type'] == 'large_file_meta') {
        ref.read(fileTransferProvider).handleIncomingPayload(data);
      } else if (data['type'] == 'game_sync') {
        ref
            .read(gameControllerProvider.notifier)
            .handleIncomingGameSync(data['data']);
      }
    }

    final sub9 = lan.onDataMessage.listen(handleTunneledSignal);
    final sub10 = peer.onDataMessage.listen(handleTunneledSignal);

    // Initialize FileTransferService listeners
    ref
        .read(fileTransferProvider)
        .onFileReceived = (fileId, fileName, data) async {
      final path = await storage.saveMediaFile(fileId, data, fileName);
      if (path != null && state.hasValue) {
        final threads = List<ChatThread>.from(state.value!);
        bool updated = false;
        for (int i = 0; i < threads.length; i++) {
          final msgs = List<Message>.from(threads[i].messages);
          final mIdx = msgs.indexWhere((m) => m.id == fileId);
          if (mIdx != -1) {
            msgs[mIdx] = msgs[mIdx].copyWith(
              localFilePath: kIsWeb ? null : path,
              fileData: kIsWeb ? path : null, // on Web, path is the base64 URI
              status: MessageStatus.delivered,
            );
            threads[i] = threads[i].copyWith(messages: msgs);
            updated = true;
            break;
          }
        }
        if (updated) {
          state = AsyncData(threads);
          storage.saveThreads(threads);
        }
      }
    };

    ref.read(fileTransferProvider).onFileDownloaded = (fileId, fileName, path) async {
      final savedPath = await storage.moveMediaFile(fileId, path, fileName);
      if (savedPath != null && state.hasValue) {
        final threads = List<ChatThread>.from(state.value!);
        bool updated = false;
        for (int i = 0; i < threads.length; i++) {
          final msgs = List<Message>.from(threads[i].messages);
          final mIdx = msgs.indexWhere((m) => m.id == fileId);
          if (mIdx != -1) {
            msgs[mIdx] = msgs[mIdx].copyWith(
              localFilePath: kIsWeb ? null : savedPath,
              fileData: kIsWeb ? savedPath : null,
              status: MessageStatus.delivered,
            );
            threads[i] = threads[i].copyWith(messages: msgs);
            updated = true;
            break;
          }
        }
        if (updated) {
          state = AsyncData(threads);
          storage.saveThreads(threads);
        }
      }
    };

    // Periodically process queue for offline peers
    _retryTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      _flushAllPendingQueues();
      _reconnectDisconnectedPeers();
    });

    // Auto-persist mDNS scanned peers
    ref.listen<List<User>>(nearbyPeersProvider, (previous, next) {
      final blockedList = ref.read(blockedContactsProvider).value ?? [];
      final deletedList = ref.read(deletedContactsProvider).value ?? [];
      for (final peer in next) {
        if (!blockedList.contains(peer.id) && !deletedList.contains(peer.id)) {
          ref.read(contactsProvider.notifier).upsertContact(peer);
        }
      }
    });

    ref.onDispose(() {
      sub1.cancel();
      sub2.cancel();
      subWebrtc.cancel();
      sub3.cancel();
      sub4.cancel();
      sub5.cancel();
      sub6.cancel();
      sub7.cancel();
      sub8.cancel();
      sub9.cancel();
      sub10.cancel();
      _retryTimer?.cancel();
    });

    final loadedThreads = await storage.loadThreads();
    final cleanThreads = loadedThreads
        .where((t) => !t.id.startsWith('{'))
        .toList();

    _outbox = (await storage.loadOutbox())
        .map((e) => OutboxEntry.fromJson(e))
        .toList();

    // Get actual myId directly from storage in case peerService isn't initialized yet
    final myProfile = await storage.loadUserProfile();
    final actualMyId = myProfile?['id'] as String?;
    debugPrint(
      'ChatThreadsNotifier build() - actualMyId from storage: $actualMyId',
    );

    // Cleanup duplicate ghost threads created by the old networkSenderId bug
    final Map<String, ChatThread> deduplicated = {};
    bool needsSave = false;
    for (final thread in cleanThreads) {
      if (!thread.isGroup && thread.id == actualMyId) {
        // The user doesn't want to see a chat with themselves (Saved Messages), so drop it.
        debugPrint('Dropping self-chat thread with ID: ${thread.id}');
        needsSave = true;
        continue;
      }

      if (!thread.isGroup && thread.id != thread.peer.id) {
        // This is a bugged thread!
        needsSave = true;
        final correctId = thread.peer.id;

        // If the correct ID is our own ID, it means this ghost thread was just us
        // mistakenly sending a message to ourselves due to the bug. We can just drop it.
        if (correctId == actualMyId) {
          debugPrint(
            'Dropping ghost thread with correctId matching our ID: $correctId',
          );
          continue;
        }

        // Merge its messages into the correct thread.
        if (!deduplicated.containsKey(correctId)) {
          deduplicated[correctId] = ChatThread(
            id: correctId,
            peer: thread.peer,
            messages: [],
          );
        }
        final existing = deduplicated[correctId]!;
        final mergedMap = {for (var m in existing.messages) m.id: m};
        for (final m in thread.messages) {
          mergedMap[m.id] = m;
        }
        final mergedList = mergedMap.values.toList()
          ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
        deduplicated[correctId] = existing.copyWith(messages: mergedList);
      } else {
        // Valid thread, merge it if we already created a base from ghost threads
        if (deduplicated.containsKey(thread.id)) {
          needsSave = true;
          final existing = deduplicated[thread.id]!;
          final mergedMap = {for (var m in existing.messages) m.id: m};
          for (final m in thread.messages) {
            mergedMap[m.id] = m;
          }
          final mergedList = mergedMap.values.toList()
            ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
          deduplicated[thread.id] = thread.copyWith(messages: mergedList);
        } else {
          deduplicated[thread.id] = thread;
        }
      }
    }

    final finalThreads = deduplicated.values.toList();
    if (needsSave || finalThreads.length != loadedThreads.length) {
      storage.saveThreads(finalThreads);
    }
    return finalThreads;
  }

  void _flushAllPendingQueues() {
    if (_outbox.isEmpty) return;
    final now = DateTime.now();
    final toRemove = <OutboxEntry>[];
    for (final entry in _outbox) {
      if (now.difference(entry.queuedAt).inDays > 7 || entry.retryCount > 100) {
        _updateMessageStatus(entry.message.id, MessageStatus.failed);
        toRemove.add(entry);
        continue;
      }

      final thread = state.value?.firstWhere(
        (t) => t.id == (entry.message.groupId ?? entry.targetPeerId),
        orElse: () => ChatThread(id: '', peer: User(id: '', name: '', avatarIcon: 0, avatarColor: 0), messages: [])
      );
      final currentMsg = thread?.messages.where((m) => m.id == entry.message.id).firstOrNull;
      if (currentMsg != null && (currentMsg.status == MessageStatus.delivered || currentMsg.status == MessageStatus.read)) {
        toRemove.add(entry);
        continue;
      }

      bool sent = _trySend(entry.targetPeerId, entry.message, fromQueue: true);
      if (sent) {
        toRemove.add(entry);
      }
    }

    if (toRemove.isNotEmpty) {
      _outbox.removeWhere((e) => toRemove.contains(e));
      ref.read(storageServiceProvider).saveOutbox(_outbox.map((e) => e.toJson()).toList());
    }
  }

  void _reconnectDisconnectedPeers() {
    if (!state.hasValue) return;
    final peerService = ref.read(peerServiceProvider);
    final threads = state.value!;

    for (final thread in threads) {
      if (thread.isGroup) continue;
      final peerId = thread.id;
      if (peerId == myId) continue;
      // Only reconnect to threads that have recent activity (last 24 hours)
      if (thread.messages.isNotEmpty &&
          DateTime.now().difference(thread.messages.last.timestamp).inHours <
              24 &&
          !peerService.isConnected(peerId)) {
        connectToPeer(peerId);
      }
    }
  }

  void _handleIncomingMessage(Message message) {
    if (!state.hasValue) return;

    // Ignore messages from ourselves (e.g. if we have multiple tabs open with the same ID)
    if (message.senderId == myId) return;

    final blockedList = ref.read(blockedContactsProvider).value ?? [];
    if (blockedList.contains(message.senderId)) {
      return;
    }

    final contactsList = ref.read(contactsProvider).value ?? [];
    final isMe = message.senderId == myId;
    final isKnownContact =
        isMe ||
        contactsList.any((c) => c.id == message.senderId) ||
        state.value!.any((t) => t.id == message.senderId);

    if (!isKnownContact) {
      final newUser = User(
        id: message.senderId,
        name: message.senderName ?? 'Peer ${message.senderId}',
        avatarIcon: 0xe491,
        avatarColor: 0xFF6750A4,
      );
      _requestAirDropInvite(newUser, message: message);
      return;
    }

    if (message.type == MessageType.text) {
      ref
          .read(gameControllerProvider.notifier)
          .checkGuess(message.text, message.senderId);
    }

    final threads = List<ChatThread>.from(state.value!);
    final isGroup = message.groupId != null;
    final targetThreadId = isGroup ? message.groupId! : message.senderId;
    final currentSelectedId = ref.read(selectedThreadIdProvider);

    int threadIndex = threads.indexWhere((t) => t.id == targetThreadId);


    if (threadIndex != -1) {
      final existingIndex = threads[threadIndex].messages.indexWhere(
        (m) => m.id == message.id,
      );
      if (existingIndex != -1) {
        if (message.type == MessageType.activity) {
          final updatedMessages = List<Message>.from(
            threads[threadIndex].messages,
          );
          updatedMessages[existingIndex] = message;
          threads[threadIndex] = threads[threadIndex].copyWith(
            messages: updatedMessages,
          );
        } else {
          return;
        }
      } else {
        final updatedMessages = List<Message>.from(
          threads[threadIndex].messages,
        )..add(message);
        threads[threadIndex] = threads[threadIndex].copyWith(
          messages: updatedMessages,
        );
      }
    } else {
      if (isGroup) {
        final newGroup = ChatThread(
          id: targetThreadId,
          peer: User(
            id: targetThreadId,
            name: message.groupName ?? 'New Group',
            avatarIcon: 0xe886,
            avatarColor: 0xFF2E7D32,
          ),
          messages: [message],
          isGroup: true,
          groupName: message.groupName ?? 'New Group',
          members: [
            User(
              id: message.senderId,
              name: message.senderName ?? 'Peer ${message.senderId}',
              avatarIcon: 0xe491,
              avatarColor: 0xFF6750A4,
            ),
          ],
        );
        threads.insert(0, newGroup);
      } else {
        final newThread = ChatThread(
          id: targetThreadId,
          peer: User(
            id: targetThreadId,
            name: message.senderName ?? 'Peer $targetThreadId',
            avatarIcon: 0xe491,
            avatarColor: 0xFF6750A4,
          ),
          messages: [message],
        );
        threads.insert(0, newThread);
      }
    }

    state = AsyncData(threads);
    ref.read(storageServiceProvider).saveThreads(threads);

    if (currentSelectedId == targetThreadId) {
      if (!isGroup) sendReadReceipt(message.senderId, [message.id]);
    } else {
      final activeCall = ref.read(callProvider);
      final inActiveCallWithSender =
          activeCall != null &&
          activeCall.peers.any((p) => p.id == targetThreadId);

      if (!inActiveCallWithSender) {
        final thread = threads.firstWhere((t) => t.id == targetThreadId);
        String notifyBody = message.text;
        if (message.type == MessageType.audio) notifyBody = '🎤 Voice message';
        if (message.type == MessageType.image) notifyBody = '📷 Image';

        NotificationService.showMessageNotification(
          thread.isGroup ? (thread.groupName ?? 'Group') : thread.peer.name,
          notifyBody,
          onTap: () {
            ref.read(selectedThreadIdProvider.notifier).select(thread.id);
            final ctx = globalNavigatorKey.currentContext;
            if (ctx != null) {
              final isDesktop = MediaQuery.of(ctx).size.width >= 800;
              if (!isDesktop) {
                Navigator.push(
                  ctx,
                  MaterialPageRoute(
                    builder: (_) => ChatScreen(threadId: thread.id),
                  ),
                );
              }
            }
          },
        );
      }
    }
  }

  void _handleDeliveryReceipt(Map<String, dynamic> receipt) {
    if (!state.hasValue) return;
    final messageId = receipt['messageId'];
    _updateMessageStatus(messageId, MessageStatus.delivered);
  }

  void _handleReadReceipt(Map<String, dynamic> receipt) {
    if (!state.hasValue) return;
    final messageIds = List<String>.from(receipt['messageIds']);
    for (final msgId in messageIds) {
      _updateMessageStatus(msgId, MessageStatus.read);
    }
  }

  void _handleConnectionOpened(String peerId) async {
    final myProfile = await ref.read(myProfileProvider.future);
    final messenger = ref.read(lanMessengerProvider);
    final localIp = await messenger.getLocalIp();
    final localPort = messenger.serverPort;

    if (myProfile != null) {
      String? imageBase64;
      if (myProfile.profileImagePath != null) {
        if (kIsWeb) {
          imageBase64 =
              myProfile.profileImagePath; // We store data URI directly on web
        } else {
          try {
            final file = File(myProfile.profileImagePath!);
            if (await file.exists()) {
              imageBase64 = base64Encode(await file.readAsBytes());
            }
          } catch (_) {}
        }
      }

      ref.read(peerServiceProvider).sendProfileSync(peerId, {
        'name': myProfile.name,
        'avatarIcon': myProfile.avatarIcon,
        'avatarColor': myProfile.avatarColor,
        'profileImageBase64': imageBase64,
        'profileUpdatedAt': myProfile.profileUpdatedAt?.toIso8601String(),
        'ipAddress': localIp,
        'port': localPort,
      });
    } else if (_myName != null) {
      ref.read(peerServiceProvider).sendProfileSync(peerId, {
        'name': _myName,
        'avatarIcon': 0xe491,
        'avatarColor': 0xFF6750A4,
        'profileUpdatedAt': DateTime.now().toIso8601String(),
        'ipAddress': localIp,
        'port': localPort,
      });
    }

    // Send history sync (last 10 messages)
    if (state.hasValue) {
      final thread = state.value!.where((t) => t.id == peerId).firstOrNull;
      if (thread != null && thread.messages.isNotEmpty) {
        final messagesToSend = thread.messages
            .skip(math.max(0, thread.messages.length - 10))
            .map((m) {
              final json = m.toJson();
              if (m.type != MessageType.activity && m.type != MessageType.game) {
                json.remove('fileData'); // Strip heavy base64 strings
              }
              return json;
            })
            .toList();

        final payload = {
          'type': 'history_sync',
          'threadId': myId,
          'messages': messagesToSend,
        };
        ref.read(peerServiceProvider).sendUrgentSignal(peerId, payload);
      }
    }

    _flushAllPendingQueues();
  }

  void _handleProfileSync(Map<String, dynamic> data) async {
    final peerId = data['peerId'] as String;
    final profile = data['profile'] as Map<String, dynamic>;

    String? localImagePath;
    if (profile['profileImageBase64'] != null) {
      localImagePath = await ref
          .read(storageServiceProvider)
          .saveProfileImageFromBase64(peerId, profile['profileImageBase64']);
    }

    final newUser = User(
      id: peerId,
      name: profile['name'],
      avatarIcon: profile['avatarIcon'],
      avatarColor: profile['avatarColor'],
      profileImagePath: localImagePath,
      profileUpdatedAt: profile['profileUpdatedAt'] != null
          ? DateTime.tryParse(profile['profileUpdatedAt'])
          : null,
      ipAddress: profile['ipAddress'],
      port: profile['port'],
    );

    final blockedList = await ref.read(blockedContactsProvider.future);
    if (blockedList.contains(peerId)) return;

    final contactsList = await ref.read(contactsProvider.future);
    final threadsList = state.value ?? [];

    final isKnownContact =
        contactsList.any((c) => c.id == peerId) ||
        threadsList.any((t) => t.id == peerId);

    if (isKnownContact) {
      // Update contact info without triggering the accept loop
      ref.read(contactsProvider.notifier).upsertContact(newUser);

      // Update existing thread to refresh UI instantly
      final threadIndex = threadsList.indexWhere((t) => t.id == peerId);
      if (threadIndex != -1) {
        final updatedThreads = List<ChatThread>.from(threadsList);
        updatedThreads[threadIndex] = updatedThreads[threadIndex].copyWith(
          peer: newUser,
        );
        state = AsyncData(updatedThreads);
        ref.read(storageServiceProvider).saveThreads(updatedThreads);
      }
      return;
    }

    // New, unknown contact
    if (_initiatedConnections.contains(peerId)) {
      _acceptPeer(newUser);
    } else {
      _requestAirDropInvite(newUser);
    }
  }

  final Set<String> _pendingInvites = {};
  final Map<String, List<Message>> _pendingInviteMessages = {};

  void _requestAirDropInvite(User user, {Message? message}) {
    if (message != null) {
      _pendingInviteMessages.putIfAbsent(user.id, () => []).add(message);
    }

    if (_pendingInvites.contains(user.id)) return;
    _pendingInvites.add(user.id);

    final ctx = globalNavigatorKey.currentContext;
    if (ctx == null) return;

    NotificationService.showConnectionRequestNotification(
      senderName: user.name,
      message: '${user.name} wants to connect with you.',
      onAccept: () {
        _acceptPeer(user);
      },
      onDecline: () {
        _rejectPeer(user.id);
      },
    );
  }

  void _rejectPeer(String id) {
    _pendingInvites.remove(id);
    _pendingInviteMessages.remove(id);
    ref.read(blockedContactsProvider.notifier).blockPeer(id);
  }

  void _acceptPeer(User user) {
    _pendingInvites.remove(user.id);
    ref.read(contactsProvider.notifier).upsertContact(user);

    if (state.hasValue) {
      final threads = List<ChatThread>.from(state.value!);
      final threadIndex = threads.indexWhere((t) => t.id == user.id);
      if (threadIndex != -1) {
        threads[threadIndex] = threads[threadIndex].copyWith(peer: user);
      } else {
        threads.insert(0, ChatThread(id: user.id, peer: user, messages: []));
      }
      state = AsyncData(threads);
      ref.read(storageServiceProvider).saveThreads(threads);

      if (_pendingInviteMessages.containsKey(user.id)) {
        final messages = _pendingInviteMessages.remove(user.id)!;
        for (final m in messages) {
          _handleIncomingMessage(m);
        }
      }
    }
  }

  void _updateMessageStatus(String messageId, MessageStatus newStatus) {
    if (!state.hasValue) return;
    final threads = List<ChatThread>.from(state.value!);
    bool updated = false;
    for (int i = 0; i < threads.length; i++) {
      final msgs = List<Message>.from(threads[i].messages);
      for (int j = msgs.length - 1; j >= 0; j--) {
        if (msgs[j].id == messageId) {
          if (msgs[j].status != MessageStatus.read) {
            msgs[j] = msgs[j].copyWith(status: newStatus);
            threads[i] = threads[i].copyWith(messages: msgs);
            updated = true;
          }
          break;
        }
      }
      if (updated) break;
    }
    if (updated) {
      state = AsyncData(threads);
      ref.read(storageServiceProvider).saveThreads(threads);
    }
  }

  Future<void> initializePeer(
    String? customId,
    String myName, {
    String? username,
  }) async {
    _myName = myName;
    await ref.read(peerServiceProvider).initialize(customId);
    try {
      final lanPort = await ref
          .read(lanMessengerProvider)
          .startServer(customId ?? 'unknown');
      final mdnsNotifier = ref.read(nearbyPeersProvider.notifier);
      await mdnsNotifier.startBroadcasting(
        myId ?? 'unknown',
        myName,
        username: username,
        port: lanPort,
      );
      await mdnsNotifier.startScanning(myId ?? 'unknown');
    } catch (e) {
      debugPrint('⚠️ Local Networking Initialization failed: $e');
    }
  }

  Future<void> reconnectSignaling() async {
    final currentId = myId;
    if (currentId != null) {
      debugPrint('🔄 Manually reconnecting signaling for ID: $currentId');
      await ref.read(peerServiceProvider).initialize(currentId);
    }
  }

  Future<void> connectToPeer(String peerId) async {
    final now = DateTime.now();
    if (_lastConnectAttempt.containsKey(peerId)) {
      final diff = now.difference(_lastConnectAttempt[peerId]!);
      if (diff.inSeconds < 3) return;
    }
    _lastConnectAttempt[peerId] = now;
    _initiatedConnections.add(peerId);

    ref.read(peerServiceProvider).connectToPeer(peerId);

    final mdnsPeers = ref.read(nearbyPeersProvider);
    var lanPeer = mdnsPeers.where((p) => p.id == peerId).firstOrNull;

    if (lanPeer == null || lanPeer.ipAddress == null) {
      final contacts = await ref.read(contactsProvider.future);
      lanPeer = contacts.where((c) => c.id == peerId).firstOrNull;
    }

    if (lanPeer != null && lanPeer.ipAddress != null && lanPeer.port != null) {
      final success = await ref
          .read(lanMessengerProvider)
          .connectToPeer(peerId, lanPeer.ipAddress!, lanPeer.port!);
      if (success) {
        ref.read(localWebrtcServiceProvider).connectData(peerId);
      }
    }
  }

  bool _trySend(String targetId, Message message, {bool fromQueue = false}) {
    bool sent = ref.read(lanMessengerProvider).sendMessage(targetId, message);
    if (!sent) {
      sent = ref
          .read(localWebrtcServiceProvider)
          .sendMessage(targetId, message);
    }
    if (!sent) {
      sent = ref.read(peerServiceProvider).sendMessage(targetId, message);
    }
    if (!sent) {
      // Trigger our full connect flow which includes reverse_connect_request
      connectToPeer(targetId);
      if (!fromQueue) {
        _outbox.add(OutboxEntry(
          targetPeerId: targetId,
          message: message,
          queuedAt: DateTime.now(),
        ));
        ref.read(storageServiceProvider).saveOutbox(_outbox.map((e) => e.toJson()).toList());
      } else {
        final idx = _outbox.indexWhere((e) => e.message.id == message.id && e.targetPeerId == targetId);
        if (idx != -1) {
          final old = _outbox[idx];
          _outbox[idx] = OutboxEntry(
            targetPeerId: targetId,
            message: message,
            queuedAt: old.queuedAt,
            retryCount: old.retryCount + 1,
          );
          ref.read(storageServiceProvider).saveOutbox(_outbox.map((e) => e.toJson()).toList());
        }
      }
    }
    return sent;
  }

  Future<void> updateMyProfile(
    String name,
    int iconCodePoint,
    int colorValue, {
    String? newImagePath,
    bool removeImage = false,
    String? about,
  }) async {
    final storage = ref.read(storageServiceProvider);
    String? finalImagePath;
    String? username;
    DateTime updateTime = DateTime.now();
    if (newImagePath != null) {
      finalImagePath = newImagePath;
    } else if (removeImage) {
      finalImagePath = null;
    } else {
      final oldProfile = await storage.loadUserProfile();
      finalImagePath = oldProfile?['profileImagePath'];
      username = oldProfile?['username'];
      about ??= oldProfile?['about'];
    }
    await storage.saveUserProfile(
      myId ?? '',
      name,
      username: username,
      avatarIcon: iconCodePoint,
      avatarColor: colorValue,
      profileImagePath: finalImagePath,
      profileUpdatedAt: updateTime,
      about: about,
    );
    _myName = name;
    final mdnsNotifier = ref.read(nearbyPeersProvider.notifier);
    await mdnsNotifier.startBroadcasting(
      myId ?? 'unknown',
      name,
      username: username,
    );
    ref.invalidate(myProfileProvider);
    if (state.hasValue) {
      String? imageBase64;
      if (finalImagePath != null) {
        if (kIsWeb) {
          imageBase64 = finalImagePath;
        } else {
          try {
            final file = File(finalImagePath);
            if (await file.exists()) {
              imageBase64 = base64Encode(await file.readAsBytes());
            }
          } catch (_) {}
        }
      }

      final profileData = {
        'name': name,
        'avatarIcon': iconCodePoint,
        'avatarColor': colorValue,
        'profileImageBase64': imageBase64,
        'profileUpdatedAt': updateTime.toIso8601String(),
        'about': about,
      };
      for (final thread in state.value!) {
        if (!thread.isGroup) {
          ref.read(peerServiceProvider).sendProfileSync(thread.id, profileData);
        }
      }
    }
  }

  void startNewChat(String peerId, {String? peerName}) {
    if (!state.hasValue) return;
    final threads = List<ChatThread>.from(state.value!);
    if (!threads.any((t) => t.id == peerId)) {
      // Try to get real name from contacts first
      String resolvedName = peerName ?? 'Peer $peerId';
      final contacts = ref.read(contactsProvider).value ?? [];
      final knownContact = contacts.where((c) => c.id == peerId).firstOrNull;
      if (knownContact != null && !_isPlaceholderName(knownContact.name)) {
        resolvedName = knownContact.name;
      }

      threads.insert(
        0,
        ChatThread(
          id: peerId,
          peer: User(
            id: peerId,
            name: resolvedName,
            avatarIcon: knownContact?.avatarIcon ?? 0xe491,
            avatarColor: knownContact?.avatarColor ?? 0xFF6750A4,
          ),
          messages: [],
        ),
      );
      state = AsyncData(threads);
      ref.read(storageServiceProvider).saveThreads(threads);
    }
    connectToPeer(peerId);
  }

  void createGroup(String groupName, List<User> members, {String? description, String? emoji, int? color, String? imagePath}) {
    if (!state.hasValue) return;
    final threads = List<ChatThread>.from(state.value!);
    final groupId = const Uuid().v4();
    final groupThread = ChatThread(
      id: groupId,
      peer: User(
        id: groupId,
        name: groupName,
        avatarIcon: 0xe886,
        avatarColor: 0xFF2E7D32,
      ),
      messages: [],
      isGroup: true,
      groupName: groupName,
      groupImagePath: imagePath,
      groupDescription: description,
      groupEmoji: emoji,
      groupColor: color,
      members: members,
    );
    threads.insert(0, groupThread);
    state = AsyncData(threads);
    ref.read(storageServiceProvider).saveThreads(threads);
    ref.read(selectedThreadIdProvider.notifier).select(groupId);
    sendMessage(
      groupId,
      'Group "$groupName" created',
      type: MessageType.system,
    );
  }

  void updateGroupMembers(String groupId, List<User> members) {
    if (!state.hasValue) return;
    final threads = List<ChatThread>.from(state.value!);
    final threadIndex = threads.indexWhere((t) => t.id == groupId);
    if (threadIndex != -1) {
      threads[threadIndex] = threads[threadIndex].copyWith(members: members);
      state = AsyncData(threads);
      ref.read(storageServiceProvider).saveThreads(threads);
    }
  }

  Future<void> sendMessage(
    String threadId,
    String text, {
    MessageType type = MessageType.text,
    String? localFilePath,
    String? fileName,
    String? fileData,
  }) async {
    if (!state.hasValue) return;
    final threads = List<ChatThread>.from(state.value!);
    final threadIndex = threads.indexWhere((t) => t.id == threadId);
    if (threadIndex != -1) {
      final thread = threads[threadIndex];
      final msg = Message(
        id: const Uuid().v4(),
        senderId: myId ?? 'me',
        senderName: _myName ?? 'Me',
        text: text,
        timestamp: DateTime.now(),
        status: MessageStatus.sending,
        type: type,
        localFilePath: localFilePath,
        fileName: fileName,
        fileData: fileData,
        groupId: thread.isGroup ? thread.id : null,
        groupName: thread.isGroup ? thread.groupName : null,
      );
      final updatedMessages = List<Message>.from(thread.messages)..add(msg);

      if (type == MessageType.text) {
        ref
            .read(gameControllerProvider.notifier)
            .checkGuess(text, myId ?? 'me');
      }

      threads[threadIndex] = thread.copyWith(messages: updatedMessages);
      state = AsyncData(threads);
      ref.read(storageServiceProvider).saveThreads(threads);

      bool sent = false;
      if (thread.isGroup) {
        for (final member in thread.members) {
          if (member.id != myId && _trySend(member.id, msg)) sent = true;
        }
      } else {
        sent = _trySend(threadId, msg);
      }
      _updateMessageStatus(
        msg.id,
        sent ? MessageStatus.sent : MessageStatus.pending,
      );
    }
  }

  Future<void> sendMediaMessage(
    String threadId,
    String text,
    MessageType type,
    Uint8List fileBytes,
    String originalName,
  ) async {
    if (!state.hasValue) return;
    final threads = List<ChatThread>.from(state.value!);
    final threadIndex = threads.indexWhere((t) => t.id == threadId);
    if (threadIndex == -1) return;

    final thread = threads[threadIndex];
    final messageId = const Uuid().v4();
    final sanitizedName = originalName.replaceAll(' ', '-');
    final fileName = '${messageId}_$sanitizedName';

    // We store fileData temporarily so UI knows it's incoming/outgoing
    final msg = Message(
      id: messageId,
      senderId: myId ?? 'me',
      senderName: _myName ?? 'Me',
      text: text,
      timestamp: DateTime.now(),
      status: MessageStatus.sending,
      type: type,
      localFilePath: null, // Will update when sent if native
      fileName: fileName,
      fileData:
          '[MEDIA_TRANSFERRING]', // Placeholder to prevent base64 blowup in JSON
      groupId: thread.isGroup ? thread.id : null,
      groupName: thread.isGroup ? thread.groupName : null,
    );

    final updatedMessages = List<Message>.from(thread.messages)..add(msg);
    threads[threadIndex] = thread.copyWith(messages: updatedMessages);
    state = AsyncData(threads);
    // Don't save to storage until transfer completes or we just save the placeholder.
    ref.read(storageServiceProvider).saveThreads(threads);

    // Send message metadata via normal channel
    bool sentMsg = false;
    if (thread.isGroup) {
      for (final member in thread.members) {
        if (member.id != myId && _trySend(member.id, msg)) sentMsg = true;
      }
    } else {
      sentMsg = _trySend(threadId, msg);
    }

    if (sentMsg) {
      // Start chunked transfer
      if (thread.isGroup) {
        for (final member in thread.members) {
          if (member.id != myId) {
            await ref
                .read(fileTransferProvider)
                .sendFileFromBytes(
                  member.id,
                  fileBytes,
                  fileName,
                  fileId: messageId,
                );
          }
        }
      } else {
        await ref
            .read(fileTransferProvider)
            .sendFileFromBytes(
              threadId,
              fileBytes,
              fileName,
              fileId: messageId,
            );
      }

      // Save it locally for ourselves!
      final path = await ref
          .read(storageServiceProvider)
          .saveMediaFile(messageId, fileBytes, fileName);
      if (path != null) {
        _updateMediaMessagePath(messageId, path);
      }
    } else {
      _updateMessageStatus(msg.id, MessageStatus.failed);
    }
  }

  void _updateMediaMessagePath(String messageId, String path) {
    if (!state.hasValue) return;
    final threads = List<ChatThread>.from(state.value!);
    bool updated = false;
    for (int i = 0; i < threads.length; i++) {
      final msgs = List<Message>.from(threads[i].messages);
      final mIdx = msgs.indexWhere((m) => m.id == messageId);
      if (mIdx != -1) {
        msgs[mIdx] = msgs[mIdx].copyWith(
          localFilePath: kIsWeb ? null : path,
          fileData: kIsWeb ? path : null,
          status: MessageStatus.sent,
        );
        threads[i] = threads[i].copyWith(messages: msgs);
        updated = true;
        break;
      }
    }
    if (updated) {
      state = AsyncData(threads);
      ref.read(storageServiceProvider).saveThreads(threads);
    }
  }

  void syncActivityUpdate(String threadId, String messageId, String fileData, {bool broadcast = true}) {
    if (!state.hasValue) return;
    final threads = List<ChatThread>.from(state.value!);
    final threadIndex = threads.indexWhere((t) => t.id == threadId);
    if (threadIndex != -1) {
      final thread = threads[threadIndex];
      final msgIndex = thread.messages.indexWhere((m) => m.id == messageId);
      if (msgIndex == -1) return;
      
      // Check if it's already the same (prevents unnecessary re-builds)
      if (thread.messages[msgIndex].fileData == fileData) return;

      final updatedMessages = List<Message>.from(thread.messages);
      final oldMsg = updatedMessages[msgIndex];
      updatedMessages[msgIndex] = oldMsg.copyWith(fileData: fileData);
      threads[threadIndex] = thread.copyWith(messages: updatedMessages);
      state = AsyncData(threads);
      ref.read(storageServiceProvider).saveThreads(threads);

      if (broadcast) {
        final payload = {
          'type': 'activity_sync',
          'threadId': threadId,
          'messageId': messageId,
          'fileData': fileData,
        };
        if (thread.isGroup) {
          for (final member in thread.members) {
            if (member.id != myId) _trySendSyncPayload(member.id, payload);
          }
        } else {
          _trySendSyncPayload(threadId, payload);
        }
      }
    }
  }

  void _trySendSyncPayload(String targetId, Map<String, dynamic> payload) {
    if (!ref.read(lanMessengerProvider).sendCustomData(targetId, payload)) {
      ref.read(peerServiceProvider).sendCustomData(targetId, payload);
    }
  }

  void _handleHistorySync(Map<String, dynamic> data) {
    if (!state.hasValue) return;
    final threadId = data['threadId'] as String;
    if (threadId == myId) return; // Reject history for our own ID
    final messagesRaw = data['messages'] as List<dynamic>;
    if (messagesRaw.isEmpty) return;

    final incomingMessages = messagesRaw
        .map((m) => Message.fromJson(m as Map<String, dynamic>))
        .toList();

    final threads = List<ChatThread>.from(state.value!);
    final tIdx = threads.indexWhere((t) => t.id == threadId);

    if (tIdx != -1) {
      final thread = threads[tIdx];
      final combinedMap = {for (var m in thread.messages) m.id: m};

      bool updated = false;
      for (final inc in incomingMessages) {
        if (!combinedMap.containsKey(inc.id)) {
          combinedMap[inc.id] = inc;
          updated = true;
        }
      }

      if (updated) {
        final combinedList = combinedMap.values.toList()
          ..sort((a, b) => a.timestamp.compareTo(b.timestamp));

        threads[tIdx] = thread.copyWith(messages: combinedList);
        state = AsyncData(threads);
        ref.read(storageServiceProvider).saveThreads(threads);
      }
    } else {
      // Create new thread if missing (e.g. they sent messages while we were completely offline and deleted thread)
      final sorted = incomingMessages
        ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
      final contacts = ref.read(contactsProvider).value ?? [];
      final fallbackName = incomingMessages.isNotEmpty
          ? (incomingMessages.first.senderName ?? 'Unknown')
          : 'Unknown';
      final peer =
          contacts.where((c) => c.id == threadId).firstOrNull ??
          User(
            id: threadId,
            name: fallbackName,
            avatarIcon: 0xe491,
            avatarColor: 0xFF6750A4,
          );
      final newThread = ChatThread(
        id: threadId,
        peer: peer,
        isGroup: false,
        members: [],
        messages: sorted,
      );
      threads.insert(0, newThread);
      state = AsyncData(threads);
      ref.read(storageServiceProvider).saveThreads(threads);
    }
  }

  void _handleActivitySync(Map<String, dynamic> data) {
    if (!state.hasValue) return;
    final messageId = data['messageId'] as String;
    final fileData = data['fileData'] as String;
    final threads = List<ChatThread>.from(state.value!);
    for (int tIdx = 0; tIdx < threads.length; tIdx++) {
      final thread = threads[tIdx];
      final mIdx = thread.messages.indexWhere((m) => m.id == messageId);
      if (mIdx != -1) {
        final updatedMessages = List<Message>.from(thread.messages);
        updatedMessages[mIdx] = updatedMessages[mIdx].copyWith(
          fileData: fileData,
        );
        threads[tIdx] = thread.copyWith(messages: updatedMessages);
        state = AsyncData(threads);
        ref.read(storageServiceProvider).saveThreads(threads);
        break;
      }
    }
  }

  void sendTypingIndicator(String threadId) {
    if (!state.hasValue) return;
    final threads = state.value!;
    final thread = threads.firstWhere(
      (t) => t.id == threadId,
      orElse: () => threads.first,
    );
    final myId = ref.read(peerServiceProvider).myId ?? 'me';

    if (thread.isGroup) {
      for (final member in thread.members) {
        if (member.id != myId) {
          ref.read(lanMessengerProvider).sendTypingIndicator(member.id);
          ref.read(peerServiceProvider).sendTypingIndicator(member.id);
        }
      }
    } else {
      ref.read(lanMessengerProvider).sendTypingIndicator(threadId);
      ref.read(peerServiceProvider).sendTypingIndicator(threadId);
    }
  }

  void sendReadReceipt(String threadId, List<String> messageIds) {
    if (messageIds.isEmpty) return;
    if (!state.hasValue) return;
    // Update local DB first
    final threads = List<ChatThread>.from(state.value!);
    final threadIndex = threads.indexWhere((t) => t.id == threadId);
    ChatThread? thread;
    if (threadIndex != -1) {
      thread = threads[threadIndex];
      bool updated = false;
      final msgs = List<Message>.from(thread.messages);
      for (int i = 0; i < msgs.length; i++) {
        if (messageIds.contains(msgs[i].id) &&
            msgs[i].status != MessageStatus.read) {
          msgs[i] = msgs[i].copyWith(status: MessageStatus.read);
          updated = true;
        }
      }
      if (updated) {
        threads[threadIndex] = thread.copyWith(messages: msgs);
        state = AsyncData(threads);
        ref.read(storageServiceProvider).saveThreads(threads);
      }
    }

    final myId = ref.read(peerServiceProvider).myId ?? 'me';
    // Send over network
    if (thread != null && thread.isGroup) {
      for (final member in thread.members) {
        if (member.id != myId) {
          ref.read(lanMessengerProvider).sendReadReceipt(member.id, messageIds);
          ref.read(peerServiceProvider).sendReadReceipt(member.id, messageIds);
        }
      }
    } else {
      ref.read(lanMessengerProvider).sendReadReceipt(threadId, messageIds);
      ref.read(peerServiceProvider).sendReadReceipt(threadId, messageIds);
    }
  }

  void markAllRead(String threadId) {
    if (!state.hasValue) return;
    final threads = List<ChatThread>.from(state.value!);
    final thread = threads.firstWhere(
      (t) => t.id == threadId,
      orElse: () => threads.first,
    ); // fallback
    if (thread.id != threadId) return;

    final unreadIds = thread.messages
        .where((m) => m.senderId != myId && m.status != MessageStatus.read)
        .map((m) => m.id)
        .toList();

    if (unreadIds.isNotEmpty) {
      // Let sendReadReceipt handle the status updates since it already modifies state.
      sendReadReceipt(threadId, unreadIds);
    }
  }

  void updatePeerName(String threadId, String newName) {
    if (!state.hasValue) return;
    final threads = List<ChatThread>.from(state.value!);
    final idx = threads.indexWhere((t) => t.id == threadId);
    if (idx != -1 && !threads[idx].isGroup) {
      threads[idx] = threads[idx].copyWith(
        peer: threads[idx].peer.copyWith(name: newName),
      );
      state = AsyncData(threads);
      ref.read(storageServiceProvider).saveThreads(threads);
    }
  }

  void deleteThread(String threadId) {
    if (!state.hasValue) return;
    final threads = List<ChatThread>.from(state.value!);
    threads.removeWhere((t) => t.id == threadId);
    state = AsyncData(threads);
    ref.read(storageServiceProvider).saveThreads(threads);
  }

  void deleteMessages(String threadId, List<String> messageIds) {
    if (!state.hasValue) return;
    final threads = List<ChatThread>.from(state.value!);
    final threadIndex = threads.indexWhere((t) => t.id == threadId);
    if (threadIndex != -1) {
      final oldThread = threads[threadIndex];
      final newMessages = oldThread.messages
          .where((m) => !messageIds.contains(m.id))
          .toList();
      threads[threadIndex] = ChatThread(
        id: oldThread.id,
        peer: oldThread.peer,
        messages: newMessages,
        isGroup: oldThread.isGroup,
        groupName: oldThread.groupName,
        members: oldThread.members,
      );
      state = AsyncData(threads);
      ref.read(storageServiceProvider).saveThreads(threads);
    }
  }

  void forwardMessages(String targetThreadId, List<Message> messages) {
    for (final msg in messages) {
      sendMessage(
        targetThreadId,
        msg.text,
        type: msg.type,
        localFilePath: msg.localFilePath,
        fileName: msg.fileName,
      );
    }
  }

  void clearMessages(String threadId) {
    if (!state.hasValue) return;
    final threads = List<ChatThread>.from(state.value!);
    final threadIndex = threads.indexWhere((t) => t.id == threadId);
    if (threadIndex != -1) {
      final oldThread = threads[threadIndex];
      threads[threadIndex] = ChatThread(
        id: oldThread.id,
        peer: oldThread.peer,
        messages: [],
      );
      state = AsyncData(threads);
      ref.read(storageServiceProvider).saveThreads(threads);
    }
  }

  void updateGroupProfile(String groupId, String? name, String? imagePath, {String? description, String? emoji, int? color}) {
    if (!state.hasValue) return;
    final threads = List<ChatThread>.from(state.value!);
    final threadIndex = threads.indexWhere((t) => t.id == groupId);
    if (threadIndex != -1) {
      final oldThread = threads[threadIndex];
      threads[threadIndex] = oldThread.copyWith(
        groupName: name ?? oldThread.groupName,
        groupImagePath: imagePath ?? oldThread.groupImagePath,
        groupDescription: description ?? oldThread.groupDescription,
        groupEmoji: emoji ?? oldThread.groupEmoji,
        groupColor: color ?? oldThread.groupColor,
        peer: oldThread.peer.copyWith(
          name: name ?? oldThread.groupName,
          profileImagePath: imagePath ?? oldThread.groupImagePath,
        ),
      );
      state = AsyncData(threads);
      ref.read(storageServiceProvider).saveThreads(threads);
    }
  }

  void joinGroup(String groupId, String groupName, String? imagePath) {
    if (!state.hasValue) return;
    final threads = List<ChatThread>.from(state.value!);
    final threadIndex = threads.indexWhere((t) => t.id == groupId);

    if (threadIndex == -1) {
      final myId = ref.read(peerServiceProvider).myId ?? 'me';
      final myName = this.myName ?? 'Peer $myId';

      final newGroup = ChatThread(
        id: groupId,
        peer: User(
          id: groupId,
          name: groupName,
          avatarIcon: 0xe886,
          avatarColor: 0xFF2E7D32,
        ),
        messages: [],
        isGroup: true,
        groupName: groupName,
        groupImagePath: imagePath,
        members: [
          User(
            id: myId,
            name: myName,
            avatarIcon: 0xe491,
            avatarColor: 0xFF6750A4,
          ),
        ],
      );
      threads.insert(0, newGroup);
      state = AsyncData(threads);
      ref.read(storageServiceProvider).saveThreads(threads);
    }
  }

  static bool _isPlaceholderName(String name) {
    return name == 'Unknown' ||
        name.startsWith('Peer ') ||
        name == 'Scanned Peer';
  }
}

final chatThreadsProvider =
    AsyncNotifierProvider<ChatThreadsNotifier, List<ChatThread>>(() {
      return ChatThreadsNotifier();
    });

final singleThreadProvider = Provider.family<ChatThread?, String>((ref, id) {
  final asyncThreads = ref.watch(chatThreadsProvider);
  return asyncThreads.maybeWhen(
    data: (threads) => threads.where((t) => t.id == id).firstOrNull,
    orElse: () => null,
  );
});
