// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// A completed or recorded focus session entry.
public struct Session: Identifiable, Equatable, Hashable, Codable, Sendable {
    public let id: Int64
    public let soundId: String
    public let durationMinutes: Int
    public let completedAt: Int64
    public let wasCompleted: Bool

    public init(
        id: Int64 = 0,
        soundId: String,
        durationMinutes: Int,
        completedAt: Int64,
        wasCompleted: Bool
    ) {
        self.id = id
        self.soundId = soundId
        self.durationMinutes = durationMinutes
        self.completedAt = completedAt
        self.wasCompleted = wasCompleted
    }
}

public struct SessionStats: Equatable, Hashable, Sendable {
    public let totalFocusMinutes: Int
    public let completedSessionCount: Int

    public init(totalFocusMinutes: Int, completedSessionCount: Int) {
        self.totalFocusMinutes = totalFocusMinutes
        self.completedSessionCount = completedSessionCount
    }
}

/// Where a running plan is. Matches upstream `SessionProgress.kt`.
public struct SessionProgress: Equatable, Hashable, Sendable {
    public let plan: SessionPlan
    public let stepIndex: Int
    public let lap: Int

    public init(plan: SessionPlan, stepIndex: Int, lap: Int) {
        self.plan = plan
        self.stepIndex = stepIndex
        self.lap = lap
    }

    public var step: PlanStep {
        plan.steps[min(max(0, stepIndex), max(0, plan.steps.count - 1))]
    }

    public var focusOrdinal: Int {
        plan.focusOrdinal(stepIndex: stepIndex)
    }

    public var focusCount: Int {
        plan.focusCount
    }
}

public enum SessionEvent: Equatable, Hashable, Sendable {
    case stepStarted(step: PlanStep, stepIndex: Int)
    case stepCompleted(step: PlanStep, stepIndex: Int)
    case planCompleted(lastStep: PlanStep)
}

/// Protocol mirroring upstream `TimerRepository`.
@MainActor
public protocol TimerRepositoryProtocol: AnyObject {
    var timerState: TimerState { get }
    var onStateChanged: ((TimerState) -> Void)? { get set }
    func startTimer(durationMs: Int64)
    func pauseTimer()
    func resumeTimer()
    func resetTimer()
    func startBreak(durationMs: Int64)
    func tick()
}

/// Real wall-clock based countdown timer repository with injectable clock and manual tick support.
@MainActor
public final class TimerRepository: TimerRepositoryProtocol {
    public private(set) var timerState: TimerState = .idle {
        didSet {
            onStateChanged?(timerState)
        }
    }
    public var onStateChanged: ((TimerState) -> Void)?

    private var totalMs: Int64 = 0
    private var remainingMs: Int64 = 0
    private var isBreakMode: Bool = false
    private var endDate: Date?
    private var pausedRemainingMs: Int64 = 0
    private var timer: Timer?
    private let now: () -> Date

    public init(now: @escaping () -> Date = Date.init) {
        self.now = now
    }

    public func startTimer(durationMs: Int64) {
        stopUnderlyingTimer()
        let clamped = max(0, durationMs)
        totalMs = clamped
        remainingMs = clamped
        pausedRemainingMs = clamped
        isBreakMode = false
        endDate = now().addingTimeInterval(Double(clamped) / 1000.0)
        timerState = .running(remainingMs: clamped, totalMs: clamped, isBreak: false)
        scheduleTicker()
    }

    public func pauseTimer() {
        guard case let .running(remMs, totMs, _) = timerState else { return }
        stopUnderlyingTimer()
        remainingMs = remMs
        pausedRemainingMs = remMs
        timerState = .paused(remainingMs: remMs, totalMs: totMs)
    }

    public func resumeTimer() {
        guard case .paused = timerState else { return }
        endDate = now().addingTimeInterval(Double(remainingMs) / 1000.0)
        timerState = .running(remainingMs: remainingMs, totalMs: totalMs, isBreak: isBreakMode)
        scheduleTicker()
    }

    public func resetTimer() {
        stopUnderlyingTimer()
        totalMs = 0
        remainingMs = 0
        pausedRemainingMs = 0
        isBreakMode = false
        endDate = nil
        timerState = .idle
    }

