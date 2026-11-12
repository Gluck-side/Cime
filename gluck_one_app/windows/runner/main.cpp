#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <string>
#include <vector>
#include <windows.h>

#include "app_links/app_links_plugin_c_api.h"
#include "flutter_window.h"
#include "utils.h"

namespace {

void RegisterAuthUrlProtocol() {
  // Scope registration to the current user; no installer or admin privileges
  // are required for Supabase recovery links to reopen Cime.
  std::vector<wchar_t> executable_path(32768);
  const DWORD path_length = GetModuleFileNameW(
      nullptr, executable_path.data(),
      static_cast<DWORD>(executable_path.size()));
  if (path_length == 0 || path_length >= executable_path.size()) {
    return;
  }

  const std::wstring command =
      L"\"" + std::wstring(executable_path.data(), path_length) + L"\" \"%1\"";
  HKEY scheme_key = nullptr;
  if (RegCreateKeyExW(HKEY_CURRENT_USER,
                      L"Software\\Classes\\com.gluckone.gluckone", 0,
                      nullptr, REG_OPTION_NON_VOLATILE, KEY_WRITE, nullptr,
                      &scheme_key, nullptr) != ERROR_SUCCESS) {
    return;
  }

  constexpr wchar_t kProtocolLabel[] = L"URL:Cime authentication";
  constexpr wchar_t kEmpty[] = L"";
  RegSetValueExW(scheme_key, nullptr, 0, REG_SZ,
                 reinterpret_cast<const BYTE*>(kProtocolLabel),
                 sizeof(kProtocolLabel));
  RegSetValueExW(scheme_key, L"URL Protocol", 0, REG_SZ,
                 reinterpret_cast<const BYTE*>(kEmpty), sizeof(kEmpty));

  HKEY command_key = nullptr;
  if (RegCreateKeyExW(scheme_key, L"shell\\open\\command", 0, nullptr,
                      REG_OPTION_NON_VOLATILE, KEY_WRITE, nullptr,
                      &command_key, nullptr) == ERROR_SUCCESS) {
    RegSetValueExW(command_key, nullptr, 0, REG_SZ,
                   reinterpret_cast<const BYTE*>(command.c_str()),
                   static_cast<DWORD>((command.size() + 1) * sizeof(wchar_t)));
    RegCloseKey(command_key);
  }

  RegCloseKey(scheme_key);
}

}  // namespace

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  RegisterAuthUrlProtocol();

  // Forward callbacks to the first process so Supabase's PKCE verifier and
  // session state remain available while completing recovery.
  if (SendAppLinkToInstance()) {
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

  flutter::DartProject project(L"data");

  std::vector<std::string> command_line_arguments =
      GetCommandLineArguments();

  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project);
  Win32Window::Point origin(10, 10);
  Win32Window::Size size(1280, 720);
  if (!window.Create(L"gluck_one_app", origin, size)) {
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
