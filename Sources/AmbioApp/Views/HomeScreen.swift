// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import AmbioCore

/// Main Ambio Home screen: adaptive two-pane on iPad/landscape (>= 840pt) or full single-pane on portrait iPhone.
public struct HomeScreen: View {
    @ObservedObject public var coordinator: AmbioCoordinator

    public init(coordinator: AmbioCoordinator) {
        self.coordinator = coordinator
    }

    public var body: some View {
        let state = coordinator.homeViewModel.uiState
        let palette = state.activePalette
        let gradient = state.activeGradient

        GeometryReader { geo in
            let isExpanded = geo.size.width >= AmbioTheme.expandedPaneThreshold
            let isSmallHeight = geo.size.height < 600

            ZStack {
                MixGradientBackground(gradient: gradient)

                AmbientEffectsCanvas(
                    isPlaying: state.isPlaying,
                    mix: state.activeMix,
                    effectsEnabled: state.effectsEnabled
                )

                if isExpanded {
                    HStack(spacing: 0) {
                        homeColumn(
                            state: state,
                            palette: palette,
                            isSmallHeight: isSmallHeight,
                            showChangeButton: false
                        )
                        .frame(maxWidth: AmbioTheme.contentMaxWidth)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)

                        Divider().overlay(palette.surfaceVariant.swiftUIColor)

                        SoundPickerView(
                            sounds: state.availableSounds,
                            activeMix: state.pickerMix,
                            palette: palette,
                            pickerSlot: state.pickerSlot,
                            showSlotSwitch: state.breakSoundEnabled,
                            columns: 2,
                            presets: coordinator.mixesViewModel.uiState.presets,
                            onToggleSound: { coordinator.homeViewModel.onEvent(.toggleSound($0)) },
                            onLevelChange: { id, level in coordinator.homeViewModel.onEvent(.setSoundLevel(soundId: id, level: level)) },
                            onLevelChangeFinished: { id in coordinator.homeViewModel.onEvent(.soundLevelChangeFinished(soundId: id)) },
                            onSlotChange: { coordinator.homeViewModel.onEvent(.setPickerSlot($0)) },
                            onApplyPreset: { coordinator.applyPreset($0) }
                        )
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                } else {
                    homeColumn(
                        state: state,
                        palette: palette,
                        isSmallHeight: isSmallHeight,
                        showChangeButton: true
                    )
                }
            }
            .sheet(isPresented: Binding(
                get: { !isExpanded && state.showSoundPicker },
                set: { if !$0 { coordinator.homeViewModel.onEvent(.hideSoundPicker) } }
            )) {
                ZStack {
                    palette.background.swiftUIColor.ignoresSafeArea()
                    SoundPickerView(
                        sounds: state.availableSounds,
                        activeMix: state.pickerMix,
                        palette: palette,
                        pickerSlot: state.pickerSlot,
                        showSlotSwitch: state.breakSoundEnabled,
                        columns: 3,
                        presets: coordinator.mixesViewModel.uiState.presets,
                        onToggleSound: { coordinator.homeViewModel.onEvent(.toggleSound($0)) },
                        onLevelChange: { id, level in coordinator.homeViewModel.onEvent(.setSoundLevel(soundId: id, level: level)) },
                        onLevelChangeFinished: { id in coordinator.homeViewModel.onEvent(.soundLevelChangeFinished(soundId: id)) },
                        onSlotChange: { coordinator.homeViewModel.onEvent(.setPickerSlot($0)) },
                        onApplyPreset: { coordinator.applyPreset($0) },
                        onClose: { coordinator.homeViewModel.onEvent(.hideSoundPicker) }
                    )
                }
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
            }
            .sheet(item: Binding(
                get: { state.planDraft.map { PlanDraftBox(plan: $0) } },
                set: { if $0 == nil { coordinator.homeViewModel.onEvent(.hidePlanEditor) } }
            )) { box in
                PlanEditorView(
                    draft: box.plan,
                    palette: palette,
                    onRowChoice: { idx, choice in
                        coordinator.homeViewModel.onEvent(.setPlanRowChoice(index: idx, choice: choice))
                    },
                    onStepMinutes: { idx, mins in
                        coordinator.homeViewModel.onEvent(.setPlanStepMinutes(index: idx, minutes: mins))
                    },
                    onAddStep: { coordinator.homeViewModel.onEvent(.addPlanStep) },
                    onSave: { coordinator.homeViewModel.onEvent(.savePlan) },
                    onDismiss: { coordinator.homeViewModel.onEvent(.hidePlanEditor) }
                )
                .presentationDetents([.large])
            }
        }
        .preferredColorScheme(.dark)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("homeScreen")
    }

