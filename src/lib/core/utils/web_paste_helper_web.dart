import 'dart:js_interop';
import 'dart:typed_data';
import 'package:web/web.dart' as web;

/// [WHAT] Represents a file pasted from the browser clipboard on Web.
/// [WHY] Decouples Web paste handling from native `super_clipboard` binaries.
class PastedWebFile {
  final String name;
  final Uint8List bytes;

  const PastedWebFile({required this.name, required this.bytes});
}

web.EventListener? _activeListener;

/// [WHAT] Registers a DOM `paste` listener on `window` to capture pasted images/files on Web.
/// [WHY] Replaces `super_clipboard` using `package:web`, avoiding 4 KB-aligned native `.so` dependencies on Android.
void registerWebPasteListener(
  void Function(List<PastedWebFile> files, String? text) onPaste,
) {
  unregisterWebPasteListener();
  _activeListener = ((web.Event event) {
    _handlePasteEvent(event as web.ClipboardEvent, onPaste);
  }).toJS;
  web.window.addEventListener('paste', _activeListener);
}

/// [WHAT] Removes the active DOM `paste` listener from `window`.
/// [WHY] Prevents memory leaks and duplicate callbacks when `ChatScreen` disposes.
void unregisterWebPasteListener() {
  if (_activeListener != null) {
    web.window.removeEventListener('paste', _activeListener);
    _activeListener = null;
  }
}

Future<void> _handlePasteEvent(
  web.ClipboardEvent event,
  void Function(List<PastedWebFile> files, String? text) onPaste,
) async {
  final data = event.clipboardData;
  if (data == null) return;

  final pastedFiles = <PastedWebFile>[];
  final fileList = data.files;
  for (var i = 0; i < fileList.length; i++) {
    final file = fileList.item(i);
    if (file == null) continue;
    final buffer = await file.arrayBuffer().toDart;
    final bytes = buffer.toDart.asUint8List();
    final name = file.name.isNotEmpty ? file.name : 'pasted_image.png';
    pastedFiles.add(PastedWebFile(name: name, bytes: bytes));
  }

  final text = data.getData('text/plain');
  if (pastedFiles.isNotEmpty || text.isNotEmpty) {
    onPaste(pastedFiles, text.isNotEmpty ? text : null);
  }
}
