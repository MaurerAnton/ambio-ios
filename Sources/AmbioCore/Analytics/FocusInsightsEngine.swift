// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// Aggregated focus analytics derived from recorded sessions.
public struct FocusInsights: Equatable, Sendable {
    public let totalFocusMinutes: Int
    public let completedSessions: Int
    public let currentStreakDays: Int
    public let longestSessionMinutes: Int
    public let averageSessionMinutes: Int
    public let topSoundNames: [String]
    public let sessionsToday: Int
    public let minutesThisWeek: Int

    public init(
        totalFocusMinutes: Int = 0,
        completedSessions: Int = 0,
        currentStreakDays: Int = 0,
        longestSessionMinutes: Int = 0,
        averageSessionMinutes: Int = 0,
        topSoundNames: [String] = [],
        sessionsToday: Int = 0,
        minutesThisWeek: Int = 0
    ) {
        self.totalFocusMinutes = totalFocusMinutes
        self.completedSessions = completedSessions
        self.currentStreakDays = currentStreakDays
        self.longestSessionMinutes = longestSessionMinutes
        self.averageSessionMinutes = averageSessionMinutes
        self.topSoundNames = topSoundNames
        self.sessionsToday = sessionsToday
        self.minutesThisWeek = minutesThisWeek
    }
}

/// Pure analytics engine computing streaks, averages, sound popularity, and daily distributions.
public enum FocusInsightsEngine {
    /// Calculates consecutive calendar days ending today (or yesterday if no session today yet)
    /// that contain at least one completed session.
    public static func currentStreakDays(
        sessions: [Session],
        referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) -> Int {
        let completed = sessions.filter(\.wasCompleted)
        guard !completed.isEmpty else { return 0 }

        var activeDays = Set<Int>()
        for session in completed {
            let date = Date(timeIntervalSince1970: Double(session.completedAt) / 1000.0)
            let dayStart = calendar.startOfDay(for: date)
            let dayNumber = Int((dayStart.timeIntervalSince1970 / 86400.0).rounded())
            activeDays.insert(dayNumber)
        }

        let todayStart = calendar.startOfDay(for: referenceDate)
        let todayNumber = Int((todayStart.timeIntervalSince1970 / 86400.0).rounded())

        var cursor = activeDays.contains(todayNumber) ? todayNumber : todayNumber - 1
        guard activeDays.contains(cursor) else { return 0 }

        var streak = 0
        while activeDays.contains(cursor) {
            streak += 1
            cursor -= 1
        }
        return streak
    }

    /// Ranks sound names by total minutes focused with each sound across completed sessions.
    public static func topSounds(
        sessions: [Session],
        soundLookup: (String) -> String?,
        limit: Int = 3
    ) -> [String] {
        var usageMinutes: [String: Int] = [:]
        for session in sessions where session.wasCompleted {
            let ids = session.soundId
                .split(separator: ",")
                .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
                .map { seg in
                    seg.split(separator: ":", maxSplits: 1).first.map(String.init) ?? seg
                }
                .filter { !$0.isEmpty }
            for id in ids {
                let displayName = soundLookup(id) ?? id
                usageMinutes[displayName, default: 0] += session.durationMinutes
            }
        }
        return usageMinutes
            .sorted { lhs, rhs in
                if lhs.value != rhs.value { return lhs.value > rhs.value }
                return lhs.key < rhs.key
            }
            .prefix(limit)
            .map(\.key)
    }

    public static func compute(
        sessions: [Session],
        soundLookup: (String) -> String?,
        referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) -> FocusInsights {
        let completed = sessions.filter(\.wasCompleted)
        let totalMinutes = sessions.reduce(0) { $0 + $1.durationMinutes }
        let longest = completed.map(\.durationMinutes).max() ?? 0
        let average = completed.isEmpty
            ? 0
            : Int((Double(completed.reduce(0) { $0 + $1.durationMinutes }) / Double(completed.count)).rounded())

        let todayStart = calendar.startOfDay(for: referenceDate)
        let tomorrowStart = calendar.date(byAdding: .day, value: 1, to: todayStart) ?? todayStart
        let weekStart = calendar.date(byAdding: .day, value: -6, to: todayStart) ?? todayStart
        let todayStartMs = Int64(todayStart.timeIntervalSince1970 * 1000)
        let tomorrowStartMs = Int64(tomorrowStart.timeIntervalSince1970 * 1000)
        let weekStartMs = Int64(weekStart.timeIntervalSince1970 * 1000)

        let todayCount = sessions.filter {
            $0.completedAt >= todayStartMs && $0.completedAt < tomorrowStartMs
        }.count

        let weekMinutes = sessions.filter {
            $0.completedAt >= weekStartMs && $0.completedAt < tomorrowStartMs
        }.reduce(0) { $0 + $1.durationMinutes }

        return FocusInsights(
            totalFocusMinutes: totalMinutes,
            completedSessions: completed.count,
            currentStreakDays: currentStreakDays(sessions: sessions, referenceDate: referenceDate, calendar: calendar),
            longestSessionMinutes: longest,
            averageSessionMinutes: average,
            topSoundNames: topSounds(sessions: sessions, soundLookup: soundLookup),
            sessionsToday: todayCount,
            minutesThisWeek: weekMinutes
        )
    }
}
