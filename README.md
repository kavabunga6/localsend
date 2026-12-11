# LocalSend Receive

An independent fork of [LocalSend](https://github.com/localsend/localsend), based on v1.19.1. Send files directly between our Windows, macOS and Android clients on the same local network. No account, external relay, shared folder or custom Wi-Fi driver is needed for local transfers. This does not implement Apple AirDrop.

[Русский: инструкция и устранение проблем](docs/user-guide.ru.md) · [Build and verification](docs/builds.md) · [Security model](SECURITY.md)

## What differs from upstream LocalSend

The comparison is against [upstream v1.19.1](https://github.com/localsend/localsend/releases/tag/v1.19.1), not newer upstream releases. See the [actual branch diff](https://github.com/localsend/localsend/compare/v1.19.1...kavabunga6:localsend:receive-tab).

| Area | Upstream v1.19.1 | This fork |
| --- | --- | --- |
| Visibility | The receiving service is controlled separately from the active tab. | Open **Receive** to be discoverable and accept files; leaving closes the listener. Windows keeps receiving when an open, visible window only loses focus if session-lock notifications are available. |
| Automatic acceptance | Upstream Quick Save and favorite-based controls. | Automatic receipt requires explicit trust after comparing device fingerprints, tied to the peer's TLS identity. A matching name or favorite is not enough. |
| Device names | Suggests generated aliases. | Defaults to the system name (model fallback on Android) and preserves saved aliases. |
| Sending UI | Material navigation and device list. | Finder-inspired desktop sidebar, nearby-device tiles for ordinary sends, compact file selection, and a Receive panel with explicit status and collapsible connection details, and grouped settings with network controls kept under Advanced. Mobile keeps bottom navigation. |
| Web transfers | Browser-based sharing is available. | Web-link sending and receiving are disabled. |
| Build and distribution | Upstream stores, packages, signing and release pipelines. | Independent previews and [GitHub Actions](docs/builds.md#github-actions-on-the-fork) for Windows, macOS and Android. The Android package ID is separate. No upstream store or signing credentials. |

**Scope:** the desktop and mobile apps still use the LocalSend protocol. The new visuals do not make the app visible in the Apple AirDrop picker, and the CLI is not a Finder-style client. See [verified behavior and limits](docs/builds.md#release-checks) before claiming platform compatibility.

## Send a file

1. On the destination, open **Receive** and keep the window in front. Wait until it says reception is enabled.
2. On the sender, open **Send**, select files, and choose the destination under nearby devices. If it does not appear, use the manual-send control and switch to **IP**.
3. Accept the request on the destination. For a device you control, verify the fingerprints shown on both devices before granting automatic reception.

Receive is off by default. Switching away from Receive, hiding or minimizing the window, or putting the mobile app in the background stops incoming transfers. On Windows, switching focus to another app while Receive is still open does not stop reception when session-lock protection is available. Other devices can take several seconds to remove a previously discovered entry. Opening **Send** does not open a receiving server. Web-link sending and receiving are disabled in this fork. New profiles use the system device name by default; a saved custom name can be kept or reset in Settings.

## Preview status

The releases of upstream LocalSend are not builds of this fork. Windows x64, macOS (Intel and Apple Silicon) and Android ARM64 were packaged as local previews; there is no official store listing or upstream signing for them. The original LocalSend can compete for the same local port: close it before running this fork. Read the [release checks](docs/builds.md#release-checks) before claiming end-to-end coverage or distributing a package.

## Development

Use Flutter 3.41.9 and Rust 1.97.1, with the lockfiles kept intact. See [Build and verification](docs/builds.md) and [Contributing](CONTRIBUTING.md). The guarded receiving design is documented [here](docs/receive-tab-implementation.md).

This fork retains upstream copyright and the [Apache 2.0 license](LICENSE). Upstream sponsorship, release links, signatures and support channels refer to the original project, not to this fork.
