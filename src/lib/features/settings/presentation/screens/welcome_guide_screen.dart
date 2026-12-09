import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class WelcomeGuideScreen extends StatelessWidget {
  const WelcomeGuideScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Welcome to Abyss Chat'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Icon(
                Icons.cyclone,
                size: 80,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'How Abyss Chat Works',
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Abyss Chat is a completely free, open-source, decentralized chat application. '
              'Instead of storing your messages and files on a central corporate server, '
              'Abyss Chat uses WebRTC and STUN technology to punch a hole through your router and '
              'transfer data directly from your device to your friend\'s device (Peer-to-Peer).',
              style: TextStyle(fontSize: 16, height: 1.5),
            ),
            const SizedBox(height: 24),
            Text(
              'The Dock',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 16),
            _buildDockCard(
              context,
              Icons.chat_bubble,
              'Chats',
              'Your decentralized conversations. No central server stores your messages.',
              Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 12),
            _buildDockCard(
              context,
              Icons.local_activity,
              'Activity',
              'Play games, manage your personal scratchpad, and see status updates.',
              Theme.of(context).colorScheme.secondary,
            ),
            const SizedBox(height: 12),
            _buildDockCard(
              context,
              Icons.settings,
              'Settings',
              'Customize your theme, edit your profile, and manage connections.',
              Theme.of(context).colorScheme.tertiary,
            ),
            const SizedBox(height: 24),
            Text(
              'UI Icons Explained',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 16),
            _buildIconRow(
              context,
              Icons.refresh,
              'Refresh Connection',
              'If your connection drops, tap this to instantly reconnect to the signaling server.',
            ),
            _buildIconRow(
              context,
              Icons.qr_code_scanner,
              'QR Scanner',
              'Scan a friend\'s QR code or a Group QR code to quickly add them or join their group.',
            ),
            _buildIconRow(
              context,
              Icons.cyclone,
              'Activity Launcher',
              'The floating vortex button at the bottom of the chat lets you send files, start video calls, or play games.',
            ),
            _buildIconRow(
              context,
              Icons.text_format,
              'Markdown Support',
              'Chat messages and the Notes scratchpad support Markdown formatting. '
              'Use **bold**, *italic*, `code`, and more to style your text.',
            ),
            const SizedBox(height: 24),
            Text(
              'What is Markdown?',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Markdown is a lightweight way to format text. Instead of using complex '
              'menus to make text bold or italic, you simply type symbols around your text. '
              'Abyss Chat automatically converts these symbols into beautifully formatted text '
              'in both your Chats and your Activity Scratchpad.',
              style: TextStyle(fontSize: 16, height: 1.5),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('**Bold**: `**text**`', style: TextStyle(fontSize: 15)),
                  SizedBox(height: 8),
                  Text('*Italic*: `*text*`', style: TextStyle(fontSize: 15)),
                  SizedBox(height: 8),
                  Text('~Strikethrough~: `~text~`', style: TextStyle(fontSize: 15)),
                  SizedBox(height: 8),
                  Text('Code: `` `code` ``', style: TextStyle(fontSize: 15)),
                  SizedBox(height: 8),
                  Text('Blockquote: `> text`', style: TextStyle(fontSize: 15)),
                  SizedBox(height: 8),
                  Text('Headings: `# H1`, `## H2`, `### H3`', style: TextStyle(fontSize: 15)),
                  SizedBox(height: 8),
                  Text('Bullet Lists: `- item` or `* item`', style: TextStyle(fontSize: 15)),
                  SizedBox(height: 8),
                  Text('Number Lists: `1. item`', style: TextStyle(fontSize: 15)),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: OutlinedButton.icon(
                icon: const Icon(Icons.copy),
                label: const Text('Copy Markdown Template'),
                onPressed: () {
                  Clipboard.setData(const ClipboardData(text: '''# Markdown Template
This is a template to help you test markdown formatting!

**Bold Text**, *Italic Text*, and ~Strikethrough~

> A beautiful blockquote to emphasize something important.

- Bullet 1
- Bullet 2

`Inline Code`

```
// Code Block
print('Hello World');
```
'''));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Markdown Template copied to clipboard!')),
                  );
                },
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'Relay Limits & Networking',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Abyss Chat uses STUN technology for fast, direct peer-to-peer connections. '
              'Text messaging, typing indicators, and voice messages work instantly through STUN '
              'with no limits.\n\n'
              'Video Calling and Large File Transfer are advanced features that can be enabled in '
              'Settings > Advanced Features. These features may use a shared TURN relay server '
              'with a limited free quota (minimum lowest tier). For unlimited relay access, you can '
              'configure your own private TURN server!',
              style: TextStyle(fontSize: 16, height: 1.5),
            ),
            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: FilledButton(
                onPressed: () {
                  Navigator.of(context).pop();
                },
                child: const Text('Get Started', style: TextStyle(fontSize: 18)),
              ),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Widget _buildIconRow(
      BuildContext context, IconData icon, String title, String description) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: Theme.of(context).colorScheme.primary),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDockCard(BuildContext context, IconData icon, String title, String description, Color color) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.3), width: 1.5),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 28),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: cs.onSurface,
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: cs.onSurfaceVariant,
                        height: 1.4,
                      ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