    public func startBreak(durationMs: Int64) {
        stopUnderlyingTimer()
        let clamped = max(0, durationMs)
        totalMs = clamped
        remainingMs = clamped
        pausedRemainingMs = clamped
        isBreakMode = true
        endDate = now().addingTimeInterval(Double(clamped) / 1000.0)
        timerState = .running(remainingMs: clamped, totalMs: clamped, isBreak: true)
        scheduleTicker()
    }

    /// Advances countdown based on the current clock; callable from periodic timer or tests.
    public func tick() {
        guard case .running(_, let totMs, let breakFlag) = timerState else { return }
        guard let target = endDate else { return }
        let diffMs = Int64((target.timeIntervalSince(now()) * 1000.0).rounded())
        if diffMs <= 0 {
            stopUnderlyingTimer()
            remainingMs = 0
            timerState = .running(remainingMs: 0, totalMs: totMs, isBreak: breakFlag)
            timerState = .completed(wasBreak: breakFlag)
        } else {
            remainingMs = diffMs
            timerState = .running(remainingMs: diffMs, totalMs: totMs, isBreak: breakFlag)
        }
    }

    private func scheduleTicker() {
        timer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.tick()
            }
        }
    }

    private func stopUnderlyingTimer() {
        timer?.invalidate()
        timer = nil
    }
}

/// Protocol mirroring upstream `SessionRunner`.
@MainActor
public protocol SessionRunnerProtocol: AnyObject {
    var progress: SessionProgress? { get }
    var events: [SessionEvent] { get }
    func start(plan: SessionPlan)
    func pause()
    func resume()
    func stop()
    func handleTimerCompleted(_ completed: TimerState)
    func consumeEvents() -> [SessionEvent]
}

/// Exact port of upstream `SessionRunnerImpl.kt`.
@MainActor
public final class SessionRunner: SessionRunnerProtocol {
    private unowned let timerRepository: TimerRepositoryProtocol
    public private(set) var progress: SessionProgress?
    private var pendingEvents: [SessionEvent] = []

    public var events: [SessionEvent] {
        pendingEvents
    }

    public init(timerRepository: TimerRepositoryProtocol) {
        self.timerRepository = timerRepository
    }

    public func consumeEvents() -> [SessionEvent] {
        let drained = pendingEvents
        pendingEvents.removeAll()
        return drained
    }

    public func start(plan: SessionPlan) {
        precondition(plan.isValid, "cannot start an invalid plan: \(plan)")
        pendingEvents.removeAll()
        let first = SessionProgress(plan: plan, stepIndex: 0, lap: 0)
        progress = first
        launchStep(first)
    }

    public func pause() {
        timerRepository.pauseTimer()
    }

    public func resume() {
        timerRepository.resumeTimer()
    }

    public func stop() {
        progress = nil
        timerRepository.resetTimer()
    }

    public func handleTimerCompleted(_ completed: TimerState) {
        guard case .completed = completed else { return }
        advance()
    }

    private func advance() {
        guard let current = progress else { return }
        let plan = current.plan
        let isLast = current.stepIndex == plan.steps.count - 1

        if isLast && !plan.repeatPlan {
            progress = nil
            timerRepository.resetTimer()
            pendingEvents.append(.planCompleted(lastStep: current.step))
            return
        }

        pendingEvents.append(.stepCompleted(step: current.step, stepIndex: current.stepIndex))
        let next: SessionProgress
        if isLast {
            next = SessionProgress(plan: plan, stepIndex: 0, lap: current.lap + 1)
        } else {
            next = SessionProgress(plan: plan, stepIndex: current.stepIndex + 1, lap: current.lap)
        }
        progress = next
        launchStep(next)
    }

    private func launchStep(_ progress: SessionProgress) {
        let step = progress.step
        let durationMs = Int64(step.minutes) * 60_000
        switch step {
        case .focus:
            timerRepository.startTimer(durationMs: durationMs)
        case .break:
            timerRepository.startBreak(durationMs: durationMs)
        }
        pendingEvents.append(.stepStarted(step: step, stepIndex: progress.stepIndex))
    }
}
