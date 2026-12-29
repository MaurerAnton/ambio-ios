// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import AmbioCore

/// Settings screen matching upstream `SettingsScreen.kt` plus link to About & Credits.
public struct SettingsScreen: View {
    @ObservedObject public var coordinator: AmbioCoordinator

    public init(coordinator: AmbioCoordinator) {
        self.coordinator = coordinator
    }

    public var body: some View {
        let palette = coordinator.homeViewModel.uiState.activePalette
        let state = coordinator.settingsViewModel.uiState

        ZStack {
            palette.background.swiftUIColor.ignoresSafeArea()

            VStack(spacing: 0) {
                headerBar(palette: palette)

                ScrollView {
                    VStack(spacing: 12) {
                        settingToggleRow(
                            title: "Haptic feedback",
                            summary: "Vibrate on taps and timer events",
                            isOn: Binding(
                                get: { state.hapticsEnabled },
                                set: { coordinator.settingsViewModel.onHapticsChanged(enabled: $0) }
                            ),
                            palette: palette,
                            toggleId: "settingsHapticsToggle"
                        )

                        settingToggleRow(
                            title: "Completion chime",
                            summary: "Play a sound when a focus session ends",
                            isOn: Binding(
                                get: { state.chimeEnabled },
                                set: { coordinator.settingsViewModel.onChimeChanged(enabled: $0) }
                            ),
                            palette: palette,
                            toggleId: "settingsChimeToggle"
                        )

                        settingToggleRow(
                            title: "Sound during breaks",
                            summary: "Play a separate mix while you rest",
                            isOn: Binding(
                                get: { state.breakSoundEnabled },
                                set: { coordinator.settingsViewModel.onBreakSoundChanged(enabled: $0) }
                            ),
                            palette: palette,
                            toggleId: "settingsBreakSoundToggle"
                        )

                        settingToggleRow(
                            title: "Ambient effects",
                            summary: "Animated particles behind the timer",
                            isOn: Binding(
                                get: { state.effectsEnabled },
                                set: { coordinator.settingsViewModel.onEffectsChanged(enabled: $0) }
                            ),
                            palette: palette,
                            toggleId: "settingsEffectsToggle"
                        )

                        Button {
                            coordinator.route = .about
                        } label: {
                            HStack {
                                Image(systemName: "info.circle.fill")
                                    .foregroundStyle(palette.secondary.swiftUIColor)
                                Text("About & Credits")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(Color.white)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.caption)
                                    .foregroundStyle(Color.white.opacity(0.65))
                            }
                            .padding(16)
                            .background(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(palette.surface.swiftUIColor)
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("openAboutButton")
                    }
                    .padding(18)
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("settingsScreen")
    }

    private func headerBar(palette: AmbioPalette) -> some View {
        HStack(spacing: 12) {
            Button {
                coordinator.route = .home
            } label: {
                Image(systemName: "chevron.left")
                    .font(.headline)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(palette.surface.swiftUIColor))
                    .foregroundStyle(Color.white)
            }
            .accessibilityIdentifier("settingsBackButton")
            .accessibilityLabel("Back")

            Text("Settings")
                .font(.title2.weight(.bold))
                .foregroundStyle(Color.white)
                .accessibilityIdentifier("settingsTitleLabel")

            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private func settingToggleRow(
        title: String,
        summary: String,
        isOn: Binding<Bool>,
        palette: AmbioPalette,
        toggleId: String
    ) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.white)
                Text(summary)
                    .font(.caption)
                    .foregroundStyle(Color.white.opacity(0.7))
            }
            Spacer()
            Toggle("", isOn: isOn)
                .labelsHidden()
                .tint(palette.primary.swiftUIColor)
                .accessibilityIdentifier(toggleId)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(palette.surface.swiftUIColor)
        )
    }
}
