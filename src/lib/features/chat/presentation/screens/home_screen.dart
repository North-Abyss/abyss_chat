import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:abyss_chat/features/chat/domain/chat_controller.dart';
import 'package:abyss_chat/features/chat/domain/models/chat_thread.dart';
import 'package:abyss_chat/features/chat/presentation/screens/chat_screen.dart';
import 'package:abyss_chat/network/mdns_service.dart';
import 'package:abyss_chat/core/widgets/abyss_snackbar.dart';
import 'package:abyss_chat/core/widgets/user_avatar.dart';
import 'package:abyss_chat/network/notification_service.dart';
import 'package:intl/intl.dart';
import 'package:abyss_chat/features/contacts/presentation/screens/contact_profile_screen.dart';
import 'package:abyss_chat/features/groups/presentation/screens/create_group_screen.dart';
import 'package:abyss_chat/core/widgets/user_search_delegate.dart';
import 'package:abyss_chat/features/qr/presentation/screens/qr_scan_screen.dart';
import 'package:abyss_chat/features/qr/presentation/screens/my_qr_screen.dart';
import 'package:abyss_chat/features/contacts/presentation/screens/contacts_screen.dart';
import 'package:abyss_chat/features/contacts/domain/models/user.dart';
import 'package:abyss_chat/features/settings/domain/settings_controller.dart';
import 'package:abyss_chat/features/settings/presentation/screens/welcome_guide_screen.dart';

class HomeScreen extends ConsumerWidget {
  final bool isDesktop;
  const HomeScreen({super.key, this.isDesktop = false});

