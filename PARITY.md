<!-- SPDX-License-Identifier: AGPL-3.0-only -->
# Parity Matrix: Ambio (Android / Kotlin) → Ambio (iOS / Swift)

Upstream Commit: `6fea0cabf36d577760a3a716b060961812c578fc` (`jaimebg/Ambio`)
Upstream License: MIT (`Copyright (c) 2026 JBGSoft`) → Target License: `AGPL-3.0-only`

## Core Domain Models & Codecs

| Upstream Module / Class | Swift Counterpart | Parity |
|---|---|---|
| `core/domain/model/Sound.kt` + `SOUND_CATALOGUE` in `SoundRepositoryImpl.kt` | `Sources/AmbioCore/Models/Sound.swift` (`Sound`, `ActiveSound`, `SoundCatalogue.all`) | Exact 12-sound catalogue, IDs, names, canonical order, themes, glows, particle mappings |
| `core/domain/model/SoundTheme.kt` | `Sources/AmbioCore/Models/SoundTheme.swift` | Exact 6 themes & all 36 ARGB hex constants (`RAIN`, `FIREPLACE`, `FOREST`, `OCEAN`, `CAVE`, `NOISE`) |
| `core/domain/model/SoundGlow.kt` | `Sources/AmbioCore/Models/MixGradient.swift` (`SoundGlow`) | Exact 12 distinct glow colours in catalogue order |
| `core/domain/model/AmbioPalette.kt` | `Sources/AmbioCore/Models/AppColor.swift` | Exact WCAG relative luminance, contrast ratio, 0.01-step lightening/darkening adjustment to >= 4.5, `averageOf`, `mixPalettes` |
| `core/domain/model/MixGradient.kt` | `Sources/AmbioCore/Models/MixGradient.swift` | Exact 3-stop fixed gradient, `#0C0E12` base, ordinal sorting, 1/2/3-color stop calculation |
| `core/domain/model/MixCodec.kt` | `Sources/AmbioCore/Models/MixCodec.swift` | Exact comma/`:level` codec, 2-decimal formatting, 3-sound ceiling truncation in catalogue order, fallback to first sound |
| `core/domain/model/AppMode.kt`, `MixSlot.kt`, `TimerPreset.kt`, `TimerState.kt`, `UserPreferences.kt` | `Sources/AmbioCore/Models/AppModels.swift` | Exact enums, state payloads, progress calculation, preferences defaults |
| `core/domain/model/SessionPlan.kt`, `SessionPlanEditing.kt`, `PlanCodec.kt` | `Sources/AmbioCore/Models/SessionPlan.swift` | Exact Focus/Break steps, 1..120 / 1..60 clamping, max 12 steps, `withRowChoice`, `withStepMinutes`, `withAddedStep`, `F25,B5;loop/end` codec |
| `core/domain/model/Session.kt` | `Sources/AmbioCore/Session/SessionEngine.swift` + `Data/SessionRepository.swift` | Exact `Session(id, soundId, durationMinutes, completedAt, wasCompleted)` |

## UI Effects & Particle Simulation

| Upstream Module / Class | Swift Counterpart | Parity |
|---|---|---|
| `ui/effects/BudgetAllocation.kt` | `Sources/AmbioCore/Models/ParticleEngine.swift` (`ParticleBudget.allocate`) | Exact floor-first allocation, largest-remainder distribution with `ParticleType.ordinal` tie-break, per-type ceiling enforcement |
| `ui/effects/ParticleSpec.kt`, `Particle.kt`, `ParticleField.kt` | `Sources/AmbioCore/Models/ParticleEngine.swift` (`ParticleSpec`, `Particle`, `ParticleField`) | Exact 6 particle types, all physics ranges, ceilings, 8s buildup / 3s fadeout intensity, ember mean-reverting drift, leaf/wisp sway, deterministic seedable PRNG |
| `ui/effects/EffectsAvailability.kt`, `PaneLayout.kt` | `Sources/AmbioCore/Models/EffectsAvailability.swift` | Exact Reduce Motion / Low Power Mode gating, 840pt expanded threshold, responsive sizing formulas |
| `ui/effects/MixGradientBackground.kt`, `AmbientEffectsOverlay.kt` | `Sources/AmbioApp/Components/MixGradientBackground.swift` | Exact 3 asymmetric radial blob anchors, 0.8 alpha, 0.75 radius, animated crossfade, 60fps `TimelineView` + `Canvas` particle renderer |

