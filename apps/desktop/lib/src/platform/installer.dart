import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';

import 'package:ffi/ffi.dart';
import 'package:presenter_update/presenter_update.dart';

/// Installa senza domande e alla fine riapre l'app: vedi
/// `installer/defpresenter.iss`.
const _arguments = '/SILENT /NORESTART /AGGIORNA=si';

/// Avvia l'installer e chiude l'app, che si riapre da sola aggiornata.
///
/// L'app si chiude solo dopo il "Sì" alla richiesta di Windows: con un "No"
/// resta aperta com'era.
Future<void> installOnWindows(File file) async {
  final path = file.path;
  // Windows risponde solo quando si è scelto: qui non deve bloccare l'app.
  final code = await Isolate.run(() => _open(path, _arguments));
  if (code <= 32) {
    throw UpdateFailed(
      code == _accessDenied
          ? 'Windows non ha avuto la conferma.'
          : 'Windows non riesce ad aprire l’installazione (errore $code).',
    );
  }
  _closeWindow();
}

const _close = 0x0010;
const _accessDenied = 5;
const _showNormal = 1;

typedef _ShellExecuteNative = IntPtr Function(
  IntPtr window,
  Pointer<Utf16> verb,
  Pointer<Utf16> file,
  Pointer<Utf16> parameters,
  Pointer<Utf16> folder,
  Int32 show,
);
typedef _ShellExecute = int Function(
  int window,
  Pointer<Utf16> verb,
  Pointer<Utf16> file,
  Pointer<Utf16> parameters,
  Pointer<Utf16> folder,
  int show,
);

/// Chiude la finestra come farebbe la X. `exitApplication` di Flutter invece
/// ferma l'app prima di distruggere la finestra, e l'uscita finisce in errore.
void _closeWindow() {
  final user32 = DynamicLibrary.open('user32.dll');
  final find = user32
      .lookupFunction<
        IntPtr Function(IntPtr, IntPtr, Pointer<Utf16>, Pointer<Utf16>),
        int Function(int, int, Pointer<Utf16>, Pointer<Utf16>)
      >('FindWindowExW');
  final owner = user32
      .lookupFunction<
        Uint32 Function(IntPtr, Pointer<Uint32>),
        int Function(int, Pointer<Uint32>)
      >('GetWindowThreadProcessId');
  final post = user32
      .lookupFunction<
        Int32 Function(IntPtr, Uint32, IntPtr, IntPtr),
        int Function(int, int, int, int)
      >('PostMessageW');
  using((arena) {
    // Lo stesso nome che sta in `win32_window.cpp`.
    final kind = 'FLUTTER_RUNNER_WIN32_WINDOW'.toNativeUtf16(allocator: arena);
    final process = arena<Uint32>();
    var window = 0;
    while ((window = find(0, window, kind, nullptr)) != 0) {
      owner(window, process);
      if (process.value == pid) post(window, _close, 0, 0);
    }
  });
}

/// Apre un file come farebbe un doppio clic. Sopra 32 è andata bene.
int _open(String path, String arguments) {
  final execute = DynamicLibrary.open('shell32.dll')
      .lookupFunction<_ShellExecuteNative, _ShellExecute>('ShellExecuteW');
  return using(
    (arena) => execute(
      0,
      nullptr,
      path.toNativeUtf16(allocator: arena),
      arguments.toNativeUtf16(allocator: arena),
      nullptr,
      _showNormal,
    ),
  );
}