  void _showNewChatDialog(BuildContext context, WidgetRef ref) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Connect to Peer'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            labelText: "Enter Friend's UUID",
            hintText: 'e.g. 1a2b3c4d',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final peerId = controller.text.trim();
              if (peerId.isNotEmpty) {
                ref.read(chatThreadsProvider.notifier).startNewChat(peerId);
                Navigator.pop(context);
                if (isDesktop) {
                  ref.read(selectedThreadIdProvider.notifier).select(peerId);
                } else {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ChatScreen(threadId: peerId),
                    ),
                  );
                }
              }
            },
            child: const Text('Connect'),
          ),
        ],
      ),
    );
  }

  void _showConnectByIdDialog(BuildContext context, WidgetRef ref) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Text('Connect to Peer'),
          content: TextField(
            controller: controller,
            decoration: const InputDecoration(
              hintText: 'Enter Peer ID',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.all(Radius.circular(12)),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton.tonal(
              onPressed: () {
                if (controller.text.trim().isNotEmpty) {
                  ref
                      .read(chatThreadsProvider.notifier)
                      .startNewChat(controller.text.trim());
                  Navigator.pop(context);
                }
              },
              child: const Text('Connect'),
            ),
          ],
        );
      },
    );
  }

  void _showNearbyPeersDialog(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (context) {
        String searchQuery = '';
        return StatefulBuilder(
          builder: (context, setState) {
            return Consumer(
              builder: (context, ref, child) {
                final allPeers = ref.watch(nearbyPeersProvider);
                final peers = allPeers.where((p) {
                  final query = searchQuery.toLowerCase();
                  final nameMatches = p.name.toLowerCase().contains(query);
                  final usernameMatches =
                      p.username?.toLowerCase().contains(query) ?? false;
                  return nameMatches || usernameMatches;
                }).toList();

                return Dialog(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    constraints: BoxConstraints(
                      maxHeight: MediaQuery.of(context).size.height * 0.7,
                      maxWidth: 400,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Nearby Users (mDNS)',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          decoration: const InputDecoration(
                            hintText: 'Search by name or @username...',
                            prefixIcon: Icon(Icons.search),
                            isDense: true,
                          ),
                          onChanged: (val) {
                            setState(() {
                              searchQuery = val;
                            });
                          },
                        ),
                        const SizedBox(height: 16),
                        if (peers.isEmpty)
                          const Padding(
                            padding: EdgeInsets.all(16.0),
                            child: Text(
                              'No users found on local network matching search criteria.',
                            ),
                          )
                        else
                          Expanded(
                            child: ListView.builder(
                              shrinkWrap: true,
                              itemCount: peers.length,
                              itemBuilder: (context, index) {
                                final peer = peers[index];
                                return ListTile(
                                  leading: UserAvatar(user: peer, radius: 20),
                                  title: Text(peer.name),
                                  subtitle: Text(
                                    peer.username != null
                                        ? '@${peer.username}'
                                        : 'ID: ${peer.id}',
                                  ),
                                  trailing: FilledButton.tonal(
                                    onPressed: () {
                                      ref
                                          .read(chatThreadsProvider.notifier)
                                          .startNewChat(
                                            peer.id,
                                            peerName: peer.name,
                                          );
                                      Navigator.pop(context);
                                      if (isDesktop) {
                                        ref
                                            .read(
                                              selectedThreadIdProvider.notifier,
                                            )
                                            .select(peer.id);
                                      } else {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) =>
                                                ChatScreen(threadId: peer.id),
                                          ),
                                        );
                                      }
                                    },
                                    child: const Text('Connect'),
                                  ),
                                );
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncThreads = ref.watch(chatThreadsProvider);
    final selectedId = ref.watch(selectedThreadIdProvider);
    final myId = ref.read(chatThreadsProvider.notifier).myId;

    final appSettingsAsync = ref.watch(appSettingsProvider);
    if (appSettingsAsync is AsyncData) {
      final settings = appSettingsAsync.value!;
      if (!settings.hasSeenWelcomeGuide) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          ref.read(appSettingsProvider.notifier).updateSettings(
                settings.copyWith(hasSeenWelcomeGuide: true),
              );
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const WelcomeGuideScreen()),
          );
        });
      }
    }

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).appBarTheme.backgroundColor,
        foregroundColor: Theme.of(context).appBarTheme.foregroundColor,
        title: Padding(
          padding: const EdgeInsets.only(left: 8.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Abyss Chat',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
              ),
              if (myId != null)
                GestureDetector(
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: myId));
                    NotificationService.showMessageNotification(
                      'Abyss Chat',
                      'Copied ID to clipboard',
                    );
                  },
                  child: Container(
                    margin: const EdgeInsets.only(top: 2),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: Theme.of(
                        context,
                      ).colorScheme.primaryContainer.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: Theme.of(
                          context,
                        ).colorScheme.primary.withValues(alpha: 0.2),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.copy,
                          size: 10,
                          color: Theme.of(
                            context,
                          ).colorScheme.onPrimaryContainer,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            'ID: $myId',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: Theme.of(
                                context,
                              ).colorScheme.onPrimaryContainer,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        centerTitle: false,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh Connection',
            onPressed: () {
              ref.read(chatThreadsProvider.notifier).reconnectSignaling();
              AbyssSnackBar.show(
                context,
                'Reconnecting to signaling server...',
                type: SnackBarType.info,
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.qr_code_scanner),
            onPressed: () async {
              final result = await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const QRScanScreen()),
              );
              if (result != null && result is String) {
                String threadIdToOpen = result;

                try {
                  final Map<String, dynamic> decoded = jsonDecode(result);
                  if (decoded['type'] == 'group_join') {
                    final groupId = decoded['id'] as String;
                    final groupName = decoded['name'] as String;
                    ref
                        .read(chatThreadsProvider.notifier)
                        .joinGroup(groupId, groupName, null);
                    threadIdToOpen = groupId;
                  } else {
                    // Manual P2P QR payload
                    final peerId = decoded['id'] as String;
                    final peerName =
                        decoded['name'] as String? ?? 'Scanned Peer';
                    final ip = decoded['ip'] as String?;
                    final port = decoded['port'] as int?;

                    if (ip != null && port != null) {
                      // Add to mDNS provider manually to trigger local routing
                      final manualPeer = User(
                        id: peerId,
                        name: peerName,
                        ipAddress: ip,
                        port: port,
                        avatarIcon: 0xe491,
                        avatarColor: 0xFF6750A4,
                      );
                      ref
                          .read(nearbyPeersProvider.notifier)
                          .addManualPeer(manualPeer);

                      // Pre-connect LAN socket
                      ref
                          .read(lanMessengerProvider)
                          .connectToPeer(peerId, ip, port);
                    }

                    ref
                        .read(chatThreadsProvider.notifier)
                        .startNewChat(peerId, peerName: peerName);
                    threadIdToOpen = peerId;
                  }
                } catch (e) {
                  // Not JSON, assume direct Peer ID
                  ref
                      .read(chatThreadsProvider.notifier)
                      .startNewChat(result, peerName: 'Scanned Peer');
                }

                if (isDesktop) {
                  ref
                      .read(selectedThreadIdProvider.notifier)
                      .select(threadIdToOpen);
                } else {
                  if (context.mounted) {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ChatScreen(threadId: threadIdToOpen),
                      ),
                    );
                  }
                }
              }
            },
          ),
          IconButton(
            icon: const Icon(Icons.qr_code_2),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const MyQRScreen()),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: () async {
              final selectedId = await showSearch(
                context: context,
                delegate: UserSearchDelegate(ref, isDesktop: isDesktop),
              );
              if (selectedId != null) {
                if (isDesktop) {
                  ref
                      .read(selectedThreadIdProvider.notifier)
                      .select(selectedId);
                } else {
                  if (context.mounted) {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ChatScreen(threadId: selectedId),
                      ),
                    );
                  }
                }
              }
            },
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            onSelected: (value) {
              if (value == 'scan') {
                _showNearbyPeersDialog(context, ref);
              } else if (value == 'connect') {
                _showConnectByIdDialog(context, ref);
              }
            },
            itemBuilder: (context) => [
              if (!kIsWeb)
                const PopupMenuItem(
                  value: 'scan',
                  child: Text('Radar (Local Scan)'),
                ),
              const PopupMenuItem(
                value: 'connect',
                child: Text('Connect via ID'),
              ),
            ],
          ),
        ],
      ),
      body: asyncThreads.when(
        data: (rawThreads) {
          if (rawThreads.isEmpty) {
            return Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(32.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.chat_bubble_outline,
                      size: 64,
                      color: Theme.of(
                        context,
                      ).colorScheme.primary.withValues(alpha: 0.5),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'No active chats yet',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Connect with a friend to start chatting securely.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 24),
                    FilledButton.icon(
                      onPressed: () => _showConnectByIdDialog(context, ref),
                      icon: const Icon(Icons.person_add),
                      label: const Text('Connect via ID'),
                    ),
                  ],
                ),
              ),
            );
          }

          final threads = List<ChatThread>.from(rawThreads);
          threads.sort((a, b) {
            final aFav = !a.isGroup && a.peer.isFavorite;
            final bFav = !b.isGroup && b.peer.isFavorite;
            
            if (aFav && !bFav) return -1;
            if (!aFav && bFav) return 1;
            
            final aTime = a.messages.isNotEmpty ? a.messages.last.timestamp : DateTime.fromMillisecondsSinceEpoch(0);
            final bTime = b.messages.isNotEmpty ? b.messages.last.timestamp : DateTime.fromMillisecondsSinceEpoch(0);
            return bTime.compareTo(aTime); // Descending
          });

          return ListView.builder(
            itemCount: threads.length,
            itemBuilder: (context, index) {
              final thread = threads[index];
              final lastMessage = thread.messages.isNotEmpty
                  ? thread.messages.last
                  : null;
              final isSelected = isDesktop && selectedId == thread.id;

              return Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8.0,
                  vertical: 4.0,
                ),
                child: Card(
                  elevation: isSelected ? 4 : 1,
                  shadowColor: Theme.of(
                    context,
                  ).colorScheme.shadow.withValues(alpha: 0.1),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    selected: isSelected,
                    selectedTileColor: Theme.of(
                      context,
                    ).colorScheme.primaryContainer.withValues(alpha: 0.5),
                    leading: Stack(
                      children: [
                        UserAvatar(
                          user: thread.peer,
                          radius: 24,
                          overrideEmoji: thread.isGroup ? thread.groupEmoji : null,
                        ),
                        if (thread.isGroup)
                          Positioned(
                            bottom: 0,
                            right: 0,
                            child: Container(
                              padding: const EdgeInsets.all(2),
                              decoration: BoxDecoration(
                                color: Theme.of(
                                  context,
                                ).scaffoldBackgroundColor,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.group,
                                size: 14,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                            ),
                          ),
                      ],
                    ),
                    title: Text(
                      thread.isGroup
                          ? (thread.groupName ?? 'Group')
                          : thread.peer.name,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      lastMessage?.text ?? 'No messages yet',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        if (lastMessage != null)
                          Text(
                            _formatDate(lastMessage.timestamp),
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: thread.unreadCount > 0
                                      ? Theme.of(context).colorScheme.primary
                                      : null,
                                ),
                          ),
                        if (thread.unreadCount > 0)
                          Container(
                            margin: const EdgeInsets.only(top: 4),
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.primary,
                              shape: BoxShape.circle,
                            ),
                            child: Text(
                              '${thread.unreadCount}',
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.onPrimary,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                      ],
                    ),
                    onLongPress: () {
                      showDialog(
                        context: context,
                        builder: (context) => Dialog(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Container(
                            constraints: const BoxConstraints(maxWidth: 350),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  ListTile(
                                    leading: const Icon(Icons.person),
                                    title: const Text('View Profile'),
                                    onTap: () {
                                      Navigator.pop(context);
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => ContactProfileScreen(
                                            peer: thread.peer,
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                  ListTile(
                                    leading: const Icon(Icons.clear_all),
                                    title: const Text('Clear Messages'),
                                    onTap: () {
                                      ref
                                          .read(chatThreadsProvider.notifier)
                                          .clearMessages(thread.id);
                                      Navigator.pop(context);
                                    },
                                  ),
                                  ListTile(
                                    leading: const Icon(
                                      Icons.delete,
                                      color: Colors.red,
                                    ),
                                    title: const Text(
                                      'Delete Chat',
                                      style: TextStyle(color: Colors.red),
                                    ),
                                    onTap: () {
                                      ref
                                          .read(chatThreadsProvider.notifier)
                                          .deleteThread(thread.id);
                                      if (isDesktop && selectedId == thread.id) {
                                        ref
                                            .read(selectedThreadIdProvider.notifier)
                                            .select(null);
                                      }
                                      Navigator.pop(context);
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                    onTap: () {
                      if (isDesktop) {
                        ref
                            .read(selectedThreadIdProvider.notifier)
                            .select(thread.id);
                      } else {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) =>
                                ChatScreen(threadId: thread.id),
                          ),
                        );
                      }
                    },
                  ),
                ),
              );
            },
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => Center(child: Text('Error: $err')),
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: null,
        onPressed: () {
          showDialog(
            context: context,
            builder: (context) => Dialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: Container(
                constraints: const BoxConstraints(maxWidth: 350),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ListTile(
                        leading: const Icon(Icons.person_add),
                        title: const Text('New Chat'),
                        onTap: () {
                          Navigator.pop(context);
                          _showNewChatDialog(context, ref);
                        },
                      ),
                      ListTile(
                        leading: const Icon(Icons.contacts),
                        title: const Text('Contacts'),
                        onTap: () {
                          Navigator.pop(context);
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const ContactsScreen(),
                            ),
                          );
                        },
                      ),
                      ListTile(
                        leading: const Icon(Icons.group_add),
                        title: const Text('New Group'),
                        onTap: () {
                          Navigator.pop(context);
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const CreateGroupScreen(),
                            ),
                          );
                        },
                      ),
                      if (!kIsWeb)
                        ListTile(
                          leading: const Icon(Icons.radar),
                          title: const Text('Scan Nearby (mDNS)'),
                          onTap: () {
                            Navigator.pop(context);
                            _showNearbyPeersDialog(context, ref);
                          },
                        )
                      else
                        ListTile(
                          leading: Icon(
                            Icons.radar,
                            color: Theme.of(context).disabledColor,
                          ),
                          title: Text(
                            'Scan Nearby (Native Only)',
                            style: TextStyle(
                              color: Theme.of(context).disabledColor,
                            ),
                          ),
                          onTap: () {
                            Navigator.pop(context);
                            AbyssSnackBar.show(
                              context,
                              'Local network scanning (mDNS) is not supported in web browsers due to security restrictions. Please use Connect via ID.',
                              type: SnackBarType.info,
                            );
                          },
                        ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
        child: const Icon(Icons.message),
      ),
    );
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date);
    if (difference.inDays == 0 && now.day == date.day) {
      return DateFormat.jm().format(date); // e.g. 5:30 PM
    } else if (difference.inDays == 1 ||
        (difference.inDays == 0 && now.day != date.day)) {
      return 'Yesterday';
    } else if (difference.inDays < 7) {
      return DateFormat.E().format(date); // e.g. Mon
    } else {
      return DateFormat('dd/MM/yy').format(date);
    }
  }
}
