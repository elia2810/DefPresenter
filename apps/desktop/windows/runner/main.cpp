#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>

#include "flutter_window.h"
#include "utils.h"

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

  flutter::DartProject project(L"data");

  std::vector<std::string> command_line_arguments =
      GetCommandLineArguments();

  // Con --projector questa è la finestra del proiettore, aperta dalla regia.
  bool projector = false;
  std::wstring monitor_id;
  const std::string monitor_flag = "--monitor=";
  for (const auto& argument : command_line_arguments) {
    if (argument == "--projector") {
      projector = true;
    } else if (argument.rfind(monitor_flag, 0) == 0) {
      // I nomi degli schermi sono sempre ASCII.
      const std::string id = argument.substr(monitor_flag.size());
      monitor_id = std::wstring(id.begin(), id.end());
    }
  }

  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project);
  if (projector) {
    window.SetProjector(monitor_id);
  }
  Win32Window::Point origin(10, 10);
  Win32Window::Size size(1280, 800);
  const wchar_t* title = projector ? L"DefPresenter proiettore" : L"DefPresenter";
  if (!window.Create(title, origin, size)) {
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  ::CoUninitialize();
  return EXIT_SUCCESS;
}