    private func homeColumn(
        state: HomeUiState,
        palette: AmbioPalette,
        isSmallHeight: Bool,
        showChangeButton: Bool
    ) -> some View {
        let dialSize: CGFloat = isSmallHeight ? 190 : 260

        return VStack(spacing: 10) {
            // Top navigation bar
            HStack(spacing: 8) {
                Spacer()
                Button {
                    coordinator.route = .stats
                } label: {
                    Image(systemName: "chart.bar.fill")
                        .font(.title3)
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(palette.surface.swiftUIColor.opacity(0.7)))
                        .foregroundStyle(Color.white)
                }
                .accessibilityIdentifier("openStatsButton")
                .accessibilityLabel("Statistics")

                Button {
                    coordinator.route = .mixes
                } label: {
                    Image(systemName: "square.stack.3d.up.fill")
                        .font(.title3)
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(palette.surface.swiftUIColor.opacity(0.7)))
                        .foregroundStyle(Color.white)
                }
                .accessibilityIdentifier("openMixesButton")
                .accessibilityLabel("Saved Mixes")

                Button {
                    coordinator.route = .settings
                } label: {
                    Image(systemName: "gearshape.fill")
                        .font(.title3)
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(palette.surface.swiftUIColor.opacity(0.7)))
                        .foregroundStyle(Color.white)
                }
                .accessibilityIdentifier("openSettingsButton")
                .accessibilityLabel("Settings")
            }
            .padding(.horizontal, 16)
            .padding(.top, 6)

            ScrollView(showsIndicators: false) {
                VStack(spacing: isSmallHeight ? 12 : 18) {
                    ModeToggleView(
                        selectedMode: state.mode,
                        palette: palette,
                        onSelect: { coordinator.homeViewModel.onEvent(.setMode($0)) }
                    )
                    .padding(.horizontal, 24)

                    let stepLabel = stepLabelFor(state: state)
                    TimerDialView(
                        timerState: state.timerState,
                        mode: state.mode,
                        isPlaying: state.isPlaying,
                        selectedMinutes: state.selectedMinutes,
                        stepLabel: stepLabel,
                        palette: palette,
                        size: dialSize
                    )

                    if state.mode == .timer {
                        TimerPresetSelectorView(
                            selectedPreset: state.selectedPreset,
                            customMinutes: state.customMinutes,
                            breakMinutes: state.breakMinutes,
                            sessionPlan: state.sessionPlan,
                            palette: palette,
                            onPresetSelected: { coordinator.homeViewModel.onEvent(.selectPreset($0)) },
                            onCustomMinutesChange: { coordinator.homeViewModel.onEvent(.setCustomMinutes($0)) },
                            onBreakMinutesChange: { coordinator.homeViewModel.onEvent(.setBreakMinutes($0)) },
                            onEditPlan: { coordinator.homeViewModel.onEvent(.showPlanEditor) }
                        )
                        .padding(.horizontal, 24)
                    } else {
                        SleepTimerSelectorView(
                            sleepMinutes: state.sleepMinutes,
                            palette: palette,
                            onSelect: { coordinator.homeViewModel.onEvent(.setSleepMinutes($0)) }
                        )
                        .padding(.horizontal, 24)
                    }
                }
                .padding(.top, 4)
                .padding(.bottom, 12)
            }

            // Transport controls
            VStack(spacing: 14) {
                HStack(spacing: 20) {
                    let showReset = state.mode == .timer && (state.timerState.isRunning || state.timerState.isPaused)
                    if showReset {
                        Button {
                            coordinator.homeViewModel.onEvent(.reset)
                        } label: {
                            Image(systemName: "stop.fill")
                                .font(.title3)
                                .frame(width: isSmallHeight ? 44 : 52, height: isSmallHeight ? 44 : 52)
                                .background(Circle().fill(palette.surfaceVariant.swiftUIColor))
                                .foregroundStyle(Color.white)
                        }
                        .accessibilityIdentifier("resetTimerButton")
                        .accessibilityLabel("Reset timer")
                    }

                    Button {
                        coordinator.homeViewModel.onEvent(.playPause)
                    } label: {
                        Image(systemName: state.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: isSmallHeight ? 24 : 28, weight: .bold))
                            .frame(width: isSmallHeight ? 64 : 76, height: isSmallHeight ? 64 : 76)
                            .background(Circle().fill(palette.primary.swiftUIColor))
                            .foregroundStyle(palette.onPrimary.swiftUIColor)
                            .shadow(color: palette.primary.swiftUIColor.opacity(0.45), radius: 12, y: 4)
                    }
                    .accessibilityIdentifier("playPauseButton")
                    .accessibilityLabel(state.isPlaying ? "Pause" : "Play")
                }

                // Master volume slider
                HStack(spacing: 10) {
                    Image(systemName: "speaker.fill")
                        .font(.caption)
                        .foregroundStyle(Color.white.opacity(0.7))
                    Slider(
                        value: Binding(
                            get: { Double(state.volume) },
                            set: { coordinator.homeViewModel.onEvent(.setVolume(Float($0))) }
                        ),
                        in: 0...1,
                        onEditingChanged: { editing in
                            if !editing {
                                coordinator.homeViewModel.onEvent(.volumeChangeFinished)
                            }
                        }
                    )
                    .tint(palette.primary.swiftUIColor)
                    .accessibilityIdentifier("masterVolumeSlider")
                    Image(systemName: "speaker.wave.3.fill")
                        .font(.caption)
                        .foregroundStyle(Color.white.opacity(0.7))
                }
                .padding(.horizontal, 28)
            }
            .padding(.top, 4)

            CurrentSoundBarView(
                activeMix: state.activeMix,
                palette: palette,
                showChangeButton: showChangeButton,
                mixTitle: state.mixTitle,
                onChangeClick: { coordinator.homeViewModel.onEvent(.showSoundPicker) }
            )
            .padding(.horizontal, 18)
            .padding(.bottom, 10)
        }
    }

    private func stepLabelFor(state: HomeUiState) -> String? {
        guard let progress = state.sessionProgress else { return nil }
        guard progress.plan.steps.count > 2 || progress.plan.repeatPlan else { return nil }
        switch progress.step {
        case .focus:
            return "Focus \(progress.focusOrdinal) of \(progress.focusCount)"
        case .break:
            return "Break"
        }
    }
}

private struct PlanDraftBox: Identifiable {
    let plan: SessionPlan
    var id: String { PlanCodec.encode(plan) }
}
