// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import AmbioCore

/// Timer / Ambient segmented mode toggle matching upstream `ModeToggle.kt`.
public struct ModeToggleView: View {
    public let selectedMode: AppMode
    public let palette: AmbioPalette
    public let onSelect: (AppMode) -> Void

    public init(selectedMode: AppMode, palette: AmbioPalette, onSelect: @escaping (AppMode) -> Void) {
        self.selectedMode = selectedMode
        self.palette = palette
        self.onSelect = onSelect
    }

    public var body: some View {
        HStack(spacing: 6) {
            ForEach(AppMode.allCases, id: \.self) { mode in
                let isSelected = mode == selectedMode
                Button {
                    onSelect(mode)
                } label: {
                    Text(mode == .timer ? "Timer" : "Ambient")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(isSelected ? palette.primary.swiftUIColor : Color.clear)
                        )
                        .foregroundStyle(isSelected ? palette.onPrimary.swiftUIColor : Color.white.opacity(0.8))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier(mode == .timer ? "modeTimerButton" : "modeAmbientButton")
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(4)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(palette.surface.swiftUIColor.opacity(0.8))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(palette.surfaceVariant.swiftUIColor, lineWidth: 1)
                )
        )
    }
}

/// Preset chips + custom focus/break steppers + session plan edit button.
public struct TimerPresetSelectorView: View {
    public let selectedPreset: TimerPreset
    public let customMinutes: Int
    public let breakMinutes: Int
    public let sessionPlan: SessionPlan
    public let palette: AmbioPalette
    public let onPresetSelected: (TimerPreset) -> Void
    public let onCustomMinutesChange: (Int) -> Void
    public let onBreakMinutesChange: (Int) -> Void
    public let onEditPlan: () -> Void

    public var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 8) {
                ForEach(TimerPreset.allCases, id: \.self) { preset in
                    let selected = preset == selectedPreset
                    Button {
                        onPresetSelected(preset)
                    } label: {
                        Text(preset.title)
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .frame(maxWidth: .infinity)
                            .background(
                                Capsule()
                                    .fill(selected ? palette.primary.swiftUIColor : palette.surface.swiftUIColor.opacity(0.75))
                            )
                            .foregroundStyle(selected ? palette.onPrimary.swiftUIColor : Color.white.opacity(0.85))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("preset_\(preset.rawValue)")
                }
            }

            if selectedPreset == .custom {
                VStack(spacing: 10) {
                    durationStepper(
                        title: "Focus Duration",
                        value: customMinutes,
                        range: 1...120,
                        minusId: "customFocusMinus",
                        plusId: "customFocusPlus",
                        onChange: onCustomMinutesChange
                    )
                    durationStepper(
                        title: "Break Duration",
                        value: breakMinutes,
                        range: 1...30,
                        minusId: "breakMinus",
                        plusId: "breakPlus",
                        onChange: onBreakMinutesChange
                    )
                }
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(palette.surface.swiftUIColor.opacity(0.65))
                )
            } else if selectedPreset == .plan {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(planSummaryText)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(Color.white)
                        Text(sessionPlan.repeatPlan ? "Loops continuously" : "Runs once")
                            .font(.caption)
                            .foregroundStyle(Color.white.opacity(0.7))
                    }
                    Spacer()
                    Button("Edit") {
                        onEditPlan()
                    }
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(palette.primary.swiftUIColor))
                    .foregroundStyle(palette.onPrimary.swiftUIColor)
                    .accessibilityIdentifier("editPlanButton")
                }
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(palette.surface.swiftUIColor.opacity(0.65))
                )
            }
        }
    }

    private var planSummaryText: String {
        let focusSteps = sessionPlan.steps.filter(\.isFocus).count
        let total = sessionPlan.totalMinutes
        return "\(sessionPlan.steps.count) steps · \(focusSteps) focus · \(total) min"
    }

    private func durationStepper(
        title: String,
        value: Int,
        range: ClosedRange<Int>,
        minusId: String,
        plusId: String,
        onChange: @escaping (Int) -> Void
    ) -> some View {
        HStack {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(Color.white.opacity(0.9))
            Spacer()
            HStack(spacing: 14) {
                Button {
                    onChange(max(range.lowerBound, value - 1))
                } label: {
                    Image(systemName: "minus.circle.fill")
                        .font(.title3)
                        .foregroundStyle(palette.secondary.swiftUIColor)
                }
                .accessibilityIdentifier(minusId)

                Text("\(value) min")
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                    .frame(minWidth: 58)
                    .foregroundStyle(Color.white)

                Button {
                    onChange(min(range.upperBound, value + 1))
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.title3)
                        .foregroundStyle(palette.secondary.swiftUIColor)
                }
                .accessibilityIdentifier(plusId)
            }
        }
    }
}

/// Ambient mode sleep timer selector matching upstream `SleepTimerSelector.kt`.
public struct SleepTimerSelectorView: View {
    public static let options = [0, 15, 30, 45, 60, 90]

    public let sleepMinutes: Int
    public let palette: AmbioPalette
    public let onSelect: (Int) -> Void

    public var body: some View {
        VStack(spacing: 8) {
            Text("Stop after")
                .font(.caption.weight(.medium))
                .foregroundStyle(Color.white.opacity(0.7))

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 68), spacing: 8)], spacing: 8) {
                ForEach(Self.options, id: \.self) { minutes in
                    let selected = sleepMinutes == minutes
                    Button {
                        onSelect(minutes)
                    } label: {
                        HStack(spacing: 4) {
                            if selected {
                                Image(systemName: "checkmark")
                                    .font(.caption2.weight(.bold))
                            }
                            Text(minutes == 0 ? "Off" : "\(minutes) min")
                                .font(.caption.weight(.semibold))
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity)
                        .background(
                            Capsule()
                                .fill(selected ? palette.secondary.swiftUIColor : palette.surface.swiftUIColor.opacity(0.75))
                        )
                        .foregroundStyle(selected ? palette.onPrimary.swiftUIColor : Color.white.opacity(0.85))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("sleepOption_\(minutes)")
                }
            }
        }
    }
}

/// Bottom mix summary pill matching upstream `CurrentSoundBar.kt`.
public struct CurrentSoundBarView: View {
    public let activeMix: [ActiveSound]
    public let palette: AmbioPalette
    public let showChangeButton: Bool
    public let mixTitle: String
    public let onChangeClick: () -> Void

    public var body: some View {
        HStack(spacing: 12) {
            HStack(spacing: 8) {
                if activeMix.count == 1, let single = activeMix.first {
                    Image(systemName: single.sound.symbolName)
                        .font(.subheadline)
                        .foregroundStyle(palette.secondary.swiftUIColor)
                } else {
                    Image(systemName: "waveform")
                        .font(.subheadline)
                        .foregroundStyle(palette.secondary.swiftUIColor)
                }

                Text(mixTitle)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.white)
                    .lineLimit(1)
                    .accessibilityIdentifier("currentMixTitle")
            }

            Spacer()

            if showChangeButton {
                Button("Change") {
                    onChangeClick()
                }
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(Capsule().fill(palette.primary.swiftUIColor))
                .foregroundStyle(palette.onPrimary.swiftUIColor)
                .accessibilityIdentifier("openSoundPickerButton")
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(palette.surface.swiftUIColor.opacity(0.82))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(palette.surfaceVariant.swiftUIColor, lineWidth: 1)
                )
        )
    }
}
