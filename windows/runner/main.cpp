#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>

#include "flutter_window.h"
#include "utils.h"

namespace {
constexpr wchar_t kMutexName[] = L"SomaSmartResourceManager.SingleInstance";
constexpr wchar_t kWindowClassName[] = L"FLUTTER_RUNNER_WIN32_WINDOW";

void RegisterProtocolHandler() {
  // Per-user registration (no admin). Enables com.example.somasmartresourcemanager:// links.
  HKEY key = nullptr;
  const std::wstring base = L"Software\\Classes\\com.example.somasmartresourcemanager";
  if (RegCreateKeyExW(HKEY_CURRENT_USER, base.c_str(), 0, nullptr, 0, KEY_WRITE, nullptr, &key, nullptr) != ERROR_SUCCESS) {
    return;
  }
  const std::wstring desc = L"URL:SOMA SMART Resource Manager";
  RegSetValueExW(key, L"", 0, REG_SZ, reinterpret_cast<const BYTE*>(desc.c_str()), static_cast<DWORD>((desc.size() + 1) * sizeof(wchar_t)));
  RegSetValueExW(key, L"URL Protocol", 0, REG_SZ, reinterpret_cast<const BYTE*>(L""), sizeof(wchar_t));
  RegCloseKey(key);

  wchar_t exePath[MAX_PATH] = {0};
  GetModuleFileNameW(nullptr, exePath, MAX_PATH);
  const std::wstring command = std::wstring(L"\"") + exePath + L"\" \"%1\"";
  const std::wstring cmdKeyPath = base + L"\\shell\\open\\command";
  if (RegCreateKeyExW(HKEY_CURRENT_USER, cmdKeyPath.c_str(), 0, nullptr, 0, KEY_WRITE, nullptr, &key, nullptr) == ERROR_SUCCESS) {
    RegSetValueExW(key, L"", 0, REG_SZ, reinterpret_cast<const BYTE*>(command.c_str()), static_cast<DWORD>((command.size() + 1) * sizeof(wchar_t)));
    RegCloseKey(key);
  }
}

HWND FindExistingWindow() {
  return FindWindowW(kWindowClassName, L"SOMA SMART Resource Manager");
}

void ForwardArgsToExistingWindow(HWND hwnd, const std::wstring& args) {
  COPYDATASTRUCT cds;
  cds.dwData = 1;
  cds.cbData = static_cast<DWORD>((args.size() + 1) * sizeof(wchar_t));
  cds.lpData = const_cast<wchar_t*>(args.c_str());
  SendMessageW(hwnd, WM_COPYDATA, 0, reinterpret_cast<LPARAM>(&cds));
  SetForegroundWindow(hwnd);
}
}  // namespace

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  RegisterProtocolHandler();

  HANDLE mutex = CreateMutexW(nullptr, TRUE, kMutexName);
  if (mutex != nullptr && GetLastError() == ERROR_ALREADY_EXISTS) {
    HWND existing = FindExistingWindow();
    if (existing != nullptr && command_line != nullptr && wcslen(command_line) > 0) {
      ForwardArgsToExistingWindow(existing, command_line);
    } else if (existing != nullptr) {
      SetForegroundWindow(existing);
    }
    CloseHandle(mutex);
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
  if (!window.Create(L"SOMA SMART Resource Manager", origin, size)) {
    if (mutex) CloseHandle(mutex);
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  if (mutex) CloseHandle(mutex);
  ::CoUninitialize();
  return EXIT_SUCCESS;
}
