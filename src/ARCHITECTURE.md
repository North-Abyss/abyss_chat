# Abyss Chat — Flutter Architecture & PT Governance

> **Stack:** Flutter 3.x / Dart 3.x / Riverpod 3.x / WebRTC (`flutter_webrtc` + `peerdart`) / LAN TCP + mDNS  
> **PT Profile:** `flutter` (`.pt-profile`)  
> **Deep-Dive Docs:** [docs/architecture/EXPLANATION.md](../docs/architecture/EXPLANATION.md) · [data_storage.md](../docs/architecture/data_storage.md) · [local_signaling_architecture.md](../docs/architecture/local_signaling_architecture.md) · [webrtc_stun_turn.md](../docs/architecture/webrtc_stun_turn.md)

---

## 1. Repository Tree

```text
abyss_chat/                           ← Pure PT Root
├── AGENTS.md (CLAUDE.md, GEMINI.md)  ← Universal AI & developer operating rules
├── agent-memory.md                    ← Persistent architectural context
├── log.md                             ← Rolling engineering session log (≤5 active; archive via ./run.sh --archive-logs)
├── run.sh                             ← Universal runner (--dev, --test, --build, --aab, --audit, --archive-logs)
├── git-sync.sh                        ← PT v0.6.0 Git sync & Cloud CI/CD tag trigger
├── update-template.sh                 ← Upstream PT template sync
│
├── src/                               ← Complete Flutter Application Root
│   ├── ARCHITECTURE.md                ← This architecture guide
│   ├── pubspec.yaml / pubspec.lock    ← Flutter dependencies & version
│   ├── analysis_options.yaml          ← Dart lints
│   ├── lib/                           ← Canonical Dart source
│   │   ├── main.dart                  ← Application entrypoint (Zone error guard + ProviderScope)
│   │   ├── app/                       ← Responsive shell (`responsive_layout.dart`) & global providers
│   │   ├── core/                      ← Shared constants, Material 3 themes, utils, & widgets
│   │   │   ├── constants/
│   │   │   ├── theme/                 ← `theme_provider.dart` (Dynamic Color + curated palettes)
│   │   │   ├── utils/                 ← Conditional platform helpers (e.g. `web_paste_helper*.dart`)
│   │   │   └── widgets/               ← Reusable UI (`floating_dock.dart`, `user_avatar.dart`, `abyss_snackbar.dart`)
│   │   ├── features/                  ← Feature-first modules (`data/` → `domain/` → `presentation/`)
│   │   │   ├── activity/              ← Activity feed
│   │   │   ├── auth/                  ← Profile setup & login (`login_screen.dart`)
│   │   │   ├── calling/               ← WebRTC audio/video mesh & call history
│   │   │   ├── chat/                  ← Threads, outbox queue, media viewer, contextual search
│   │   │   ├── contacts/              ← Mutual contacts enforcement, blocking, search
│   │   │   ├── games/                 ← In-chat mini-games & history
│   │   │   ├── groups/                ← Group chats & QR invites
│   │   │   ├── qr/                    ← QR code generation & scanning
│   │   │   └── settings/              ← Preferences, storage manager, privacy policy
│   │   └── network/                   ← Stateless I/O & transport layer
│   │       ├── peerdart_service.dart  ← Internet WebRTC signaling (PeerJS + STUN/TURN)
│   │       ├── lan_messenger*.dart    ← Offline LAN TCP sockets (IO / Web stub)
│   │       ├── mdns_service.dart      ← Local mDNS peer discovery
│   │       ├── crypto_service.dart    ← AES-GCM payload encryption
│   │       ├── storage_service.dart   ← Encrypted local persistence
│   │       └── web_storage*.dart      ← IndexedDB media caching on Web (`idb_shim`)
│   ├── test/                          ← Unit & widget tests (`widget_test.dart`)
│   ├── assets/                        ← Images, audio, icons
│   └── android/, ios/, web/, linux/, macos/, windows/  ← Platform build targets
│
├── config/environments/.env.example   ← Environment parity template
├── docs/                              ← Architecture deep dives, guides/, logs/, meta/
├── releases/                          ← Release artifacts (Android `.aab`)
├── scripts/
│   ├── dev/                           ← PT auditors (`verify_template.py`, `verify_code_rules.py`, `verify_env.py`), `archive_logs.sh`
│   └── release/                       ← `build_aab.sh`, `git-release.sh`
├── .github/workflows/                 ← CI/CD pipelines (`working-directory: src`)
├── .agents/                           ← Safety hooks (`hooks.json`) & on-demand skills
└── workspace/                         ← Git-ignored scratchpad (`archive/`, `audit/`, `tmp/`)
```

