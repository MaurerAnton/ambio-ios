<!-- SPDX-License-Identifier: AGPL-3.0-only -->
# Ambio — Native iOS Port

A native Swift, SwiftUI, AVFoundation, and MediaPlayer port of **Ambio** (`jaimebg/Ambio`), a focus timer and multi-track ambient soundscape mixer. Blend up to three CC0 ambient sounds, customize each track level with dynamic gradient and particle visuals, run Pomodoro presets or custom multi-step session plans, save and load custom soundscape mixes, track focus history with SwiftUI Charts, and listen in Ambient Mode with a sleep timer.

## Highlights

- **Three-Sound Mixer** — Blend up to three ambient sounds simultaneously with per-sound volume sliders, master volume, equal-power bus attenuation (`1 / sqrt(N)`), and smooth per-track fades.
- **12 Bundled Soundscapes** — Rain, Fireplace, Café, Forest, Birds, Crickets, Ocean, Stream, Cave, Wind, White Noise, Brown Noise (all transcoded cleanly to native AAC `.m4a` from upstream CC0 `.ogg` loops).
- **2 Completion Chimes** — Timer completion chime (`timer_chime.m4a`) and full-plan completion chime (`success_chime.m4a`) with system notification sound fallback.
- **Dynamic Theming & Ambient Particle Field** — Every mix blends its own gradient (fixed 3 stops) and WCAG AA-verified palette from all active sounds, accompanied by a 6-type physical particle simulation (droplets, embers, leaves, bubbles, wisps, motes) gated by Reduce Motion / Low Power Mode settings.
- **Pomodoro Timer & Custom Session Plans** — Built-in `25 min` / `50 min` / `Custom` / `Plan` modes, up to 12-step focus/break session plans with looping or single-run terminators, break-mix support, and background local notifications.
- **Saved Soundscape Mixes Library** — Built-in curated presets (`Rainy Café`, `Cozy Fireplace`, `Forest Retreat`, `Deep Ocean`, `Night Crickets`, `Pure Noise`) plus user-created mixes with save, rename, load, delete, and restore built-ins.
- **Focus Statistics & History** — Persistent JSON session log, streak tracking, averages, top sounds, 7-day SwiftUI `Charts` bar chart, and session deletion confirmation.
- **Ambient Mode + Sleep Timer** — Continuous loop playback with automatic silent sleep countdown (`Off`, `15`, `30`, `45`, `60`, `90` min).
- **Background Audio & Lock Screen Controls** — `AVAudioEngine` + `AVAudioPlayerNode` with `AVAudioSession.Category.playback`, `UIBackgroundModes: [audio]`, `MPNowPlayingInfoCenter` dynamic artwork, and `MPRemoteCommandCenter` play/pause/toggle/stop commands.
- **Adaptive Layout** — Two-pane split on iPad and landscape (>= 840 pt) and compact single-pane with sheets on iPhone portrait.
- **Offline-First** — Zero network calls, zero accounts, zero ads, zero tracking.

## Requirements

- iOS 16.0+
- Xcode 16+ / Swift 5.10
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`)

## Build & Test

```bash
xcodegen generate
xcodebuild test \
  -project Ambio.xcodeproj \
  -scheme Ambio \
  -destination "platform=iOS Simulator,name=iPhone 16" \
  -enableCodeCoverage YES \
  CODE_SIGNING_ALLOWED=NO
```

Repository hygiene & LOC parity check:

```bash
python3 tools/tidy.py --spdx AGPL-3.0-only --upstream-loc 9987 --min-ratio 0.65
```

## Project Structure

```text
Sources/
  AmbioCore/             # Pure models, codecs, theme/gradient engine, particle field,
                         # timer & session runner, repositories, audio & media controllers,
                         # ViewModels, analytics, backup, formatters
  AmbioApp/              # SwiftUI app entry, coordinator, views, and components
Tests/
  AmbioTests/            # Comprehensive unit & integration XCTest suite (links AmbioCore)
UITests/
  AmbioUITests/          # End-to-end XCUITest flows on iOS Simulator
Resources/
  Audio/                 # 14 CC0 ambient loops & chimes transcoded to .m4a
  Assets.xcassets/       # AppIcon derived from upstream assets/app-icon.png + colors
Config/
  Info.plist             # Background audio mode, orientation, app metadata
```

## Upstream Attribution & License

- **Upstream**: [Ambio](https://github.com/jaimebg/Ambio) by JBGSoft - Jaime Barreto, commit `6fea0cabf36d577760a3a716b060961812c578fc`, licensed under the **MIT License** (`Copyright (c) 2026 JBGSoft`).
- **Audio Assets**: All 14 ambient loops and chimes are CC0 / public domain from upstream `core/data/src/main/res/raw/*.ogg` (see [NOTICE](NOTICE) for full Freesound & synthesized provenance).
- **iOS Port License**: GNU Affero General Public License v3.0 only (**AGPL-3.0-only**) — see [LICENSE](LICENSE) and [NOTICE](NOTICE).
