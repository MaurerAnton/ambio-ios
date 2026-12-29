// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import AmbioCore

/// 12-sound ambient soundscape mixer picker matching upstream `SoundPickerContent.kt` + `SoundCard.kt` + `VolumeSlider.kt`.
public struct SoundPickerView: View {
    public let sounds: [Sound]
    public let activeMix: [ActiveSound]
    public let palette: AmbioPalette
    public let pickerSlot: MixSlot
    public let showSlotSwitch: Bool
    public let columns: Int
    public let onToggleSound: (Sound) -> Void
    public let onLevelChange: (String, Float) -> Void
    public let onLevelChangeFinished: (String) -> Void
    public let onSlotChange: (MixSlot) -> Void
    public let onApplyPreset: (SavedMix) -> Void
    public let presets: [SavedMix]
    public let onClose: (() -> Void)?

    public init(
        sounds: [Sound],
        activeMix: [ActiveSound],
        palette: AmbioPalette,
        pickerSlot: MixSlot,
        showSlotSwitch: Bool,
        columns: Int = 3,
        presets: [SavedMix] = [],
        onToggleSound: @escaping (Sound) -> Void,
        onLevelChange: @escaping (String, Float) -> Void,
        onLevelChangeFinished: @escaping (String) -> Void,
        onSlotChange: @escaping (MixSlot) -> Void,
        onApplyPreset: @escaping (SavedMix) -> Void,
        onClose: (() -> Void)? = nil
    ) {
        self.sounds = sounds
        self.activeMix = activeMix
        self.palette = palette
        self.pickerSlot = pickerSlot
        self.showSlotSwitch = showSlotSwitch
        self.columns = columns
        self.presets = presets
        self.onToggleSound = onToggleSound
        self.onLevelChange = onLevelChange
        self.onLevelChangeFinished = onLevelChangeFinished
        self.onSlotChange = onSlotChange
        self.onApplyPreset = onApplyPreset
        self.onClose = onClose
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("Select Sound")
                        .font(.title2.weight(.bold))
                        .foregroundStyle(Color.white)
                        .accessibilityIdentifier("soundPickerTitle")
                    Spacer()
                    if let onClose {
                        Button("Done") {
                            onClose()
                        }
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(Capsule().fill(palette.primary.swiftUIColor))
                        .foregroundStyle(palette.onPrimary.swiftUIColor)
                        .accessibilityIdentifier("closeSoundPickerButton")
                    }
                }

                if showSlotSwitch {
                    HStack(spacing: 8) {
                        slotButton(slot: .focus, title: "Focus")
                        slotButton(slot: .break, title: "Break")
                    }
                }

                // Active mix level sliders
                if !activeMix.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("Active Mix")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Color.white.opacity(0.9))
                            Spacer()
                            Text("\(activeMix.count) / \(MixCodec.maxActiveSounds)")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(palette.secondary.swiftUIColor)
                                .accessibilityIdentifier("mixCountLabel")
                        }

                        ForEach(activeMix, id: \.sound.id) { active in
                            activeTrackSlider(active)
                        }
                    }
                    .padding(14)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(palette.surface.swiftUIColor.opacity(0.78))
                    )
                }

                // 12-sound grid
                LazyVGrid(
                    columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: columns),
                    spacing: 10
                ) {
                    ForEach(sounds) { sound in
                        let isActive = activeMix.contains { $0.sound.id == sound.id }
                        soundCard(sound: sound, isActive: isActive)
                    }
                }

                // Quick-apply saved soundscape presets section
                if !presets.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Soundscape Presets")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.white.opacity(0.9))

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(presets) { preset in
                                    Button {
                                        onApplyPreset(preset)
                                    } label: {
                                        HStack(spacing: 6) {
                                            Image(systemName: "sparkles")
                                                .font(.caption)
                                            Text(preset.name)
                                                .font(.caption.weight(.semibold))
                                        }
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 8)
                                        .background(Capsule().fill(palette.surfaceVariant.swiftUIColor))
                                        .foregroundStyle(Color.white)
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityIdentifier("applyPreset_\(preset.name)")
                                }
                            }
                        }
                    }
                }
            }
            .padding(20)
        }
        .accessibilityIdentifier("soundPickerView")
    }

    private func slotButton(slot: MixSlot, title: String) -> some View {
        let selected = pickerSlot == slot
        return Button {
            onSlotChange(slot)
        } label: {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(selected ? palette.primary.swiftUIColor : palette.surface.swiftUIColor.opacity(0.65))
                )
                .foregroundStyle(selected ? palette.onPrimary.swiftUIColor : Color.white.opacity(0.85))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(slot == .focus ? "pickerSlotFocus" : "pickerSlotBreak")
    }

    private func activeTrackSlider(_ active: ActiveSound) -> some View {
        VStack(spacing: 4) {
            HStack {
                Image(systemName: active.sound.symbolName)
                    .font(.caption)
                    .foregroundStyle(active.sound.theme.primaryColor.swiftUIColor)
                Text(active.sound.name)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Color.white)
                Spacer()
                Text("\(Int(round(active.level * 100)))%")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(Color.white.opacity(0.8))
                    .accessibilityIdentifier("mixLevelValue_\(active.sound.id)")
                Button {
                    onToggleSound(active.sound)
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Color.white.opacity(0.65))
                }
                .disabled(activeMix.count <= 1)
                .opacity(activeMix.count <= 1 ? 0.35 : 1.0)
                .accessibilityIdentifier("removeSound_\(active.sound.id)")
                .accessibilityLabel("Remove \(active.sound.name) from the mix")
            }

            Slider(
                value: Binding(
                    get: { Double(active.level) },
                    set: { onLevelChange(active.sound.id, Float($0)) }
                ),
                in: 0...1,
                onEditingChanged: { editing in
                    if !editing {
                        onLevelChangeFinished(active.sound.id)
                    }
                }
            )
            .tint(palette.primary.swiftUIColor)
            .accessibilityIdentifier("mixLevelSlider_\(active.sound.id)")
        }
    }

    private func soundCard(sound: Sound, isActive: Bool) -> some View {
        let accent = sound.theme.primaryColor.swiftUIColor
        return Button {
            onToggleSound(sound)
        } label: {
            VStack(spacing: 8) {
                Image(systemName: sound.symbolName)
                    .font(.title2)
                    .foregroundStyle(isActive ? Color.white : accent)
                Text(sound.name)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(isActive ? Color.white : Color.white.opacity(0.85))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .padding(.horizontal, 8)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(isActive ? accent.opacity(0.85) : palette.surface.swiftUIColor.opacity(0.75))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(isActive ? Color.white.opacity(0.8) : palette.surfaceVariant.swiftUIColor, lineWidth: isActive ? 2 : 1)
                    )
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("soundCard_\(sound.id)")
        .accessibilityAddTraits(isActive ? .isSelected : [])
    }
}

