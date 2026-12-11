# Build and verification

This branch is based on LocalSend v1.19.0. Use the Flutter and Rust versions in [.fvmrc](../.fvmrc) and [rust-toolchain.toml](../rust-toolchain.toml). Do not regenerate lockfiles or fetch unsigned replacements simply to repair a build. On a new machine, run Flutter's prerequisite checks before compiling.

## Platform builds

- **Windows x64:** Windows with Visual Studio Build Tools and Desktop development with C++ (MSVC, CMake and Windows SDK). Run `flutter build windows --release` in `app/`. Archive the whole `app/build/windows/x64/runner/Release/` directory, not just the executable. Include the relevant license notices and document the VC++ runtime requirement if it is not bundled.
- **macOS:** use macOS with a matching Xcode, CocoaPods and the appropriate Rust targets. Run `flutter build macos --release` in `app/`. Verify the architectures in the resulting bundle, declared minimum OS, signature and sandbox network-client/server entitlements. Local preview builds here used a separate bundle identity and ad-hoc signing: they are not notarized. Do not copy upstream signing credentials or tell users to disable system protection.
- **Android ARM64:** use Android SDK/NDK and Java versions required by the repo. Use `flutter build apk --release --target-platform android-arm64` in `app/` with your own release signing configuration. This fork has a distinct application ID. Preserve an existing release key privately if upgrading a previously installed test build; never commit it. Check the actual manifest and native library ABI/alignment in the finished APK.

## Local checks

```sh
flutter pub get --enforce-lockfile
cargo check --locked -p rust_lib_localsend_app
cargo test --locked -p localsend --features discovery --test v2_tls_pinning
cargo test --locked -p localsend --features discovery --lib discovery::receive_window
cd app
flutter analyze --no-pub
flutter test --no-pub
```

The test suite includes a release-style check without debug observers: advertising starts only after the receiver binds and is revoked when the tab stops accepting. Flutter and Rust tests do not establish device-to-device throughput.

## Release checks

Build each package, record its source revision and SHA-256, then launch that exact artifact. Always rebuild Flutter and the Rust bridge together when the bridge changes. Test a synthetic file via the normal UI, confirm the receiving hash, and test that a previously discovered address refuses new transfers after Receive is closed. Separate discovery, successful connection, confirmed receipt, and closure. Check both directions on the intended platforms, with and without VPN as applicable, and use only a trusted local network. Don't infer pass status from an APK signature or an open port.

Observed on the r2 desktop previews: Windows detected macOS automatically; the Windows → macOS GUI transfer over a direct address passed a file hash check. Mac also detected Windows and transferred a file through the UI after the local Windows firewall was scoped to the app and its private subnet. Both closed their reception listener when leaving Receive; Windows disappeared from the Mac list. Android was packaged and signature-checked; phone-to-device transfer has not been verified. See the latest test notes before assuming the reverse direction or other device combinations have passed.

## GitHub Actions on the fork

- **CI** runs on pushes to `receive-tab` or `main` and on PRs into those branches. It runs Dart formatting and analysis, Flutter tests, the real Rust bridge integration tests, Clippy, and Rust tests. PR jobs only have read access and don't use release keys.
- **Receive Tab release** runs on a tag such as `receive-v1.19.1` pushed to this fork. It runs CI first, then builds Windows x64 portable ZIP, a macOS universal ZIP (Apple Silicon and Intel), and separate Android ARM64 and x86_64 APKs. It stores SHA-256 files alongside the binaries, then creates a **draft** GitHub Release. It never publishes the draft or submits to WinGet. Tag the intended commit from `receive-tab`, not upstream `main`.
- Windows is unsigned. macOS is ad-hoc signed, not notarized, and omits the system Share extension and Finder service. The build declares macOS 12 as its minimum; runtime compatibility on 12 has not been tested. Install with the OS protections left enabled. Build artifacts don't verify actual device-to-device transfers.
- Android is unsigned unless **both** `RECEIVE_ANDROID_KEYSTORE_B64` and `RECEIVE_ANDROID_KEY_PROPERTIES_B64` are set in the fork's Actions secrets. Set the first to the base64-encoded dedicated keystore and the second to the base64-encoded Java properties containing `keyAlias`, `keyPassword`, and `storePassword` (omit `storeFile`, which CI supplies). Use the same key between releases and increment the build number in `app/pubspec.yaml` before each tag. An APK labeled `unsigned` must be signed before installation; it cannot upgrade an existing signed build. Do not copy upstream keys or commit these secrets.
- To build without creating a release, dispatch **Receive Tab release** from Actions and select the intended branch. GitHub only offers manual dispatch after the workflow is on the default branch. The tag trigger does not need a change to the default branch.

Example, after reviewing the committed version and tests:

```sh
git tag receive-v1.19.1 <reviewed-commit-sha>
git push origin refs/tags/receive-v1.19.1
```

Open the draft under **Releases** after all jobs pass, verify the binaries, then publish it yourself.
