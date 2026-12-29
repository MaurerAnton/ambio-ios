// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import AmbioCore

/// Circular countdown progress dial matching upstream `TimerDisplay.kt` + `CircularProgress.kt`.
public struct TimerDialView: View {
    public let timerState: TimerState
    public let mode: AppMode
    public let isPlaying: Bool
    public let selectedMinutes: Int
    public let stepLabel: String?
    public let palette: AmbioPalette
    public let size: CGFloat

    public init(
        timerState: TimerState,
        mode: AppMode,
        isPlaying: Bool,
        selectedMinutes: Int,
        stepLabel: String?,
        palette: AmbioPalette,
        size: CGFloat = 280
    ) {
        self.timerState = timerState
        self.mode = mode
        self.isPlaying = isPlaying
        self.selectedMinutes = selectedMinutes
        self.stepLabel = stepLabel
        self.palette = palette
        self.size = size
    }

    public var body: some View {
        ZStack {
            Circle()
                .fill(palette.surface.swiftUIColor.opacity(0.65))
                .frame(width: size, height: size)

            Circle()
                .stroke(palette.surfaceVariant.swiftUIColor.opacity(0.85), lineWidth: 10)
                .frame(width: size - 12, height: size - 12)

            if case .idle = timerState {
                if mode == .timer {
                    Circle()
                        .trim(from: 0, to: 1)
                        .stroke(
                            palette.primary.swiftUIColor.opacity(0.55),
                            style: StrokeStyle(lineWidth: 10, lineCap: .round)
                        )
                        .frame(width: size - 12, height: size - 12)
                        .rotationEffect(.degrees(-90))
                }
            } else {
                Circle()
                    .trim(from: 0, to: max(0.001, CGFloat(timerState.progress)))
                    .stroke(
                        AngularGradient(
                            colors: [palette.primary.swiftUIColor, palette.secondary.swiftUIColor],
                            center: .center
                        ),
                        style: StrokeStyle(lineWidth: 10, lineCap: .round)
                    )
                    .frame(width: size - 12, height: size - 12)
                    .rotationEffect(.degrees(-90))
                    .animation(.linear(duration: 0.25), value: timerState.progress)
            }

            VStack(spacing: 6) {
                if let stepLabel {
                    Text(stepLabel)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(palette.secondary.swiftUIColor)
                        .accessibilityIdentifier("timerStepLabel")
                }

                Text(primaryTimeText)
                    .font(.system(size: size * 0.23, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(Color.white)
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                    .accessibilityIdentifier("timerValueLabel")

                Text(statusCaption)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Color.white.opacity(0.75))
                    .accessibilityIdentifier("timerStatusLabel")
            }
            .padding(16)
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("timerDial")
    }

    public var primaryTimeText: String {
        switch timerState {
        case .idle:
            if mode == .ambient {
                return "∞"
            }
            return TimerDisplayFormatter.formatIdleMinutes(selectedMinutes)
        case let .running(remainingMs, _, _):
            return TimerDisplayFormatter.formatLongClock(remainingMs: remainingMs)
        case let .paused(remainingMs, _):
            return TimerDisplayFormatter.formatLongClock(remainingMs: remainingMs)
        case .completed:
            return "00:00"
        }
    }

    public var statusCaption: String {
        switch timerState {
        case .idle:
            return mode == .ambient ? "Ambient Mode" : "Ready"
        case let .running(_, _, isBreak):
            return isBreak ? "Break Time" : "Focus"
        case .paused:
            return "Paused"
        case let .completed(wasBreak):
            return wasBreak ? "Break Over!" : "Completed!"
        }
    }
}
