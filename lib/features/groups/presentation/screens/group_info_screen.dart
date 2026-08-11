import 'dart:io';
//import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
//import 'package:qr_flutter/qr_flutter.dart';
import 'package:abyss_chat/features/chat/domain/models/chat_thread.dart';
import 'package:abyss_chat/features/contacts/domain/models/user.dart';
import 'package:abyss_chat/features/chat/domain/chat_controller.dart';
import 'package:abyss_chat/features/contacts/domain/contacts_controller.dart';
import 'package:abyss_chat/network/mdns_service.dart';
import 'package:abyss_chat/core/widgets/user_avatar.dart';
import 'package:abyss_chat/features/groups/presentation/screens/group_qr_screen.dart';

class GroupInfoScreen extends ConsumerStatefulWidget {
  final ChatThread thread;
  const GroupInfoScreen({super.key, required this.thread});

  @override
  ConsumerState<GroupInfoScreen> createState() => _GroupInfoScreenState();
}

class _GroupInfoScreenState extends ConsumerState<GroupInfoScreen> {
  Future<void> _pickImage() async {
    String? imagePath;
    if (Platform.isAndroid || Platform.isIOS) {
      final picker = ImagePicker();
      final xfile = await picker.pickImage(source: ImageSource.gallery);
      imagePath = xfile?.path;
    } else {
      final result = await FilePicker.pickFiles(type: FileType.image);
      imagePath = result?.files.single.path;
    }

    if (imagePath != null) {
      ref
          .read(chatThreadsProvider.notifier)
          .updateGroupProfile(widget.thread.id, null, imagePath);
    }
  }