## Audio Engine, Media Session & Haptics

| Upstream Module / Class | Swift Counterpart | Parity |
|---|---|---|
| `media/MixPlayer.kt` | `Sources/AmbioCore/Audio/AudioEngine.swift` (`AmbientAudioEngine`), `Audio/MixTransitionEngine.swift` | Multi-track mixer, equal-power bus (`1/sqrt(N)`), 1500ms fade-in / 600ms fade-out, master 8000ms/3000ms fades, 0.2x ducking, interruption pause/auto-resume |
| `media/MixArtwork.kt`, `MixColors.kt`, `AudioService.kt` | `Sources/AmbioCore/Audio/AudioEngine.swift` (`MixArtwork`), `Audio/MediaPlaybackController.swift` | 256x256 radial gradient PNG artwork with color-keyed cache, `AVAudioSession(.playback)`, `MPNowPlayingInfoCenter`, `MPRemoteCommandCenter` |
| `core/common/audio/ChimePlayer.kt` + `ChimeRepository.kt` | `Sources/AmbioCore/Audio/AudioSupport.swift` | One-shot `AVAudioPlayer` for `timer_chime` and `success_chime` with system sound fallback |
| `core/common/haptics/HapticManager.kt` | `Sources/AmbioCore/Audio/AudioSupport.swift` | `click`, `tick`, `heavyClick`, `timerComplete` using `UIImpactFeedbackGenerator` / `UISelectionFeedbackGenerator` / `UINotificationFeedbackGenerator` |
| `core/data/src/main/res/raw/*.ogg` (14 files) | `Resources/Audio/*.m4a` (14 files) | Every ambient loop & chime converted from `.ogg` to AAC `.m4a` and verified decodable via `AVAudioFile` |
| `app/res/mipmap` + `assets/app-icon.png` | `Resources/Assets.xcassets/AppIcon.appiconset` | Full iPhone/iPad/App Store 1024px icon set generated from upstream 512x512 icon |

## Data Layer, Session Runner & Background Notifications

| Upstream Module / Class | Swift Counterpart | Parity |
|---|---|---|
| `core/data/datastore/PreferencesDataStore.kt` | `Sources/AmbioCore/Data/PreferencesRepository.swift` | All 12 preference keys persisted via `UserDefaults` with identical defaults |
| `core/data/repository/SoundRepositoryImpl.kt` | `Sources/AmbioCore/Data/SoundRepository.swift` | FOCUS and BREAK slots, BREAK fallback to FOCUS, max-3 ceiling, never-empty guard, optimistic override + rollback |
| `core/data/repository/SessionRepositoryImpl.kt` + Room `SessionEntity` | `Sources/AmbioCore/Data/SessionRepository.swift` | Persistent JSON storage, ordering descending by `completedAt`, total minutes & completed count queries, delete |
| `core/data/repository/TimerRepositoryImpl.kt` | `Sources/AmbioCore/Session/SessionEngine.swift` (`TimerRepository`) | Wall-clock accurate countdown, pause/resume/reset, startTimer & startBreak |
| `core/data/session/SessionRunnerImpl.kt` | `Sources/AmbioCore/Session/SessionEngine.swift` (`SessionRunner`) | Step-by-step plan execution, lap counting on repeat, `StepStarted`/`StepCompleted`/`PlanCompleted` events |
| `core/domain/usecase/*` (10 use cases) | `Sources/AmbioCore/UseCases/UseCases.swift` | Full port of all 10 domain use cases |
| Android notification / background execution | `Sources/AmbioCore/Audio/AudioSupport.swift` (`FocusNotificationScheduler`) | `UNUserNotificationCenter` local notifications on timer/break end + `UIBackgroundModes: [audio]` |
| Upstream persistence + offline model | `Sources/AmbioCore/Data/SavedMixRepository.swift`, `MixesViewModel.swift` | Built-in 6 soundscape presets + full user preset CRUD persistence |
| Upstream statistics | `Sources/AmbioCore/ViewModels/StatsViewModel.swift`, `Analytics/FocusInsightsEngine.swift` | Stats totals, history rows, 7-day weekly chart aggregation, streak/average/top-sound insights |
| Upstream backup/offline integrity | `Sources/AmbioCore/Data/BackupService.swift` | Versioned JSON backup export/import & catalogue validation |

