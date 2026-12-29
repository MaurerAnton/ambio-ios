// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// Versioned export bundle for offline backup of user preferences, saved soundscape presets,
/// and session history. Never touches the network.
public struct AmbioBackupBundle: Codable, Equatable, Sendable {
    public static let currentSchemaVersion = 1

    public let schemaVersion: Int
    public let exportedAt: Int64
    public let preferences: BackupPreferences
    public let savedMixes: [SavedMix]
    public let sessions: [Session]

    public init(
        schemaVersion: Int = AmbioBackupBundle.currentSchemaVersion,
        exportedAt: Int64 = Int64(Date().timeIntervalSince1970 * 1000),
        preferences: BackupPreferences,
        savedMixes: [SavedMix],
        sessions: [Session]
    ) {
        self.schemaVersion = schemaVersion
        self.exportedAt = exportedAt
        self.preferences = preferences
        self.savedMixes = savedMixes
        self.sessions = sessions
    }
}

public struct BackupPreferences: Codable, Equatable, Sendable {
    public let lastMix: String
    public let breakMix: String?
    public let volume: Float
    public let lastTimerMinutes: Int
    public let breakMinutes: Int
    public let sessionPlan: SessionPlan
    public let lastMode: AppMode
    public let sleepMinutes: Int
    public let hapticsEnabled: Bool
    public let chimeEnabled: Bool
    public let effectsEnabled: Bool
    public let breakSoundEnabled: Bool

    public init(from prefs: UserPreferences) {
        self.lastMix = prefs.lastMix
        self.breakMix = prefs.breakMix
        self.volume = prefs.volume
        self.lastTimerMinutes = prefs.lastTimerMinutes
        self.breakMinutes = prefs.breakMinutes
        self.sessionPlan = prefs.sessionPlan
        self.lastMode = prefs.lastMode
        self.sleepMinutes = prefs.sleepMinutes
        self.hapticsEnabled = prefs.hapticsEnabled
        self.chimeEnabled = prefs.chimeEnabled
        self.effectsEnabled = prefs.effectsEnabled
        self.breakSoundEnabled = prefs.breakSoundEnabled
    }

    public func toUserPreferences() -> UserPreferences {
        UserPreferences(
            lastMix: lastMix,
            breakMix: breakMix,
            volume: max(0.0, min(1.0, volume)),
            lastTimerMinutes: max(1, min(120, lastTimerMinutes)),
            breakMinutes: max(1, min(60, breakMinutes)),
            sessionPlan: sessionPlan.isValid ? sessionPlan : .defaultPlan,
            lastMode: lastMode,
            sleepMinutes: max(0, sleepMinutes),
            hapticsEnabled: hapticsEnabled,
            chimeEnabled: chimeEnabled,
            effectsEnabled: effectsEnabled,
            breakSoundEnabled: breakSoundEnabled
        )
    }
}

public enum BackupError: Error, Equatable {
    case unsupportedSchemaVersion(Int)
    case corruptedData
    case invalidMixEncoded(String)
}

/// Serializes and restores Ambio backup bundles as JSON.
public enum BackupService {
    public static func exportBundle(
        preferences: UserPreferences,
        savedMixes: [SavedMix],
        sessions: [Session]
    ) throws -> Data {
        let bundle = AmbioBackupBundle(
            preferences: BackupPreferences(from: preferences),
            savedMixes: savedMixes,
            sessions: sessions
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(bundle)
    }

    public static func decodeBundle(from data: Data) throws -> AmbioBackupBundle {
        guard let bundle = try? JSONDecoder().decode(AmbioBackupBundle.self, from: data) else {
            throw BackupError.corruptedData
        }
        guard bundle.schemaVersion == AmbioBackupBundle.currentSchemaVersion else {
            throw BackupError.unsupportedSchemaVersion(bundle.schemaVersion)
        }
        return bundle
    }

    /// Validates every saved mix inside an imported bundle against the sound catalogue.
    public static func validateMixes(in bundle: AmbioBackupBundle, catalogue: [Sound] = SoundCatalogue.all) throws {
        for mix in bundle.savedMixes {
            let decoded = MixCodec.decode(mix.encodedMix, allSounds: catalogue)
            if decoded.isEmpty {
                throw BackupError.invalidMixEncoded(mix.encodedMix)
            }
        }
    }
}