  Future<void> _editGroupProfile(ChatThread liveThread) async {
    final nameController = TextEditingController(text: liveThread.groupName);
    final descController = TextEditingController(text: liveThread.groupDescription);
    final emojiController = TextEditingController(text: liveThread.groupEmoji ?? '🚀');
    int selectedColor = liveThread.groupColor ?? 0xFF6750A4;

    final colors = [0xFF6750A4, 0xFFE91E63, 0xFF9C27B0, 0xFF3F51B5, 0xFF4CAF50, 0xFFFF9800, 0xFF795548, 0xFF607D8B];

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          return AlertDialog(
            title: const Text('Edit Group Profile'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameController,
                    decoration: const InputDecoration(labelText: 'Group Name'),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: descController,
                    decoration: const InputDecoration(labelText: 'Description'),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: emojiController,
                    decoration: const InputDecoration(labelText: 'Group Emoji (e.g. 🚀)'),
                    maxLength: 4,
                  ),
                  const SizedBox(height: 16),
                  const Text('Color', style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: colors.map((c) => InkWell(
                      onTap: () => setState(() => selectedColor = c),
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: Color(c),
                          shape: BoxShape.circle,
                          border: Border.all(color: selectedColor == c ? Colors.white : Colors.transparent, width: 2),
                        ),
                      ),
                    )).toList(),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(context); // Close dialog
                      _pickImage(); // Open image picker directly
                    },
                    icon: const Icon(Icons.image),
                    label: const Text('Upload Group Image'),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, {
                  'name': nameController.text.trim(),
                  'desc': descController.text.trim(),
                  'emoji': emojiController.text.trim().isNotEmpty ? emojiController.text.trim() : '🚀',
                  'color': selectedColor,
                }),
                child: const Text('Save'),
              ),
            ],
          );
        },
      ),
    );

    if (result != null) {
      ref.read(chatThreadsProvider.notifier).updateGroupProfile(
        widget.thread.id,
        result['name'],
        null,
        description: result['desc'],
        emoji: result['emoji'],
        color: result['color'],
      );
    }
  }

  void _showGroupQR(ChatThread liveThread) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => GroupQRScreen(thread: liveThread)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final liveThread =
        ref.watch(singleThreadProvider(widget.thread.id)) ?? widget.thread;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 250,
            pinned: true,
            actions: [
              IconButton(
                icon: const Icon(Icons.qr_code),
                onPressed: () => _showGroupQR(liveThread),
              ),
              IconButton(
                icon: const Icon(Icons.edit),
                onPressed: () => _editGroupProfile(liveThread),
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              title: Text(liveThread.groupName ?? 'Group Info'),
              background: Stack(
                fit: StackFit.expand,
                children: [
                  Container(
                    color: Theme.of(context).colorScheme.primaryContainer,
                    child: liveThread.groupImagePath != null
                        ? Image.file(
                            File(liveThread.groupImagePath!),
                            fit: BoxFit.cover,
                          )
                        : Center(
                          child: liveThread.groupEmoji != null
                              ? Text(liveThread.groupEmoji!, style: const TextStyle(fontSize: 60))
                              : Icon(
                                  Icons.group,
                                  size: 100,
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onPrimaryContainer
                                      .withValues(alpha: 0.5),
                                ),
                          ),
                  ),
                  Positioned(
                    right: 16,
                    bottom: 16,
                    child: FloatingActionButton.small(
                      heroTag: 'group_pic_fab',
                      onPressed: _pickImage,
                      child: const Icon(Icons.camera_alt),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 16),
                if (liveThread.groupDescription != null && liveThread.groupDescription!.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Description',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.grey,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          liveThread.groupDescription!,
                          style: const TextStyle(fontSize: 16),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 32),
                ],
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    '${liveThread.members.length} Participants',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                ListTile(
                  leading: CircleAvatar(
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    child: const Icon(Icons.person_add, color: Colors.white),
                  ),
                  title: const Text('Add Participants'),
                  onTap: () {
                    showDialog(
                      context: context,
                      builder: (context) => Dialog(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Container(
                          constraints: const BoxConstraints(maxWidth: 400),
                          child: _AddParticipantsSheet(thread: liveThread),
                        ),
                      ),
                    );
                  },
                ),
                const Divider(),
                ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: liveThread.members.length,
                  itemBuilder: (context, index) {
                    final member = liveThread.members[index];
                    return ListTile(
                      leading: UserAvatar(user: member, radius: 20),
                      title: Text(member.name),
                      subtitle: Text(member.id),
                    );
                  },
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.exit_to_app, color: Colors.red),
                  title: const Text(
                    'Exit Group',
                    style: TextStyle(color: Colors.red),
                  ),
                  onTap: () {
                    Navigator.pop(context);
                  },
                ),
                const SizedBox(height: 32),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AddParticipantsSheet extends ConsumerStatefulWidget {
  final ChatThread thread;
  const _AddParticipantsSheet({required this.thread});

  @override
  ConsumerState<_AddParticipantsSheet> createState() =>
      _AddParticipantsSheetState();
}

class _AddParticipantsSheetState extends ConsumerState<_AddParticipantsSheet> {
  final List<User> _selected = [];

  @override
  Widget build(BuildContext context) {
    final contacts = ref.watch(contactsProvider).value ?? [];
    final nearbyPeers = ref.watch(nearbyPeersProvider);

    final allAvailable = <String, User>{};
    for (var c in contacts) {
      allAvailable[c.id] = c;
    }
    for (var p in nearbyPeers) {
      allAvailable[p.id] = p;
    }

    final existingIds = widget.thread.members.map((m) => m.id).toSet();
    final usersList = allAvailable.values
        .where((u) => !existingIds.contains(u.id))
        .toList();

    return Container(
      height: MediaQuery.of(context).size.height * 0.7,
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Add Participants',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              TextButton(
                onPressed: _selected.isEmpty
                    ? null
                    : () {
                        final threads = List<ChatThread>.from(
                          ref.read(chatThreadsProvider).value ?? [],
                        );
                        final threadIndex = threads.indexWhere(
                          (t) => t.id == widget.thread.id,
                        );
                        if (threadIndex != -1) {
                          final updatedMembers = List<User>.from(
                            threads[threadIndex].members,
                          )..addAll(_selected);
                          threads[threadIndex] = threads[threadIndex].copyWith(
                            members: updatedMembers,
                          );
                          ref
                              .read(chatThreadsProvider.notifier)
                              .updateGroupMembers(
                                widget.thread.id,
                                updatedMembers,
                              );
                        }
                        Navigator.pop(context);
                      },
                child: const Text('Add'),
              ),
            ],
          ),
          const Divider(),
          Expanded(
            child: usersList.isEmpty
                ? const Center(child: Text('No new contacts found.'))
                : ListView.builder(
                    itemCount: usersList.length,
                    itemBuilder: (context, index) {
                      final user = usersList[index];
                      final isSelected = _selected.any((m) => m.id == user.id);

                      return ListTile(
                        leading: UserAvatar(user: user, radius: 20),
                        title: Text(user.name),
                        subtitle: Text(user.id),
                        trailing: isSelected
                            ? Icon(
                                Icons.check_circle,
                                color: Theme.of(context).colorScheme.primary,
                              )
                            : null,
                        onTap: () {
                          setState(() {
                            if (isSelected) {
                              _selected.removeWhere((m) => m.id == user.id);
                            } else {
                              _selected.add(user);
                            }
                          });
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
