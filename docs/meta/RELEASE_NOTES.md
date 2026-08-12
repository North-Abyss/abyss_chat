# Abyss Chat v1.1.6 Release Notes

We are thrilled to announce the release of **Abyss Chat v1.1.6**, bringing a massive overhaul to user profiles, group management, markdown support, and network routing!

## 🌟 What's New & Improved

### UI & UX Polish
- **Profile Bios:** You can now set a personal "About" description in your profile settings and view the descriptions of your contacts.
- **Group Metadata:** Create and edit groups with custom descriptions, Emoji avatars, and beautiful background colors!
- **Markdown Support:** Chat messages and Activity Notes now support full Markdown formatting (bold, italics, code blocks, lists). We've also added template insertion for quick notes.
- **Welcome Guide:** A beautiful new "How it Works" screen for onboarding users to the decentralized P2P experience.

### Network Routing & Privacy
- **STUN-First Architecture:** Network routing strictly defaults to STUN-only P2P connectivity, removing the automatic third-party TURN fallback.
- **Opt-In Advanced Features:** Video Calling and Large File Transfers (>4MB) require shared TURN servers and are now opt-in via Settings.
- **Persistent Outbox:** Messages sent while offline are securely buffered and instantly re-dispatched when peers reconnect!

### Logic & Bug Fixes
- **Accurate Guessing Game:** The Guessing Game now normalizes spaces and case-insensitivity seamlessly!
- **Smooth Navigation:** Replaced disruptive OS notifications for home screen refresh with a clean in-app `AbyssSnackBar`.
- **Media Fallbacks:** Robust error handling for unsupported video/audio codecs to prevent infinite loading spinners on unsupported platforms.
- **Smart Paste Integrity:** Fixed a critical bug where pasting plain text was swallowed by the media interceptor. You can now seamlessly paste both raw markdown/text and image files into the chat!
- **Stability & Clean Logs:** Fixed unexpected null crashes during network drops and completely silenced annoying debug spam from the developer console.
- **CI & Dependencies:** Cleaned up internal packages (swapped discontinued `flutter_markdown`), updated core dependencies, and resolved Node.js deprecation warnings in the cloud build pipelines.

---
**Thank you for using Abyss Chat!** As always, your conversations remain completely decentralized, encrypted, and serverless.
