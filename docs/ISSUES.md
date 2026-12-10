# Abyss Chat — Known Issues & Resolved Incidents

> **Related:** [TODO.md](TODO.md) · [log.md](../log.md)

---

## 🔴 Active / Open Issues

### 1. Flutter Built-in Kotlin Plugin Warnings (AGP 9)
- **Area:** `src/android/`
- **Details:** `bundleRelease` warns that 9 plugins (`desktop_drop`, `dynamic_color`, `emoji_picker_flutter`, `file_picker`, `flutter_webrtc`, `mobile_scanner`, `nsd_android`, `package_info_plus`, `share_plus`) still apply the legacy Kotlin Gradle Plugin (`KGP`).
- **Current Mitigation:** `android.builtInKotlin=false` in `src/android/gradle.properties` + reflection patching in `src/android/app/build.gradle.kts` for `FilePickerPlugin` and `DesktopDropPlugin`.
- **Action:** Monitor upstream plugin releases and upgrade when they support Built-in Kotlin.

### 2. Corrupted Local Pub Cache Entry (`dynamic_color-1.9.0`)
- **Area:** Local developer environment (`~/.pub-cache/hosted/pub.dev/dynamic_color-1.9.0/pubspec.yaml`)
- **Details:** `flutter pub outdated` fails locally with `Missing the required "name" field` in `dynamic_color-1.9.0/pubspec.yaml` (the active locked version `1.8.1` is unaffected).
- **Workaround / Fix:** Run `flutter pub cache repair` if `flutter pub outdated` is needed.

### 3. Desktop Rich Image Paste (`Ctrl+V`)
- **Area:** `src/lib/core/utils/web_paste_helper*.dart`
- **Details:** Replacing `super_clipboard` with `package:web` keeps Web image/file paste working, while non-Web platforms use a no-op stub (plain text paste still works via Flutter's native `TextField`).
- **Action:** Tracked in [TODO.md](TODO.md) if desktop image paste is needed later.

### 4. Soft PT Docblock Notices (`169` notices)
- **Area:** `src/lib/` (`./run.sh --audit`)
- **Details:** Pre-existing Dart public functions lack `///` `[WHY]` docblocks. Non-blocking (soft warning).

---

## ✅ Recently Resolved

| Date | Issue | Resolution |
| :--- | :--- | :--- |
| `2026-12-10` | **Play Console: Edge-to-Edge & DEX Obfuscation (1%)** | Added `WindowCompat.setDecorFitsSystemWindows(window, false)` in `MainActivity.kt` (verified zero deprecated `statusBarColor`/`navigationBarColor` calls in `src/lib/`); enabled R8 (`isMinifyEnabled = true`, `isShrinkResources = true`) + cleaned `proguard-rules.pro`. |
| `2026-12-09` | **Play Store 16 KB Memory Page Size Violation** (`libirondash_engine_context_native.so` had `align=4096`) | Replaced `super_clipboard` with `package:web` (`web_paste_helper*.dart`), pinned `ndkVersion = "28.2.13676358"` & `useLegacyPackaging = false`. Verified `16/16` 64-bit `.so` files `>= 16384`. |
| `2026-12-09` | **`DesktopDropPlugin` JavaCompile Failure on AGP 9** | Added `DesktopDropPlugin` reflection patch in `src/android/app/build.gradle.kts`. |
| `2026-12-09` | **Login Footer `RenderFlex` 65 px Overflow** | Replaced `Row` with `Wrap` in `src/lib/features/auth/presentation/login_screen.dart`. |
| `2026-12-09` | **Gradle Swap Thrashing & Java 8 `-Xlint` Warnings** | Added `systemd-run` 80% CPU/RAM cap (`CPUQuota=640%`) in `run.sh --aab`, tuned `-Xmx2560m`, and added `-Xlint:-options` in `src/android/build.gradle.kts`. |
