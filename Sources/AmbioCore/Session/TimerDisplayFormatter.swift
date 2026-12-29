// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// Formatter, parser, and accessibility description generator for Ambio timer & session UI.
public enum TimerDisplayFormatter {
    /// Formats milliseconds into `MM:SS` (ceiling to next second so `00:01` never displays `00:00` early).
    public static func formatClock(remainingMs: Int64) -> String {
        let totalSeconds = max(0, Int((remainingMs + 999) / 1000))
        let minutes = totalSeconds / 60
        let seconds = totalSeconds % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }

    /// Formats milliseconds into `HH:MM:SS` if >= 1 hour, otherwise `MM:SS`.
    public static func formatLongClock(remainingMs: Int64) -> String {
        let totalSeconds = max(0, Int((remainingMs + 999) / 1000))
        let hours = totalSeconds / 3600
        let minutes = (totalSeconds % 3600) / 60
        let seconds = totalSeconds % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        }
        return String(format: "%02d:%02d", minutes, seconds)
    }

    /// Formats idle duration in minutes as `MM:00`.
    public static func formatIdleMinutes(_ minutes: Int) -> String {
        String(format: "%02d:00", max(0, minutes))
    }

    /// Returns a concise human-readable summary for a `SessionPlan`, e.g. `"F25 → B5 → F50 (loop)"`.
    public static func formatPlanSummary(_ plan: SessionPlan) -> String {
        let stepsText = plan.steps.map { step -> String in
            switch step {
            case let .focus(minutes): return "F\(minutes)"
            case let .break(minutes): return "B\(minutes)"
            }
        }.joined(separator: " → ")
        return plan.repeatPlan ? "\(stepsText) (loop)" : stepsText
    }

    /// Returns an accessibility announcement string describing the current timer state.
    public static func accessibilityStatus(
        timerState: TimerState,
        mode: AppMode,
        isPlaying: Bool
    ) -> String {
        switch timerState {
        case .idle:
            return mode == .ambient ? "Ambient mode ready" : "Timer ready"
        case let .running(remainingMs, _, isBreak):
            let label = isBreak ? "Break" : "Focus"
            return "\(label) running, \(formatLongClock(remainingMs: remainingMs)) remaining"
        case let .paused(remainingMs, _):
            return "Timer paused at \(formatLongClock(remainingMs: remainingMs))"
        case let .completed(wasBreak):
            return wasBreak ? "Break completed" : "Focus session completed"
        }
    }
}
