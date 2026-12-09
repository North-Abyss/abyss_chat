import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:abyss_chat/features/contacts/domain/models/user.dart';
import 'package:abyss_chat/features/chat/domain/chat_controller.dart';
import 'package:abyss_chat/features/contacts/domain/contacts_controller.dart';
import 'package:abyss_chat/core/widgets/user_avatar.dart';
import 'package:abyss_chat/network/mdns_service.dart';

class CreateGroupScreen extends ConsumerStatefulWidget {
  const CreateGroupScreen({super.key});

  @override
  ConsumerState<CreateGroupScreen> createState() => _CreateGroupScreenState();
}

class _CreateGroupScreenState extends ConsumerState<CreateGroupScreen> {
  final _nameController = TextEditingController();
  final _descController = TextEditingController();
  final _emojiController = TextEditingController(text: '🚀');
  final List<User> _selectedMembers = [];
  int _selectedColor = 0xFF6750A4;
  String? _imagePath;

  final List<int> _colors = [0xFF6750A4, 0xFFE91E63, 0xFF9C27B0, 0xFF3F51B5, 0xFF4CAF50, 0xFFFF9800, 0xFF795548, 0xFF607D8B];

  Future<void> _pickImage() async {
    if (Platform.isAndroid || Platform.isIOS) {
      final picker = ImagePicker();
      final xfile = await picker.pickImage(source: ImageSource.gallery);
      if (xfile != null) setState(() => _imagePath = xfile.path);
    } else {
      final result = await FilePicker.pickFiles(type: FileType.image);
      if (result != null) setState(() => _imagePath = result.files.single.path);
    }
  }

  void _createGroup() {
    final groupName = _nameController.text.trim();
    final groupDesc = _descController.text.trim();
    final groupEmoji = _emojiController.text.trim().isNotEmpty ? _emojiController.text.trim() : '🚀';
    
    if (groupName.isEmpty) return;

    // Add myself to the group members
    final myId = ref.read(peerServiceProvider).myId ?? 'me';
    final myProfile = ref.read(myProfileProvider).value;

    final allMembers = List<User>.from(_selectedMembers);
    if (myProfile != null) {
      allMembers.add(myProfile);
    } else {
      allMembers.add(
        User(
          id: myId,
          name: 'You',
          avatarIcon: 0xe491,
          avatarColor: 0xFF6750A4,
        ),
      );
    }

    ref.read(chatThreadsProvider.notifier).createGroup(
      groupName,
      allMembers,
      description: groupDesc.isEmpty ? null : groupDesc,
      emoji: groupEmoji,
      color: _selectedColor,
      imagePath: _imagePath,
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final contacts = ref.watch(contactsProvider).value ?? [];
    final nearbyPeers = ref.watch(nearbyPeersProvider);

    // Combine contacts and nearby peers, removing duplicates by ID
    final allAvailable = <String, User>{};
    for (var c in contacts) {
      allAvailable[c.id] = c;
    }
    for (var p in nearbyPeers) {
      allAvailable[p.id] = p;
    }
    final usersList = allAvailable.values.toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('New Group'),
        actions: [
          TextButton(
            onPressed: _nameController.text.trim().isEmpty
                ? null
                : _createGroup,
            child: const Text(
              'Create',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                GestureDetector(
                  onTap: _pickImage,
                  child: CircleAvatar(
                    radius: 28,
                    backgroundColor: Color(_selectedColor),
                    backgroundImage: _imagePath != null ? FileImage(File(_imagePath!)) : null,
                    child: _imagePath == null 
                        ? Text(_emojiController.text.isNotEmpty ? _emojiController.text[0] : '', style: const TextStyle(fontSize: 28)) 
                        : null,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    children: [
                      TextField(
                        controller: _nameController,
                        decoration: const InputDecoration(
                          hintText: 'Group Subject',
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                      TextField(
                        controller: _descController,
                        decoration: const InputDecoration(
                          hintText: 'Group Description (Optional)',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                const Text('Group Emoji: ', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _emojiController,
                    decoration: const InputDecoration(
                      hintText: 'Enter an emoji (e.g. 🚀)',
                      counterText: '',
                    ),
                    maxLength: 4,
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 40,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: _colors.length,
              itemBuilder: (context, index) {
                final color = _colors[index];
                return InkWell(
                  onTap: () => setState(() => _selectedColor = color),
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 8),
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: Color(color),
                      shape: BoxShape.circle,
                      border: Border.all(color: _selectedColor == color ? Colors.white : Colors.transparent, width: 2),
                    ),
                  ),
                );
              },
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            width: double.infinity,
            child: Text(
              'Add Participants: ${_selectedMembers.length} selected',
            ),
          ),
          Expanded(
            child: usersList.isEmpty
                ? const Center(child: Text('No contacts found to add.'))
                : ListView.builder(
                    itemCount: usersList.length,
                    itemBuilder: (context, index) {
                      final user = usersList[index];
                      final isSelected = _selectedMembers.any(
                        (m) => m.id == user.id,
                      );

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
                              _selectedMembers.removeWhere(
                                (m) => m.id == user.id,
                              );
                            } else {
                              _selectedMembers.add(user);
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
