// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

public protocol SessionRepositoryProtocol: AnyObject {
    var onChange: (() -> Void)? { get set }
    func getAllSessions() -> [Session]
    func saveSession(_ session: Session)
    func deleteSession(id: Int64)
    func getTotalFocusMinutes() -> Int
    func getCompletedSessionCount() -> Int
}

/// Persistent JSON-file-backed session history repository (replaces Android Room `sessions` table).
public final class SessionRepository: SessionRepositoryProtocol {
    private let storageURL: URL
    private var sessions: [Session] = []
    private var nextId: Int64 = 1
    public var onChange: (() -> Void)?

    public init(storageURL: URL? = nil) {
        if let storageURL {
            self.storageURL = storageURL
        } else {
            let base = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
                ?? FileManager.default.temporaryDirectory
            self.storageURL = base.appendingPathComponent("ambio_sessions.json")
        }
        load()
    }

    public func getAllSessions() -> [Session] {
        sessions.sorted { $0.completedAt > $1.completedAt }
    }

    public func saveSession(_ session: Session) {
        let assignedId: Int64
        if session.id > 0 {
            assignedId = session.id
        } else {
            assignedId = nextId
        }
        nextId = max(nextId, assignedId + 1)
        let stored = Session(
            id: assignedId,
            soundId: session.soundId,
            durationMinutes: session.durationMinutes,
            completedAt: session.completedAt,
            wasCompleted: session.wasCompleted
        )
        if let existingIndex = sessions.firstIndex(where: { $0.id == stored.id }) {
            sessions[existingIndex] = stored
        } else {
            sessions.append(stored)
        }
        persist()
        onChange?()
    }

    public func deleteSession(id: Int64) {
        let before = sessions.count
        sessions.removeAll { $0.id == id }
        if sessions.count != before {
            persist()
            onChange?()
        }
    }

    public func getTotalFocusMinutes() -> Int {
        sessions.reduce(0) { $0 + $1.durationMinutes }
    }

    public func getCompletedSessionCount() -> Int {
        sessions.filter(\.wasCompleted).count
    }

    public func clearAll() {
        sessions.removeAll()
        nextId = 1
        persist()
        onChange?()
    }

    private func load() {
        guard let data = try? Data(contentsOf: storageURL),
              let decoded = try? JSONDecoder().decode([Session].self, from: data)
        else {
            sessions = []
            nextId = 1
            return
        }
        sessions = decoded
        nextId = (decoded.map(\.id).max() ?? 0) + 1
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(sessions) {
            try? data.write(to: storageURL, options: .atomic)
        }
    }
}
