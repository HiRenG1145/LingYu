#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <commctrl.h>
#include <windows.h>

// LingYu: bitsdojo_window provides frameless window and hide-on-startup.
#include <bitsdojo_window_windows/bitsdojo_window_plugin.h>

#include "flutter_window.h"
#include "utils.h"

#pragma comment(lib, "comctl32.lib")

// LingYu: focus mode flag. When enabled, WM_GETMINMAXINFO is bypassed so the
// Flutter side can maximize the window to full screen for the blurred
// background focus style. Toggled from Dart via WM_LINGYU_FOCUS_MODE.
static bool g_focus_mode_enabled = false;

static const UINT WM_LINGYU_FOCUS_MODE = WM_APP + 1;

LRESULT CALLBACK LingYuWindowSubclassProc(HWND hwnd, UINT message,
                                          WPARAM wparam, LPARAM lparam,
                                          UINT_PTR uidsubclass,
                                          DWORD_PTR dwrefdata) {
  switch (message) {
    case WM_GETMINMAXINFO:
      // In focus mode, keep the default sizing so the window can cover the
      // whole screen. Otherwise let bitsdojo's min/max apply.
      if (g_focus_mode_enabled) {
        return 0;
      }
      break;
    case WM_LINGYU_FOCUS_MODE:
      g_focus_mode_enabled = (wparam != 0);
      return 0;
  }
  return DefSubclassProc(hwnd, message, wparam, lparam);
}

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  // LingYu: single instance guard. When a second copy is launched, exit
  // immediately so multiple processes never fight over the same Hive
  // storage lock files (PathAccessException: lock failed).
  HANDLE single_instance_mutex =
      ::CreateMutexW(nullptr, FALSE, L"LingYu_SingleInstance_Mutex");
  if (single_instance_mutex == nullptr ||
      ::GetLastError() == ERROR_ALREADY_EXISTS) {
    if (single_instance_mutex != nullptr) {
      ::CloseHandle(single_instance_mutex);
    }
    return EXIT_SUCCESS;
  }

  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

  // LingYu: frameless window + hidden on startup (waiting for hotkey).
  bitsdojo_window_configure(BDW_CUSTOM_FRAME | BDW_HIDE_ON_STARTUP);

  flutter::DartProject project(L"data");

  std::vector<std::string> command_line_arguments =
      GetCommandLineArguments();

  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project);
  Win32Window::Point origin(10, 10);
  Win32Window::Size size(1280, 720);
  if (!window.Create(L"lingyu", origin, size)) {
    return EXIT_FAILURE;
  }
  // LingYu: install a subclass before bitsdojo's own subclass, so we can
  // control WM_GETMINMAXINFO while the focus (blurred background) mode is on.
  ::SetWindowSubclass(window.GetHandle(), LingYuWindowSubclassProc, 1, 0);
  // LingYu: keep the floating window always on top.
  ::SetWindowPos(window.GetHandle(), HWND_TOPMOST, 0, 0, 0, 0,
                 SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE);
  window.SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  ::CoUninitialize();
  return EXIT_SUCCESS;
}