## ViewModels & UI Screens

| Upstream Screen / ViewModel / Component | Swift Counterpart | Parity |
|---|---|---|
| `feature/home/HomeViewModel.kt`, `HomeUiState.kt`, `HomeEvent.kt` | `Sources/AmbioCore/ViewModels/HomeViewModel.swift` | All 22 events, mode switching, audibleSlot vs pickerSlot, break sound mid-break toggling, sleep timer silent completion, chime/haptic/session recording |
| `feature/home/HomeScreen.kt` + all home components | `Sources/AmbioApp/Views/HomeScreen.swift`, `Components/TimerDialView.swift`, `ControlBarViews.swift`, `SoundPickerAndPlanViews.swift` | Mode toggle, circular dial, presets & custom steppers, sleep timer chips, transport, master volume, mix bar, 12-sound grid, active track sliders, plan editor, adaptive 2-pane layout |
| `feature/settings/SettingsViewModel.kt` + `SettingsScreen.kt` | `Sources/AmbioCore/ViewModels/SettingsViewModel.swift`, `Views/SettingsScreen.swift` | All 4 toggles (Haptics, Chime, Break Sound, Effects) + link to About & Credits |
| `feature/stats/StatsViewModel.kt` + `StatsScreen.kt` | `Sources/AmbioCore/ViewModels/StatsViewModel.swift`, `Views/StatsScreen.swift` | Totals, streak/average cards, SwiftUI `Charts` 7-day bar chart, history rows, delete confirmation dialog |
| Custom Soundscape Presets Library | `Sources/AmbioApp/Views/MixesLibraryView.swift` | Built-in + custom mixes save/rename/load/delete/restore + quick-apply chips in picker |
| About & Credits / Attribution | `Sources/AmbioApp/Views/AboutCreditsScreen.swift` | Full upstream credits, MIT/AGPL license note, CC0 Freesound & synthesised attribution |
| `feature/tile/*` (Android-only Quick Settings Tile) | Lock Screen / Control Center `MPRemoteCommandCenter` + `MPNowPlayingInfoCenter` | iOS-native equivalent system playback controls |

## Automated Test Parity

| Upstream Test Suite | Swift XCTest Suite |
|---|---|
| `MixCodecTest.kt` | `Tests/AmbioTests/CodecAndModelTests.swift` (19 `MixCodec` tests) |
| `PlanCodecTest.kt`, `SessionPlanTest.kt`, `SessionPlanEditingTest.kt` | `Tests/AmbioTests/CodecAndModelTests.swift` |
| `MixGradientTest.kt`, `ThemeContrastTest.kt` | `Tests/AmbioTests/CodecAndModelTests.swift` (exhaustive 298 single/2/3-sound WCAG AA verification) |
| `BudgetAllocationTest.kt`, `ParticleFieldTest.kt`, `ParticleTest.kt`, `AmbientEffectsOverlayTest.kt` | `Tests/AmbioTests/ParticleAndEffectsTests.swift` |
| `SoundRepositoryImplTest.kt` (26 tests), `PreferencesDataStoreTest.kt` | `Tests/AmbioTests/SoundRepositoryAndPreferencesTests.swift` |
| `TimerRepositoryImplTest.kt`, `SessionRunnerImplTest.kt`, `HomeViewModelTest.kt`, `StatsViewModelTest.kt`, `SettingsViewModelTest.kt` | `Tests/AmbioTests/SessionTimerAndHomeViewModelTests.swift` |
| `MixPlayer` / `AudioService` / `MixArtwork` / audio file integrity | `Tests/AmbioTests/AudioAndMediaTests.swift` (real `AVAudioFile` decode checks for all 14 `.m4a` assets) |
| End-to-end user journeys | `UITests/AmbioUITests/AmbioUITests.swift` (5 XCUITest flows) |
