// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import AmbioCore

/// Saved Soundscape Mixes Library: create, rename, apply, delete, and restore presets.
public struct MixesLibraryView: View {
    @ObservedObject public var coordinator: AmbioCoordinator
    @State private var showSaveSheet = false
    @State private var newMixName = ""
    @State private var renameTarget: SavedMix?
    @State private var renameText = ""

    public init(coordinator: AmbioCoordinator) {
        self.coordinator = coordinator
    }

    public var body: some View {
        let palette = coordinator.homeViewModel.uiState.activePalette
        let presets = coordinator.mixesViewModel.uiState.presets

        ZStack {
            palette.background.swiftUIColor.ignoresSafeArea()

            VStack(spacing: 0) {
                headerBar(palette: palette, title: "Soundscape Mixes")

                ScrollView {
                    VStack(spacing: 14) {
                        // Save Current Mix card
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Current Focus Mix")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(Color.white)
                                Text(coordinator.homeViewModel.uiState.focusMix.map(\.sound.name).joined(separator: " + "))
                                    .font(.caption)
                                    .foregroundStyle(Color.white.opacity(0.75))
                            }
                            Spacer()
                            Button("Save Current") {
                                newMixName = ""
                                showSaveSheet = true
                            }
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                            .background(Capsule().fill(palette.primary.swiftUIColor))
                            .foregroundStyle(palette.onPrimary.swiftUIColor)
                            .accessibilityIdentifier("saveCurrentMixButton")
                        }
                        .padding(16)
                        .background(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(palette.surface.swiftUIColor)
                        )

                        ForEach(presets) { preset in
                            presetRow(preset: preset, palette: palette)
                        }
                    }
                    .padding(18)
                }
            }
        }
        .sheet(isPresented: $showSaveSheet) {
            saveSheet(palette: palette)
        }
        .alert("Rename Mix", isPresented: Binding(
            get: { renameTarget != nil },
            set: { if !$0 { renameTarget = nil } }
        )) {
            TextField("Mix name", text: $renameText)
                .accessibilityIdentifier("renameMixTextField")
            Button("Save") {
                if let target = renameTarget {
                    coordinator.mixesViewModel.renameMix(id: target.id, newName: renameText)
                }
                renameTarget = nil
            }
            Button("Cancel", role: .cancel) {
                renameTarget = nil
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("mixesLibraryScreen")
    }

    private func headerBar(palette: AmbioPalette, title: String) -> some View {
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
            .accessibilityIdentifier("mixesBackButton")
            .accessibilityLabel("Back")

            Text(title)
                .font(.title2.weight(.bold))
                .foregroundStyle(Color.white)
                .accessibilityIdentifier("mixesTitleLabel")

            Spacer()

            Button {
                coordinator.mixesViewModel.restoreBuiltIns()
            } label: {
                Text("Reset Built-ins")
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(palette.surfaceVariant.swiftUIColor))
                    .foregroundStyle(Color.white.opacity(0.85))
            }
            .accessibilityIdentifier("restoreBuiltInsButton")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private func presetRow(preset: SavedMix, palette: AmbioPalette) -> some View {
        let activeSounds = preset.decodedSounds()
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(preset.name)
                            .font(.headline)
                            .foregroundStyle(Color.white)
                        if preset.isBuiltIn {
                            Text("BUILT-IN")
                                .font(.system(size: 9, weight: .bold))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(palette.secondary.swiftUIColor.opacity(0.3)))
                                .foregroundStyle(palette.secondary.swiftUIColor)
                        }
                    }
                    Text(activeSounds.map { "\($0.sound.name) \(Int($0.level * 100))%" }.joined(separator: " · "))
                        .font(.caption)
                        .foregroundStyle(Color.white.opacity(0.75))
                }
                Spacer()
            }

            HStack(spacing: 10) {
                Button("Load Mix") {
                    coordinator.applyPreset(preset)
                }
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(Capsule().fill(palette.primary.swiftUIColor))
                .foregroundStyle(palette.onPrimary.swiftUIColor)
                .accessibilityIdentifier("loadPreset_\(preset.name)")

                if !preset.isBuiltIn {
                    Button("Rename") {
                        renameTarget = preset
                        renameText = preset.name
                    }
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(palette.surfaceVariant.swiftUIColor))
                    .foregroundStyle(Color.white)
                    .accessibilityIdentifier("renamePreset_\(preset.name)")

                    Button(role: .destructive) {
                        coordinator.mixesViewModel.deleteMix(id: preset.id)
                    } label: {
                        Image(systemName: "trash")
                            .padding(8)
                            .background(Circle().fill(Color.red.opacity(0.2)))
                            .foregroundStyle(Color.red)
                    }
                    .accessibilityIdentifier("deletePreset_\(preset.name)")
                }

                Spacer()
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(palette.surface.swiftUIColor)
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(palette.surfaceVariant.swiftUIColor, lineWidth: 1)
                )
        )
        .accessibilityIdentifier("presetRow_\(preset.name)")
    }

    private func saveSheet(palette: AmbioPalette) -> some View {
        NavigationStack {
            VStack(spacing: 16) {
                TextField("Mix name (e.g. Evening Rain)", text: $newMixName)
                    .textFieldStyle(.roundedBorder)
                    .padding(.horizontal, 20)
                    .padding(.top, 16)
                    .accessibilityIdentifier("newMixNameTextField")

                Button("Save Preset") {
                    coordinator.mixesViewModel.saveMix(
                        name: newMixName.isEmpty ? "My Mix" : newMixName,
                        encodedMix: coordinator.homeViewModel.encodeCurrentFocusMix()
                    )
                    showSaveSheet = false
                }
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(RoundedRectangle(cornerRadius: 12).fill(palette.primary.swiftUIColor))
                .foregroundStyle(palette.onPrimary.swiftUIColor)
                .padding(.horizontal, 20)
                .accessibilityIdentifier("confirmSaveMixButton")

                Text("Saved Mix: \(coordinator.homeViewModel.encodeCurrentFocusMix())")
                    .font(.caption)
                    .foregroundStyle(Color.white.opacity(0.75))

                Spacer()
            }
            .ignoresSafeArea(.keyboard, edges: .bottom)
            .background(palette.background.swiftUIColor.ignoresSafeArea())
            .navigationTitle("Save Soundscape Mix")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}
