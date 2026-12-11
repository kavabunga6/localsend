#include "flutter_window.h"

#include <optional>
#include <wtsapi32.h>

#include "flutter/generated_plugin_registrant.h"

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  session_registered_ = WTSRegisterSessionNotification(
      GetHandle(), NOTIFY_FOR_THIS_SESSION) != FALSE;
  session_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(), "receive/windows_session",
          &flutter::StandardMethodCodec::GetInstance());
  session_channel_->SetMethodCallHandler(
      [this](const auto& call, auto result) {
        if (call.method_name() == "available" && session_registered_) {
          result->Success(flutter::EncodableValue(session_available_));
        } else {
          result->NotImplemented();
        }
      });
  return true;
}

void FlutterWindow::OnDestroy() {
  if (session_channel_) {
    session_channel_->SetMethodCallHandler(nullptr);
    session_channel_.reset();
  }
  if (session_registered_ && GetHandle()) {
    WTSUnRegisterSessionNotification(GetHandle());
    session_registered_ = false;
  }
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  if (message == WM_DESTROY && session_registered_) {
    WTSUnRegisterSessionNotification(hwnd);
    session_registered_ = false;
  }
  if (message == WM_WTSSESSION_CHANGE && session_channel_) {
    if (wparam == WTS_SESSION_LOCK || wparam == WTS_CONSOLE_DISCONNECT ||
        wparam == WTS_REMOTE_DISCONNECT || wparam == WTS_SESSION_LOGOFF ||
        wparam == WTS_SESSION_UNLOCK) {
      session_available_ = wparam == WTS_SESSION_UNLOCK;
      session_channel_->InvokeMethod(
          "available", std::make_unique<flutter::EncodableValue>(session_available_));
    }
  }

  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
