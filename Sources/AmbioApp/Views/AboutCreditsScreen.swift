// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import AmbioCore

/// About, Sound Credits, and License view acknowledging upstream Ambio & CC0 sound assets.
public struct AboutCreditsScreen: View {
    @ObservedObject public var coordinator: AmbioCoordinator

    public init(coordinator: AmbioCoordinator) {
        self.coordinator = coordinator
    }

    public var body: some View {
        let palette = coordinator.homeViewModel.uiState.activePalette

        ZStack {
            palette.background.swiftUIColor.ignoresSafeArea()

            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    Button {
                        coordinator.route = .settings
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.headline)
                            .frame(width: 40, height: 40)
                            .background(Circle().fill(palette.surface.swiftUIColor))
                            .foregroundStyle(Color.white)
                    }
                    .accessibilityIdentifier("aboutBackButton")
                    .accessibilityLabel("Back")

                    Text("About & Credits")
                        .font(.title2.weight(.bold))
                        .foregroundStyle(Color.white)
                        .accessibilityIdentifier("aboutTitleLabel")

                    Spacer()
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)

                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Ambio")
                                .font(.title.weight(.bold))
                                .foregroundStyle(Color.white)
                            Text("Blend up to three ambient sounds into a focus soundscape you build yourself.")
                                .font(.subheadline)
                                .foregroundStyle(Color.white.opacity(0.8))
                        }
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 16).fill(palette.surface.swiftUIColor))

                        creditCard(
                            title: "Original Android Project",
                            body: "Ambio for Android by JBGSoft - Jaime Barreto (https://github.com/jaimebg/Ambio), licensed under the MIT License. Copyright (c) 2026 JBGSoft.",
                            palette: palette
                        )

                        creditCard(
                            title: "iOS Port License",
                            body: "This native iOS port is licensed under GNU AGPL v3.0 only (AGPL-3.0-only). All upstream MIT copyright notices are preserved.",
                            palette: palette
                        )

                        creditCard(
                            title: "Sound Asset Attribution (CC0 1.0 / Public Domain)",
                            body: """
                            • Stream (Freesound #220528, turbostream, CC0 1.0)
                            • Crickets (Freesound #425425, AnthonyRamirez, CC0 1.0)
                            • Wind (Freesound #521736, Fission9, CC0 1.0)
                            • Birds (Freesound #234315, nick121087, CC0 1.0)
                            • Café (Freesound #625112, sonically_sound, CC0 1.0)
                            • White Noise & Brown Noise (synthesised, public domain)
                            • Success Chime (synthesised, public domain)
                            • Rain, Fireplace, Forest, Ocean, Cave, Timer Chime (CC0 / public domain)
                            """,
                            palette: palette
                        )

                        creditCard(
                            title: "Offline-First Privacy",
                            body: "All 14 ambient loops and chimes are bundled locally. No internet connection, accounts, ads, or tracking are used.",
                            palette: palette
                        )
                    }
                    .padding(18)
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("aboutScreen")
    }

    private func creditCard(title: String, body: String, palette: AmbioPalette) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.headline)
                .foregroundStyle(palette.secondary.swiftUIColor)
            Text(body)
                .font(.caption)
                .foregroundStyle(Color.white.opacity(0.85))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16).fill(palette.surface.swiftUIColor))
    }
}
