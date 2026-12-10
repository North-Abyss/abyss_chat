# Abyss Chat — TODO & Future Plans

> **Status:** Active Roadmap (`v1.1.6+` → `v1.2.0`)  
> **Related:** [NextPlan.md](meta/NextPlan.md) · [ISSUES.md](ISSUES.md) · [src/ARCHITECTURE.md](../src/ARCHITECTURE.md)

---

## 🚀 Immediate / High Priority

- [ ] **Submit Play Store Update (`1.1.6+2026121001`):** Upload `releases/Abyss-Chat-v1.1.6-2026121001.aab` (16 KB ELF aligned + R8 obfuscation + Edge-to-Edge) to Google Play Console.
- [ ] **Play Console Track & Store Cleanup (Manual):**
  - Pause the outdated **Closed testing - Alpha** track (superseded >90 days ago).
  - Review **Third-party app stores** distribution preferences in Play Console.
- [ ] **Picture-in-Picture (PiP) for Video Calls & Media:** Implement Android PiP (`supportsPictureInPicture`, `onUserLeaveHint`, compact call/video layout) to improve engagement during active video calls.
- [ ] **Expand Unit & Widget Test Coverage (`src/test/`):**
  - Add unit tests for `OutboxQueue`, `CryptoService` (AES-GCM round-trip), `CallController` glare collision, and `WebPasteHelper` conditional routing.
- [ ] **Desktop Rich Clipboard Paste (Optional):**
  - Currently Web paste uses `package:web` ([web_paste_helper_web.dart](../src/lib/core/utils/web_paste_helper_web.dart)). If rich image/file paste (`Ctrl+V`) is desired on Linux/Windows/macOS without re-introducing 4 KB `irondash_engine_context`, add a lightweight desktop-only clipboard plugin (e.g. `pasteboard`) or compile `irondash` from Rust source with `-Wl,-z,max-page-size=16384`.

---

## 🌐 Connectivity & P2P Stability

- [ ] **Background WebRTC Persistence:** Keep WebRTC connections alive when backgrounded on Android/iOS via foreground service / background execution hooks.
- [ ] **Seamless LAN ↔ WAN Handoff:** Migrate active TCP socket sessions to WebRTC when peers leave the same Wi-Fi network without dropping calls or messages.
- [ ] **Expanded TURN Relays:** Add configurable custom TURN server credentials in Advanced Settings for symmetric/corporate NATs.

---

## ⚡ Performance & UX

- [ ] **Chat History Pagination:** Lazy-load large threads with `ListView.builder` / paginated local queries.
- [ ] **Client-Side Image Compression & Isolate JSON:** Compress large images before DataChannel transfer and offload heavy JSON serialization to `Isolate.run`.
- [ ] **E2EE Portable Backups (`.abysschat`):** Export/import encrypted text chat history & contacts with PBKDF2/AES, plus `.bak` recovery on decryption errors.
- [ ] **Wasm Web Build Testing:** Test `flutter build web --release --wasm` in CI and local Playwright verification (Wasm dry run already succeeded).

---

## 🛠️ Tooling, CI & Governance

- [ ] **Migrate Plugins Off Legacy KGP:** Upgrade or track Flutter plugins (`desktop_drop`, `dynamic_color`, `emoji_picker_flutter`, `file_picker`, `flutter_webrtc`, `mobile_scanner`, `nsd_android`, `package_info_plus`, `share_plus`) for Flutter's Built-in Kotlin migration.
- [ ] **Gradual `[WHY]` Docblock Adoption:** Add `///` `[WHAT]`/`[WHY]` docblocks to existing public APIs flagged by `./run.sh --audit` (`169` soft notices).
- [ ] **Verify Windows/Linux CI on `src/`:** Tag a test release or trigger `workflow_dispatch` on [web-deploy.yml](../.github/workflows/web-deploy.yml) to verify the updated `working-directory: src` CI pipelines.
