// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// Mirrors upstream `StartTimerUseCase`.
@MainActor
public struct StartTimerUseCase {
    private let timerRepository: TimerRepositoryProtocol
    private let preferencesRepository: PreferencesRepositoryProtocol

    public init(
        timerRepository: TimerRepositoryProtocol,
        preferencesRepository: PreferencesRepositoryProtocol
    ) {
        self.timerRepository = timerRepository
        self.preferencesRepository = preferencesRepository
    }

    public func callAsFunction(minutes: Int) {
        let durationMs = Int64(minutes) * 60 * 1000
        timerRepository.startTimer(durationMs: durationMs)
        preferencesRepository.setLastTimerMinutes(minutes: minutes)
    }
}

/// Mirrors upstream `PauseTimerUseCase`.
@MainActor
public struct PauseTimerUseCase {
    private let timerRepository: TimerRepositoryProtocol
    public init(timerRepository: TimerRepositoryProtocol) {
        self.timerRepository = timerRepository
    }
    public func callAsFunction() {
        timerRepository.pauseTimer()
    }
}

/// Mirrors upstream `ResetTimerUseCase`.
@MainActor
public struct ResetTimerUseCase {
    private let timerRepository: TimerRepositoryProtocol
    public init(timerRepository: TimerRepositoryProtocol) {
        self.timerRepository = timerRepository
    }
    public func callAsFunction() {
        timerRepository.resetTimer()
    }
}

/// Mirrors upstream `SetVolumeUseCase`.
@MainActor
public struct SetVolumeUseCase {
    private let preferencesRepository: PreferencesRepositoryProtocol
    public init(preferencesRepository: PreferencesRepositoryProtocol) {
        self.preferencesRepository = preferencesRepository
    }
    public func callAsFunction(volume: Float) {
        preferencesRepository.setVolume(volume: volume)
    }
}

/// Mirrors upstream `SaveSessionUseCase`.
@MainActor
public struct SaveSessionUseCase {
    private let sessionRepository: SessionRepositoryProtocol
    private let nowMs: () -> Int64

    public init(
        sessionRepository: SessionRepositoryProtocol,
        nowMs: @escaping () -> Int64 = { Int64(Date().timeIntervalSince1970 * 1000) }
    ) {
        self.sessionRepository = sessionRepository
        self.nowMs = nowMs
    }

    public func callAsFunction(soundId: String, durationMinutes: Int, wasCompleted: Bool) {
        let session = Session(
            soundId: soundId,
            durationMinutes: durationMinutes,
            completedAt: nowMs(),
            wasCompleted: wasCompleted
        )
        sessionRepository.saveSession(session)
    }
}

/// Mirrors upstream `DeleteSessionUseCase`.
@MainActor
public struct DeleteSessionUseCase {
    private let sessionRepository: SessionRepositoryProtocol
    public init(sessionRepository: SessionRepositoryProtocol) {
        self.sessionRepository = sessionRepository
    }
    public func callAsFunction(id: Int64) {
        sessionRepository.deleteSession(id: id)
    }
}

/// Mirrors upstream `GetSessionStatsUseCase`.
@MainActor
public struct GetSessionStatsUseCase {
    private let sessionRepository: SessionRepositoryProtocol
    public init(sessionRepository: SessionRepositoryProtocol) {
        self.sessionRepository = sessionRepository
    }
    public func callAsFunction() -> SessionStats {
        SessionStats(
            totalFocusMinutes: sessionRepository.getTotalFocusMinutes(),
            completedSessionCount: sessionRepository.getCompletedSessionCount()
        )
    }
}

/// Mirrors upstream `GetSessionHistoryUseCase`.
@MainActor
public struct GetSessionHistoryUseCase {
    private let sessionRepository: SessionRepositoryProtocol
    public init(sessionRepository: SessionRepositoryProtocol) {
        self.sessionRepository = sessionRepository
    }
    public func callAsFunction() -> [Session] {
        sessionRepository.getAllSessions()
    }
}

/// Mirrors upstream `GetSoundsUseCase`.
@MainActor
public struct GetSoundsUseCase {
    private let soundRepository: SoundRepositoryProtocol
    public init(soundRepository: SoundRepositoryProtocol) {
        self.soundRepository = soundRepository
    }
    public func callAsFunction() -> [Sound] {
        soundRepository.getAllSounds()
    }
}

/// Mirrors upstream `GetActiveMixUseCase`.
@MainActor
public struct GetActiveMixUseCase {
    private let soundRepository: SoundRepositoryProtocol
    public init(soundRepository: SoundRepositoryProtocol) {
        self.soundRepository = soundRepository
    }
    public func callAsFunction(slot: MixSlot = .focus) -> [ActiveSound] {
        soundRepository.getActiveMix(slot: slot)
    }
}
