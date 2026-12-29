// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

public enum AppMode: String, CaseIterable, Codable, Equatable, Hashable, Sendable {
    case timer = "TIMER"
    case ambient = "AMBIENT"
}

public enum MixSlot: String, CaseIterable, Codable, Equatable, Hashable, Sendable {
    case focus = "FOCUS"
    case `break` = "BREAK"
}

public enum TimerPreset: String, CaseIterable, Equatable, Hashable, Sendable {
    case focus25 = "FOCUS_25"
    case focus50 = "FOCUS_50"
    case custom = "CUSTOM"
    case plan = "PLAN"

    public var focusMinutes: Int {
        switch self {
        case .focus25: return 25
        case .focus50: return 50
        case .custom, .plan: return 0
        }
    }

    public var breakMinutes: Int {
        switch self {
        case .focus25: return 5
        case .focus50: return 10
        case .custom, .plan: return 0
        }
    }

    public var title: String {
        switch self {
        case .focus25: return "25 min"
        case .focus50: return "50 min"
        case .custom: return "Custom"
        case .plan: return "Plan"
        }
    }
}

public enum TimerState: Equatable, Hashable, Sendable {
    case idle
    case running(remainingMs: Int64, totalMs: Int64, isBreak: Bool)
    case paused(remainingMs: Int64, totalMs: Int64)
    case completed(wasBreak: Bool)

    public var progress: Float {
        switch self {
        case let .running(remainingMs, totalMs, _):
            guard totalMs > 0 else { return 0 }
            return Float(remainingMs) / Float(totalMs)
        case let .paused(remainingMs, totalMs):
            guard totalMs > 0 else { return 0 }
            return Float(remainingMs) / Float(totalMs)
        case .idle, .completed:
            return 0
        }
    }

    public var isRunning: Bool {
        if case .running = self { return true }
        return false
    }

    public var isPaused: Bool {
        if case .paused = self { return true }
        return false
    }

    public var isCompleted: Bool {
        if case .completed = self { return true }
        return false
    }

    public var remainingMs: Int64? {
        switch self {
        case let .running(remainingMs, _, _):
            return remainingMs
        case let .paused(remainingMs, _):
            return remainingMs
        case .idle, .completed:
            return nil
        }
    }
}

public struct UserPreferences: Equatable, Hashable, Sendable {
    public var lastMix: String
    public var breakMix: String?
    public var volume: Float
    public var lastTimerMinutes: Int
    public var breakMinutes: Int
    public var sessionPlan: SessionPlan
    public var lastMode: AppMode
    public var sleepMinutes: Int
    public var hapticsEnabled: Bool
    public var chimeEnabled: Bool
    public var effectsEnabled: Bool
    public var breakSoundEnabled: Bool

    public init(
        lastMix: String = "rain",
        breakMix: String? = nil,
        volume: Float = 0.7,
        lastTimerMinutes: Int = 25,
        breakMinutes: Int = 5,
        sessionPlan: SessionPlan = .defaultPlan,
        lastMode: AppMode = .timer,
        sleepMinutes: Int = 0,
        hapticsEnabled: Bool = true,
        chimeEnabled: Bool = true,
        effectsEnabled: Bool = true,
        breakSoundEnabled: Bool = false
    ) {
        self.lastMix = lastMix
        self.breakMix = breakMix
        self.volume = volume
        self.lastTimerMinutes = lastTimerMinutes
        self.breakMinutes = breakMinutes
        self.sessionPlan = sessionPlan
        self.lastMode = lastMode
        self.sleepMinutes = sleepMinutes
        self.hapticsEnabled = hapticsEnabled
        self.chimeEnabled = chimeEnabled
        self.effectsEnabled = effectsEnabled
        self.breakSoundEnabled = breakSoundEnabled
    }
}
