<p align="center">
  <a href="README.md">简体中文</a> · <strong>English</strong> · <a href="README.zh-Hant.md">繁體中文</a> · <a href="README.ja.md">日本語</a>
</p>

<p align="center">
  <img src="docs/preview/duobar-en.png" width="840" alt="DuoBar example panel showing 82% charge, Wi-Fi, Bluetooth audio and VPN">
</p>

<p align="center">
  <strong><a href="https://github.com/elovria/DuoBar/releases/latest">Download for Mac</a></strong>　·　<a href="https://elovria.com/apps/duobar?lang=en">Try the demo</a>　·　<a href="https://github.com/elovria/DuoBar/releases">Release notes</a>
  <br>
  <sub>macOS 14 or later　·　Universal for Apple silicon and Intel　·　MIT licensed</sub>
</p>

DuoBar fits your battery, network and system activity into one Mac menu bar icon. Click it and the icon separates into three rows. Open any row for details and controls.

## How to read the icon

| Position | What you see in the Daily scene | Click to explore |
| --- | --- | --- |
| **Ring** | Remaining charge. A bolt means charging. A plug means connected to power without charging. | Time remaining, maximum capacity and cycle count |
| **Center** | Wi-Fi, Ethernet or a personal hotspot | Check signal strength or switch Wi-Fi networks |
| **Four dots** | Mute, Bluetooth audio, VPN and memory pressure, from left to right | Hover over an indicator to highlight its dot in the menu bar |

In **1.7.2 built from source**, open **Settings → Icon** to preview the icon on a light or dark menu bar. Hover over a row or dot to highlight it in the enlarged icon. Click the icon to see the panel open. Drag rows or dots to swap them, or use all four dots as a meter for CPU usage or network speed.

## Switch scenes or take a quick look

- **In a meeting**, check whether the mic is in use and sound is muted. Turn on mic detection in **Settings → Scenes** to switch to Meeting automatically.
- **At your desk**, switch to Dev to keep CPU usage, network speed and signal strength in view. DuoBar can switch when you connect an external display.
- **For a quick check**, hover over the icon and hold <kbd>⌥ Option</kbd> to see CPU, network speed and memory. Release the key to return to your layout.

<details>
<summary>Saved layouts, recent changes and charging animation</summary>

- Edits are saved to the current scene. Save a copy first to keep the previous layout. All scenes share icon size and colors.
- Automatic switching is off by default. Meeting takes priority. A switch waits until the panel and Settings close. A manual choice lasts until the trigger changes.
- Recent keeps up to three changes until you quit, without network or device names. You can clear the list or turn it off.
- With the battery on the ring, plugging in plays a short animation once. Preview or disable it in **Icon → Colors & Animation**. Low Power Mode and Reduce Motion skip it.
- The icon shrinks to fit shorter menu bars and returns to its original size when you disconnect the display. Hold <kbd>⌘</kbd> and drag to reposition it.

</details>

## Install

1. Download the file ending in `-universal.dmg` from the [latest release](https://github.com/elovria/DuoBar/releases/latest). Both architectures use the same file.
2. Open the disk image, drag **DuoBar** into Applications and launch it. DuoBar is self-signed and has not been notarized by Apple. If macOS blocks the first launch, verify the source before choosing **Open Anyway** in **System Settings → Privacy & Security**.
3. DuoBar follows your system language. Choose English, 简体中文, 繁體中文 or 日本語 in **Settings → General → Language** to override it.

The app includes `arm64` and `x86_64` code. AMD systems need a working x86-64 macOS installation. DuoBar has not been tested on AMD hardware.

## Permissions and feedback

macOS requires location permission to show Wi-Fi names. Scanning starts when you open Wi-Fi details. DuoBar saves passwords in your local Keychain only if you choose **Remember Password**. Clear them in General. Join enterprise networks in System Settings. The Bluetooth indicator only checks whether Bluetooth is on.

Draft a report in **Settings → Feedback** or [browse existing issues](https://github.com/elovria/DuoBar/issues). **Continue on GitHub** passes your draft in the URL for you to review and publish. **Issues are public.** Leave out passwords, network names and personal information.

<details>
<summary>Build from source</summary>

**Version 1.7.1 from source** shows download speed in blue ↓ and upload speed in orange ↑. Open the network or speed row and move the pointer over the graph to inspect up to 60 seconds of readings. The graph combines Wi-Fi, Ethernet and USB tethering and clears when sampling stops. Use the refresh button next to the Wi-Fi switch to scan again.

Install the full version of Xcode with support for both architectures.

```bash
git clone https://github.com/elovria/DuoBar.git
cd DuoBar
swift test
scripts/build.sh
```

The app is written to `build/app.noindex/DuoBar.app`. Run `scripts/package.sh` to create a universal DMG.

</details>

[MIT License](LICENSE) · DuoBar is an independent project with no affiliation to Apple Inc.
