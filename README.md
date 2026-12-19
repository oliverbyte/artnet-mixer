# ArtNet Mixer

<p align="center"><img src="docs/img/icon.png" width="120" alt="ArtNet Mixer icon"></p>

A minimal Art-Net lighting desk built with Flutter: one fader per DMX channel (1–512).

![ArtNet Mixer screenshot](docs/img/screenshot.png)

**Website:** https://oliverbyte.github.io/artnet-mixer/ · **Downloads:** [Releases](https://github.com/oliverbyte/artnet-mixer/releases/latest)

## Features

- Selectable universe (0–32767), network interface and target IP (broadcast or unicast)
- Sends ArtDmx over UDP (port 6454) at 30 Hz
- Double-click a fader to reset it to 0; the **Reset** button sets all faders to 0
- macOS and Windows builds (the code is plain `dart:io`, so Linux should work too)

> A browser-only / GitHub Pages version is not possible, because browsers cannot send UDP.
> The macOS build is not notarized: right-click → **Open** on first launch.

## Run from source

    flutter run -d macos     # or: -d windows

## Internals

- `lib/main.dart` – the whole app. `ArtNetSender` builds and sends ArtDmx packets from a socket bound to the chosen interface address; `MixerPage` holds the 512-byte DMX buffer and a 30 Hz timer; `ChannelFader` is a custom-painted fader.
- `tool/render_assets_test.dart` – renders the app icon and the screenshot (`flutter test tool/render_assets_test.dart`, output in `build/assets/`).
- `.github/workflows/release.yml` – every push to `main` builds macOS and Windows and publishes a GitHub release `v0.1.<run number>`.
- macOS needs the `network.client`/`network.server` sandbox entitlements (already set).

## License

Licensed under the [GNU Affero General Public License v3.0](LICENSE) (AGPL-3.0).
