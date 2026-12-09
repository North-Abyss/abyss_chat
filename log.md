# Engineering Log — Abyss Chat

> **Protocol:** Append concise entries below (keep ~5 recent sessions active & entries <10 lines). Archive older entries to `docs/logs/YYYY-MM.md` via `./run.sh --archive-logs`.
> **Entry format:** `## [YYYY-MM-DD HH:MM] Title` → `Goal`, `Changes`, `Why`, `Verified`.

---

## Recent Sessions

## [2026-12-09 20:59] PT v1.6.0 Integration & 16 KB Memory Page Size Compliance

- **Goal:** Integrate lean PT v1.6.0 governance tailored to Flutter and fix the Google Play 16 KB memory page size policy violation.
- **Changes:** Integrated `AGENTS.md`, `CLAUDE.md`/`GEMINI.md` symlinks, `log.md`, `VERSION`, `.pt-profile` (`app`), `run.sh`, `update-template.sh`, `.agents/`, `scripts/dev/` (adapted `verify_template.py` for Flutter `lib/`/`test/`/`android/`), `config/environments/.env.example`, and `workspace/`; replaced `super_clipboard` Web paste with `package:web` (`lib/core/utils/web_paste_helper*.dart`) to drop 4 KB-aligned `libirondash_engine_context_native.so`; pinned `ndkVersion = "28.2.13676358"`, set `useLegacyPackaging = false`, patched `DesktopDropPlugin` reflection in `android/app/build.gradle.kts`, tuned `android/gradle.properties` (`-Xmx3G`, `workers.max=2`), added `set -e` to `build_aab.sh`, and bumped `pubspec.yaml` to `1.1.6+2026120901`.
- **Why:** Eliminates the only 4 KB-aligned `.so` in the AAB without requiring Rust cross-compilation, keeps PT lightweight for Flutter, and prevents swap thrashing during Gradle builds.
- **Verified:** `./run.sh --audit` passed, `flutter analyze` passed (0 issues on modified Dart files), `./build_aab.sh` built `releases/Abyss-Chat-v1.1.6-2026120901.aab` (95.0 MB), and 16/16 64-bit `.so` files in `arm64-v8a` and `x86_64` verified `>= 16384` ELF alignment (0 failures).

## [2026-12-09 21:14] `src/` Reorganization, Root Cleanup & `flutter` PT Profile

- **Goal:** Organize all Flutter Dart source under `src/`, clean up root clutter, and define a dedicated `flutter` PT profile + project architecture doc.
- **Changes:** Moved `lib/*` → `src/` with `lib -> src` symlink; created [src/ARCHITECTURE.md](src/ARCHITECTURE.md) with the Abyss Chat directory tree and layer rules; added `flutter` profile to `.pt-profile` and `scripts/dev/verify_template.py`; moved `build_aab.sh`, `git-release.sh` → `scripts/release/` and `install-apt.sh` → `scripts/dev/`; wired `--aab` (with `free -h && nproc` headroom check) into `run.sh`; archived `deps.txt`, `tmp/`, and older `.aab` files into `workspace/`.
- **Why:** Aligns Flutter source layout with PT's `src/` convention while preserving `package:abyss_chat/...` and Flutter CLI compatibility, and keeps the root directory minimal.
- **Verified:** `./run.sh --audit` passed (`9/9` dirs, `12/12` files, `7/7` skills, env parity OK); `flutter analyze` passed (`No issues found!`).

## [2026-12-09 21:45] Complete Flutter Project Migration into `src/` & Smoke Test Fix

- **Goal:** Move the entire Flutter project (all Dart code, tests, assets, pubspec, and Android/iOS/Web/Desktop targets) into `src/` for a pure PT root with zero symlinks.
- **Changes:** Removed `lib -> src` symlink; moved `src/*` into `src/lib/` and relocated `android/`, `ios/`, `web/`, `linux/`, `macos/`, `windows/`, `assets/`, `test/`, `pubspec.*`, `analysis_options.yaml`, `devtools_options.yaml`, `distribute_options.yaml`, `abyss_chat.iml` into `src/`; updated `run.sh`, `scripts/release/build_aab.sh`, `scripts/release/git-release.sh`, `.gitignore`, `.idea/modules.xml`, `.github/workflows/release.yml`, `.github/workflows/web-deploy.yml`, `scripts/dev/verify_template.py`, `scripts/dev/verify_code_rules.py`, `src/ARCHITECTURE.md`, and `agent-memory.md`; replaced stale counter test in `src/test/widget_test.dart` with an `AbyssApp` smoke test and fixed a `Row` overflow in `src/lib/features/auth/presentation/login_screen.dart` using `Wrap`.
- **Why:** Eliminates cross-platform symlink issues (e.g., Windows CI) while keeping the repository root strictly PT-governed and clean.
- **Verified:** `./run.sh --audit` passed (`10/10` dirs, `12/12` files, `7/7` skills), `flutter analyze` passed (`No issues found!`), `./run.sh --test` passed (`1/1`), `./run.sh --aab` built `releases/Abyss-Chat-v1.1.6-2026120901.aab` (95.0 MB), and 16/16 64-bit `.so` files passed 16 KB alignment.

## [2026-12-09 21:56] PT `git-sync.sh` v0.6.0 Upgrade, Flutter `ARCHITECTURE.md` & Repo Sync

- **Goal:** Upgrade `git-sync.sh` to PT v0.6.0, finalize Flutter + Abyss Chat `src/ARCHITECTURE.md`, verify rolling logs/MCP hooks, and sync changes to remote.
- **Changes:** Synced `git-sync.sh` (`v0.6.0` supporting `--sync`, `-m`, `-t`, `--deploy-web`, `--skip-ci`, `--watch`) from `../../../PT`; expanded [src/ARCHITECTURE.md](src/ARCHITECTURE.md) with Mermaid data flow, Riverpod layer rules, dual-transport P2P/LAN, conditional exports, and 16 KB NDK standards; linked it from [docs/README.md](docs/README.md).
- **Why:** Ensures `AGENTS.md` `--sync` commands and rolling log archiving work identically to upstream PT.
- **Verified:** `./run.sh --archive-logs`, `./run.sh --audit`, `./run.sh --test`, and `./git-sync.sh --sync` passed cleanly.

## [2026-12-09 22:02] Unified `run.sh` Release/Serve, One-Line `curl` Installer & Playwright Web Check

- **Goal:** Combine `scripts/release/` into `run.sh`, add a one-line `curl` installer/updater for downloadable releases, and verify low-overhead Web serving via Playwright MCP.
- **Changes:** Merged `--aab`, `--release`, and low-overhead `--serve` (`python3 -m http.server`) into [run.sh](run.sh); replaced `install-apt.sh` with universal [scripts/dev/install.sh](scripts/dev/install.sh) (`--apt`, `--download <android|linux|windows|deb|rpm>`); archived `scripts/release/` into `workspace/archive/`; updated [scripts/dev/verify_template.py](scripts/dev/verify_template.py).
- **Why:** Eliminates extra release wrapper scripts and enables single-command `curl` installs/updates and low-overhead local Web previews.
- **Verified:** `flutter build web --release` succeeded; `./run.sh --serve --port 8098` served with `22.8 MB` RSS (`0.3%` CPU, `5.7 GiB` system RAM available); Playwright MCP loaded `http://127.0.0.1:8098/` (`Abyss Chat`, `0` console errors); `./run.sh --audit` passed.