/// Session plan editor matching upstream `PlanEditor.kt`.
public struct PlanEditorView: View {
    public let draft: SessionPlan
    public let palette: AmbioPalette
    public let onRowChoice: (Int, PlanRowChoice) -> Void
    public let onStepMinutes: (Int, Int) -> Void
    public let onAddStep: () -> Void
    public let onSave: () -> Void
    public let onDismiss: () -> Void

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Session Plan")
                    .font(.title2.weight(.bold))
                    .foregroundStyle(Color.white)
                Spacer()
                Button("Close") {
                    onDismiss()
                }
                .foregroundStyle(Color.white.opacity(0.75))
                .accessibilityIdentifier("closePlanEditorButton")
            }

            ScrollView {
                VStack(spacing: 10) {
                    ForEach(Array(draft.steps.enumerated()), id: \.offset) { index, step in
                        stepRow(index: index, step: step)
                    }
                    terminatorRow(index: draft.steps.count)
                }
            }

            if !draft.isValid {
                Text("Add at least one focus step")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Color.red)
                    .accessibilityIdentifier("planValidationWarning")
            }

            HStack {
                Button("Add step") {
                    onAddStep()
                }
                .disabled(draft.steps.count >= SessionPlan.maxSteps)
                .foregroundStyle(Color.white.opacity(draft.steps.count >= SessionPlan.maxSteps ? 0.4 : 0.9))
                .accessibilityIdentifier("planAddStepButton")

                Spacer()

                Button("Done") {
                    onSave()
                }
                .disabled(!draft.isValid)
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
                .background(Capsule().fill(palette.primary.swiftUIColor.opacity(draft.isValid ? 1.0 : 0.4)))
                .foregroundStyle(palette.onPrimary.swiftUIColor)
                .accessibilityIdentifier("planDoneButton")
            }
        }
        .padding(20)
        .background(palette.background.swiftUIColor.ignoresSafeArea())
    }

    private func stepRow(index: Int, step: PlanStep) -> some View {
        let isFocus = step.isFocus
        return HStack(spacing: 10) {
            Text("\(index + 1)")
                .font(.caption.weight(.bold))
                .frame(width: 22)
                .foregroundStyle(Color.white.opacity(0.7))

            Menu {
                ForEach(PlanRowChoice.allCases, id: \.self) { choice in
                    Button(choice.label) {
                        onRowChoice(index, choice)
                    }
                }
            } label: {
                HStack {
                    Text(isFocus ? "Focus" : "Break")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.white)
                    Spacer()
                    Image(systemName: "chevron.down")
                        .font(.caption)
                        .foregroundStyle(Color.white.opacity(0.7))
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(palette.surfaceVariant.swiftUIColor)
                )
            }
            .accessibilityIdentifier("planRowMenu_\(index)")

            HStack(spacing: 8) {
                Button {
                    onStepMinutes(index, max(PlanStep.minMinutes, step.minutes - 5))
                } label: {
                    Image(systemName: "minus.circle.fill")
                        .foregroundStyle(palette.secondary.swiftUIColor)
                }
                .accessibilityIdentifier("planStepMinus_\(index)")

                Text("\(step.minutes)m")
                    .font(.caption.weight(.bold).monospacedDigit())
                    .frame(minWidth: 34)
                    .foregroundStyle(Color.white)
                    .accessibilityIdentifier("planStepMinutes_\(index)")

                Button {
                    onStepMinutes(index, min(step.maxMinutes, step.minutes + 5))
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .foregroundStyle(palette.secondary.swiftUIColor)
                }
                .accessibilityIdentifier("planStepPlus_\(index)")
            }
        }
    }

    private func terminatorRow(index: Int) -> some View {
        HStack(spacing: 10) {
            Text("\(index + 1)")
                .font(.caption.weight(.bold))
                .frame(width: 22)
                .foregroundStyle(Color.white.opacity(0.7))

            Menu {
                ForEach(PlanRowChoice.allCases, id: \.self) { choice in
                    Button(choice.label) {
                        onRowChoice(index, choice)
                    }
                }
            } label: {
                HStack {
                    Text(draft.repeatPlan ? "Loop from here" : "End here")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(palette.secondary.swiftUIColor)
                    Spacer()
                    Image(systemName: "chevron.down")
                        .font(.caption)
                        .foregroundStyle(Color.white.opacity(0.7))
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(palette.surface.swiftUIColor)
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(palette.secondary.swiftUIColor.opacity(0.5), lineWidth: 1)
                        )
                )
            }
            .accessibilityIdentifier("planTerminatorMenu")
        }
    }
}