---

## 2. Feature-First & Riverpod Data Flow

```mermaid
flowchart LR
    UI["presentation/\n(Screens & Widgets)"] -->|"ref.watch / ref.read"| Domain["domain/\n(Riverpod Notifiers & Models)"]
    Domain --> Data["data/\n(Repositories)"]
    Data --> Net["network/\n(WebRTC, LAN TCP, mDNS, Crypto, Storage)"]
    UI --> Core["core/ & app/\n(Theme Tokens, Responsive Shell, Shared Widgets)"]
```

1. **Strict Layer Boundaries (`src/lib/features/<name>/`):**
   - `presentation/` renders UI and dispatches user intents to `domain/` Notifiers—zero direct `network/` or storage calls.
   - `domain/` holds pure Dart immutable models and `flutter_riverpod` Notifiers managing feature state.
   - `data/` adapts `network/` services into domain-friendly repositories.
2. **Cross-Feature Isolation:**
   - Features should minimize cross-feature imports; shared UI components, theme tokens, and helpers live in `src/lib/core/` or `src/lib/app/`.
3. **Design Tokens (Zero Magic Hex):**
   - Always derive colors from `Theme.of(context).colorScheme` (`theme_provider.dart`), never inline raw hex values in feature widgets.

---

## 3. Cross-Platform & Network Rules

1. **Conditional Platform Exports:**
   - Never import `dart:io` or `package:web` unconditionally in shared UI/domain code. Use conditional exports:
     ```dart
     export 'web_paste_helper_stub.dart'
         if (dart.library.js_interop) 'web_paste_helper_web.dart';
     ```
   - Existing conditional modules: `file_reader.dart`, `lan_messenger.dart`, `web_notification.dart`, `web_storage.dart`, `web_paste_helper.dart`.
2. **Dual-Transport P2P:**
   - **Internet:** WebRTC via `peerdart_service.dart` (STUN-first, gated TURN for heavy media/video).
   - **Offline LAN:** mDNS discovery (`mdns_service.dart`) + TCP sockets (`lan_messenger_io.dart`), with Web stubs (`lan_messenger_stub.dart`).

---

## 4. Build, Android 16 KB & PT Standards

1. **What & Why Docblocks:**
   - Every new exported class, function, and provider must include `///` docblocks with `[WHAT]` and `[WHY]` sections (`./run.sh --audit`).
2. **System Headroom Before Builds:**
   - Always check RAM/CPU headroom (`free -h && nproc`) before heavy Gradle/Flutter builds (`./run.sh --aab` runs this automatically; `src/android/gradle.properties` is tuned to `-Xmx3G`, `org.gradle.workers.max=2`).
3. **Android 16 KB Memory Page Size & Release Hardening:**
   - `src/android/app/build.gradle.kts` pins `ndkVersion = "28.2.13676358"`, `packaging { jniLibs { useLegacyPackaging = false } }`, R8 minification (`isMinifyEnabled = true`, `isShrinkResources = true`), and `proguard-rules.pro`.
   - Avoid native plugins with prebuilt 4 KB-aligned `.so` binaries (e.g. `super_clipboard` was replaced with `package:web` for Web paste).
4. **Standard Commands (from repo root):**
   - `./run.sh --audit` — PT `flutter` profile governance, env parity, and code-rule audit.
   - `./run.sh --test` — Run Flutter test suite in `src/`.
   - `./run.sh --aab` — Check headroom and build obfuscated release `.aab` into `releases/`.
   - `./run.sh --archive-logs` — Rotate `log.md` entries to `docs/logs/YYYY-MM.md` and clean caches.
   - `./git-sync.sh --sync -m "<type>: <description>"` — Stage, commit, pull, and push.
