// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// Computes equal-power multi-track mixing coefficients and smooth fade gain trajectories.
/// Mirrors upstream `MixPlayer.kt` bus attenuation (`1 / sqrt(N)`), per-track fades (1500 ms in / 600 ms out),
/// master fades (8000 ms in / 3000 ms out), and interruption ducking (`0.2x`).
public struct MixGainCalculator: Equatable, Sendable {
    public static let maxTracks: Int = MixCodec.maxActiveSounds
    public static let duckingMultiplier: Float = 0.2

    /// Equal-power bus attenuation across N live tracks: 1.0 for 1, 0.707 for 2, 0.577 for 3.
    public static func equalPowerBusGain(trackCount: Int) -> Float {
        guard trackCount > 0 else { return 1.0 }
        return Float(1.0 / sqrt(Double(trackCount)))
    }

    /// Combined effective gain for a single track across all stages.
    public static func effectiveTrackGain(
        trackLevel: Float,
        trackRamp: Float,
        busGain: Float,
        masterGain: Float,
        masterVolume: Float,
        duckMultiplier: Float = 1.0
    ) -> Float {
        let raw = trackLevel * trackRamp * busGain * masterGain * masterVolume * duckMultiplier
        return max(0.0, min(1.0, raw))
    }

    /// Linearly advances a normalized ramp toward target for a frame delta.
    public static func stepRamp(
        current: Float,
        target: Float,
        durationMs: Double,
        deltaMs: Double
    ) -> Float {
        guard durationMs > 0 else { return target }
        let delta = Float(deltaMs / durationMs)
        if target > current {
            return min(target, current + delta)
        } else if target < current {
            return max(target, current - delta)
        }
        return current
    }

    /// Verifies sum-of-squares power budget across N active tracks never clips when equal-power
    /// attenuated and each track is at full level.
    public static func totalPowerEnergy(trackLevels: [Float]) -> Float {
        guard !trackLevels.isEmpty else { return 0 }
        let bus = equalPowerBusGain(trackCount: trackLevels.count)
        let sumSquares = trackLevels.reduce(0.0) { acc, lvl in
            let g = max(0.0, min(1.0, lvl)) * bus
            return acc + g * g
        }
        return sumSquares
    }
}

/// Tracks live crossfade transition state when switching from one soundscape mix to another
/// (for example FOCUS to BREAK preset switching or applying a saved soundscape preset).
public struct MixCrossfadeState: Equatable, Sendable {
    public var fromSoundIds: [String]
    public var toSoundIds: [String]
    public var progress: Float
    public var durationMs: Double

    public init(
        fromSoundIds: [String],
        toSoundIds: [String],
        progress: Float = 0,
        durationMs: Double = AmbientAudioEngine.fadeInDurationMs
    ) {
        self.fromSoundIds = fromSoundIds
        self.toSoundIds = toSoundIds
        self.progress = max(0.0, min(1.0, progress))
        self.durationMs = max(1.0, durationMs)
    }

    public var isComplete: Bool {
        progress >= 1.0
    }

    /// Advances crossfade progress by `deltaMs`, returning updated state.
    public mutating func advance(byMs deltaMs: Double) {
        let clamped = max(0.0, deltaMs)
        progress = min(1.0, progress + Float(clamped / durationMs))
    }

    /// Gain multiplier for tracks leaving the mix (linear fade out to 0).
    public var outgoingGain: Float {
        1.0 - progress
    }

    /// Gain multiplier for tracks entering the mix (linear fade in to 1).
    public var incomingGain: Float {
        progress
    }
}

/// Tracks Pomodoro cycle progression across completed plans and computes next active durations.
public struct PomodoroCycleTracker: Equatable, Sendable {
    public var completedFocusSteps: Int
    public var completedBreakSteps: Int
    public var completedPlans: Int
    public var lastCompletedAt: Int64?

    public init(
        completedFocusSteps: Int = 0,
        completedBreakSteps: Int = 0,
        completedPlans: Int = 0,
        lastCompletedAt: Int64? = nil
    ) {
        self.completedFocusSteps = completedFocusSteps
        self.completedBreakSteps = completedBreakSteps
        self.completedPlans = completedPlans
        self.lastCompletedAt = lastCompletedAt
    }

    public mutating func record(step: PlanStep, completedAt: Int64) {
        switch step {
        case .focus:
            completedFocusSteps += 1
        case .break:
            completedBreakSteps += 1
        }
        lastCompletedAt = completedAt
    }

    public mutating func recordPlanCompleted(completedAt: Int64) {
        completedPlans += 1
        lastCompletedAt = completedAt
    }

    /// Computes the suggested break preset index based on classic Pomodoro rhythm (long after 2 focus cycles).
    public var shouldSuggestLongBreak: Bool {
        completedFocusSteps > 0 && (completedFocusSteps % 3 == 0)
    }
}
