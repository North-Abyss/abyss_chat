import 'dart:typed_data';

/// [WHAT] Represents a file pasted from the browser clipboard on Web.
/// [WHY] Decouples Web paste handling from native `super_clipboard` binaries.
class PastedWebFile {
  final String name;
  final Uint8List bytes;

  const PastedWebFile({required this.name, required this.bytes});
}

/// [WHAT] Registers a Web clipboard paste listener (no-op on non-Web).
/// [WHY] Avoids pulling `super_clipboard` / `irondash_engine_context` native `.so` into Android/Desktop builds.
void registerWebPasteListener(
  void Function(List<PastedWebFile> files, String? text) onPaste,
) {}

/// [WHAT] Unregisters the Web clipboard paste listener (no-op on non-Web).
/// [WHY] Ensures clean lifecycle symmetry on non-Web platforms.
void unregisterWebPasteListener() {}
