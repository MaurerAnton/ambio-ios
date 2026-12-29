// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import Charts
import AmbioCore

/// Focus Statistics & History screen with SwiftUI Charts and session deletion confirmation.
public struct StatsScreen: View {
    @ObservedObject public var coordinator: AmbioCoordinator
    @State private var pendingDeleteId: Int64?

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateStyle = .medium
        f.timeStyle = .short
        return f
    }()

    public init(coordinator: AmbioCoordinator) {
        self.coordinator = coordinator
    }

    public var body: some View {
        let palette = coordinator.homeViewModel.uiState.activePalette
        let state = coordinator.statsViewModel.uiState
        let weekly = coordinator.statsViewModel.weeklyFocusPoints()

        ZStack {
            palette.background.swiftUIColor.ignoresSafeArea()

            VStack(spacing: 0) {
                headerBar(palette: palette)

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        // Summary cards
                        HStack(spacing: 12) {
                            statCard(
                                title: "Total focus time",
                                value: "\(state.totalFocusMinutes) min",
                                palette: palette,
                                a11yId: "statsTotalFocusValue"
                            )
                            statCard(
                                title: "Sessions completed",
                                value: "\(state.completedSessionCount)",
                                palette: palette,
                                a11yId: "statsCompletedCountValue"
                            )
                        }

                        // Insights row (streak & average)
                        if state.completedSessionCount > 0 {
                            HStack(spacing: 12) {
                                statCard(
                                    title: "Current streak",
                                    value: "\(state.insights.currentStreakDays) d",
                                    palette: palette,
                                    a11yId: "statsStreakValue"
                                )
                                statCard(
                                    title: "Average session",
                                    value: "\(state.insights.averageSessionMinutes) min",
                                    palette: palette,
                                    a11yId: "statsAverageValue"
                                )
                            }
                        }

                        // Weekly Focus Bar Chart
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Last 7 Days")
                                .font(.headline)
                                .foregroundStyle(Color.white)

                            if weekly.allSatisfy({ $0.minutes == 0 }) {
                                Text("Complete a focus session to see your daily chart.")
                                    .font(.caption)
                                    .foregroundStyle(Color.white.opacity(0.65))
                                    .frame(maxWidth: .infinity, alignment: .center)
                                    .padding(.vertical, 24)
                            } else {
                                Chart(weekly) { point in
                                    BarMark(
                                        x: .value("Day", point.id),
                                        y: .value("Minutes", point.minutes)
                                    )
                                    .foregroundStyle(palette.primary.swiftUIColor)
                                    .cornerRadius(6)
                                }
                                .frame(height: 170)
                                .accessibilityIdentifier("weeklyFocusChart")
                            }
                        }
                        .padding(16)
                        .background(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(palette.surface.swiftUIColor)
                        )

                        // History list
                        Text("History")
                            .font(.headline)
                            .foregroundStyle(Color.white)

                        if state.sessions.isEmpty {
                            Text("No sessions yet. Finish a focus session and it will show up here.")
                                .font(.subheadline)
                                .foregroundStyle(Color.white.opacity(0.7))
                                .multilineTextAlignment(.center)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 24)
                                .accessibilityIdentifier("statsEmptyLabel")
                        } else {
                            LazyVStack(spacing: 10) {
                                ForEach(state.sessions) { row in
                                    sessionRow(row: row, palette: palette)
                                }
                            }
                        }
                    }
                    .padding(18)
                }
            }
        }
        .alert("Delete this session?", isPresented: Binding(
            get: { pendingDeleteId != nil },
            set: { if !$0 { pendingDeleteId = nil } }
        )) {
            Button("Delete", role: .destructive) {
                if let id = pendingDeleteId {
                    coordinator.statsViewModel.onDeleteSession(id: id)
                }
                pendingDeleteId = nil
            }
            Button("Cancel", role: .cancel) {
                pendingDeleteId = nil
            }
        } message: {
            Text("This focus session will be permanently removed from your history. This can't be undone.")
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("statsScreen")
    }

    private func headerBar(palette: AmbioPalette) -> some View {
        HStack(spacing: 12) {
            Button {
                coordinator.route = .home
            } label: {
                Image(systemName: "chevron.left")
                    .font(.headline)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(palette.surface.swiftUIColor))
                    .foregroundStyle(Color.white)
            }
            .accessibilityIdentifier("statsBackButton")
            .accessibilityLabel("Back")

            Text("Statistics")
                .font(.title2.weight(.bold))
                .foregroundStyle(Color.white)
                .accessibilityIdentifier("statsTitleLabel")

            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private func statCard(title: String, value: String, palette: AmbioPalette, a11yId: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(Color.white.opacity(0.75))
            Text(value)
                .font(.title2.weight(.bold))
                .foregroundStyle(palette.secondary.swiftUIColor)
                .accessibilityIdentifier(a11yId)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(palette.surface.swiftUIColor)
        )
    }

    private func sessionRow(row: SessionRow, palette: AmbioPalette) -> some View {
        let names = row.soundNames.compactMap { $0 }
        let soundLabel = names.isEmpty ? "Focus Session" : names.joined(separator: " + ")
        let date = Date(timeIntervalSince1970: Double(row.completedAt) / 1000.0)

        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(soundLabel)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.white)
                Text("\(row.durationMinutes) min · \(Self.dateFormatter.string(from: date))")
                    .font(.caption)
                    .foregroundStyle(Color.white.opacity(0.7))
            }
            Spacer()
            Button {
                pendingDeleteId = row.id
            } label: {
                Image(systemName: "trash")
                    .foregroundStyle(Color.red.opacity(0.9))
                    .frame(width: 36, height: 36)
            }
            .accessibilityIdentifier("deleteSessionButton")
            .accessibilityLabel("Delete session")
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(palette.surface.swiftUIColor)
        )
    }
}
