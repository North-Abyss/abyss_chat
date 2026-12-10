# Engineering Log — Abyss Chat

> **Protocol:** Append concise entries below (keep ~5 recent sessions active & entries <10 lines). Archive older entries to `docs/logs/YYYY-MM.md` via `./run.sh --archive-logs`.
> **Entry format:** `## [YYYY-MM-DD HH:MM] Title` → `Goal`, `Changes`, `Why`, `Verified`.

---

## Recent Sessions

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

## [2026-12-09 22:13] 80% CPU/RAM Build Cap, Gradle Warning Fix & README `curl` Docs

- **Goal:** Cap `./run.sh --aab` at 80% CPU/RAM, eliminate Java 8 `-Xlint` build warnings, and document one-line `curl` install/download commands in `README.md` and `docs/README.md`.
- **Changes:** Wrapped `run.sh --aab` in `systemd-run --user --scope` (`CPUQuota=$((nproc * 80))%`, `MemoryHigh=70%`, `MemoryMax=80%`, `nice -n 10`, `ionice -c 2 -n 7`); tuned `src/android/gradle.properties` (`-Xmx2560m`); added `-Xlint:-options` in `src/android/build.gradle.kts`; updated `README.md` and `docs/README.md` with `scripts/dev/install.sh` `curl` commands and `./run.sh` workflow.
- **Why:** Prevents 100% CPU/RAM saturation and swap thrashing during `bundleRelease` (cutting build time from `568s` to `267s`) while keeping install/update docs in sync.
- **Verified:** `./run.sh --aab` completed in `267.0s` (`CPUQuota=640%`, `MemoryMax=12153M`) with zero Java `-Xlint` warnings; `./run.sh --audit` and `./git-sync.sh --sync` passed.

## [2026-12-10 11:12] Add `docs/TODO.md`, `docs/ISSUES.md` & Dependency Doc Sync

- **Goal:** Document active roadmap/future plans, open/resolved issues, and update dependency docs after replacing `super_clipboard`.
- **Changes:** Created [docs/TODO.md](docs/TODO.md) and [docs/ISSUES.md](docs/ISSUES.md); linked both in [docs/README.md](docs/README.md); updated `super_clipboard` reference in [docs/meta/dependencies.md](docs/meta/dependencies.md) to reflect `package:web` (`web_paste_helper_web.dart`).
- **Why:** Keeps future tasks (Play Store submission, Desktop clipboard paste, KGP migration, Wasm/E2EE backups) and known warnings/mitigations tracked in `docs/`.
- **Verified:** `./run.sh --audit` and `./git-sync.sh --sync` passed.

## [2026-12-10 11:24] Edge-to-Edge Fix, ProGuard Cleanup & AAB `1.1.6+2026121001`

- **Goal:** Resolve Google Play Console Edge-to-Edge, deprecated API, and DEX obfuscation notices for `v1.1.6`.
- **Changes:** Added `WindowCompat.setDecorFitsSystemWindows(window, false)` in [MainActivity.kt](src/android/app/src/main/kotlin/com/abyss/chat/MainActivity.kt); removed stale `super_clipboard` keep rule in [proguard-rules.pro](src/android/app/proguard-rules.pro); bumped `src/pubspec.yaml` to `1.1.6+2026121001`; documented Play Console manual items & PiP in [docs/TODO.md](docs/TODO.md) and [docs/ISSUES.md](docs/ISSUES.md).
- **Why:** Ensures backward-compatible Edge-to-Edge on Android 15+ alongside R8 obfuscation and 16 KB alignment.
- **Verified:** `./run.sh --aab` built `releases/Abyss-Chat-v1.1.6-2026121001.aab` (95.0 MB) under 80% cgroup cap; 16/16 64-bit `.so` files verified `>= 16384` alignment.
