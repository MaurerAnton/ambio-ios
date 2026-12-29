// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

public struct SessionRow: Identifiable, Equatable, Sendable {
    public let id: Int64
    /// Sound names recorded for this session; `nil` where a recorded sound no longer exists.
    public let soundNames: [String?]
    public let durationMinutes: Int
    public let completedAt: Int64

    public init(id: Int64, soundNames: [String?], durationMinutes: Int, completedAt: Int64) {
        self.id = id
        self.soundNames = soundNames
        self.durationMinutes = durationMinutes
        self.completedAt = completedAt
    }
}

public struct DailyFocusPoint: Identifiable, Equatable, Sendable {
    public let id: String
    public let date: Date
    public let minutes: Int
}

public struct StatsUiState: Equatable, Sendable {
    public var totalFocusMinutes: Int = 0
    public var completedSessionCount: Int = 0
    public var sessions: [SessionRow] = []
    public var insights: FocusInsights = FocusInsights()

    public init(
        totalFocusMinutes: Int = 0,
        completedSessionCount: Int = 0,
        sessions: [SessionRow] = [],
        insights: FocusInsights = FocusInsights()
    ) {
        self.totalFocusMinutes = totalFocusMinutes
        self.completedSessionCount = completedSessionCount
        self.sessions = sessions
        self.insights = insights
    }
}

/// Mirrors upstream `StatsViewModel.kt` plus daily aggregation for SwiftUI Charts.
@MainActor
public final class StatsViewModel {
    public private(set) var uiState: StatsUiState = StatsUiState()
    public var onStateChanged: ((StatsUiState) -> Void)?

    private let sessionRepository: SessionRepositoryProtocol
    private let soundRepository: SoundRepositoryProtocol

    public init(
        sessionRepository: SessionRepositoryProtocol,
        soundRepository: SoundRepositoryProtocol
    ) {
        self.sessionRepository = sessionRepository
        self.soundRepository = soundRepository
        self.sessionRepository.onChange = { [weak self] in
            self?.reload()
        }
        reload()
    }

    public func reload() {
        let sessions = sessionRepository.getAllSessions()
        let rows = sessions.map { session in
            let names: [String?] = session.soundId
                .split(separator: ",")
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .map { segment in
                    let id = segment.split(separator: ":", maxSplits: 1).first.map(String.init) ?? segment
                    if id.isEmpty { return nil }
                    return soundRepository.getSoundById(id)?.name
                }
                .filter { $0 != nil }
            return SessionRow(
                id: session.id,
                soundNames: names,
                durationMinutes: session.durationMinutes,
                completedAt: session.completedAt
            )
        }
        let rawSessions = sessionRepository.getAllSessions()
        let soundNamesById = Dictionary(
            uniqueKeysWithValues: soundRepository.getAllSounds().map { ($0.id, $0.name) }
        )
        let insights = FocusInsightsEngine.compute(
            sessions: rawSessions,
            soundLookup: { id in soundNamesById[id] }
        )
        uiState = StatsUiState(
            totalFocusMinutes: sessionRepository.getTotalFocusMinutes(),
            completedSessionCount: sessionRepository.getCompletedSessionCount(),
            sessions: rows,
            insights: insights
        )
        onStateChanged?(uiState)
    }

    public func onDeleteSession(id: Int64) {
        sessionRepository.deleteSession(id: id)
        reload()
    }

    /// Aggregates focus minutes over the last 7 calendar days for the Charts bar view.
    public func weeklyFocusPoints(referenceDate: Date = Date(), calendar: Calendar = .current) -> [DailyFocusPoint] {
        let sessions = sessionRepository.getAllSessions()
        let today = calendar.startOfDay(for: referenceDate)
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "EEE"

        var points: [DailyFocusPoint] = []
        for offset in stride(from: 6, through: 0, by: -1) {
            guard let day = calendar.date(byAdding: .day, value: -offset, to: today) else { continue }
            let nextDay = calendar.date(byAdding: .day, value: 1, to: day) ?? day
            let startMs = Int64(day.timeIntervalSince1970 * 1000)
            let endMs = Int64(nextDay.timeIntervalSince1970 * 1000)
            let minutes = sessions
                .filter { $0.completedAt >= startMs && $0.completedAt < endMs }
                .reduce(0) { $0 + $1.durationMinutes }
            points.append(DailyFocusPoint(id: formatter.string(from: day), date: day, minutes: minutes))
        }
        return points
    }
}
