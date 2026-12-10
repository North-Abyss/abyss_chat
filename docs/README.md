# Abyss Chat Documentation

Welcome to the documentation for Abyss Chat! To make finding what you need easier, the documentation is divided into the following categories:

## 🏛️ [Architecture](docs/architecture/)
Contains technical explanations of how the app works under the hood. Perfect for developers, contributors, and curious users.

- [src/ARCHITECTURE.md](../src/ARCHITECTURE.md): Flutter Feature-First architecture, repository tree, and PT governance rules.
- [EXPLANATION.md](docs/architecture/EXPLANATION.md): The core Q&A Interview Guide & Architecture Diagram.
- [Data Storage](docs/architecture/data_storage.md): Explanation of local SQLite storage and AES encryption.
- [Local Signaling](docs/architecture/local_signaling_architecture.md): How mDNS and TCP Socket logic work for offline LAN messaging.
- [WebRTC & TURN](docs/architecture/webrtc_stun_turn.md): How the internet P2P logic and STUN/TURN fallbacks work.

## 📖 [Guides](docs/guides/)
Contains user-facing guides and tutorials.

- [How it Works](docs/guides/how_it_works.md): An explanation of the Dock, main pages, and network limits for end-users.

## 📋 [Meta](docs/meta/)
Contains project planning, versions, and legal documentation.

- [Changelog](docs/meta/CHANGELOG.md): History of notable changes.
- [Release Notes](docs/meta/RELEASE_NOTES.md): Notes for each major release.
- [TODO & Roadmap](TODO.md): Active tasks, future plans, and feature roadmap.
- [Known Issues](ISSUES.md): Open issues, mitigations, and resolved incidents.
- [Next Plan](docs/meta/NextPlan.md): Original architecture/feature roadmap.
- [Dependencies](docs/meta/dependencies.md): Core third-party packages used in the project.
- [Privacy Policy (Legacy)](docs/meta/PRIVACY.md): The original extended privacy and terms of use document.

## ⚡ One-Line Install & Release Download

- **APT Install / Update (Debian/Ubuntu):**
  `curl -fsSL https://raw.githubusercontent.com/North-Abyss/abyss_chat/main/scripts/dev/install.sh | bash`
- **Download Latest Release (`android`, `linux`, `windows`, `deb`, `rpm`):**
  `curl -fsSL https://raw.githubusercontent.com/North-Abyss/abyss_chat/main/scripts/dev/install.sh | bash -s -- --download android`
