// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// Exact port of upstream `MixCodec.kt`.
/// Storage format for a mix: comma-separated ids with optional `:level` suffix.
public enum MixCodec {
    private static let defaultLevel: Float = 1.0

    /// The mix holds at most three sounds. Stored mixes with more are truncated.
    public static let maxActiveSounds = 3

    /// Never returns an empty list: falls back to the first catalogue sound at full level.
    public static func decode(_ encoded: String, allSounds: [Sound] = SoundCatalogue.all) -> [ActiveSound] {
        var levelsById: [String: Float] = [:]
        for segment in encoded.split(separator: ",", omittingEmptySubsequences: false) {
            let trimmed = segment.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty { continue }
            let parts = trimmed.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
            let id = String(parts[0])
            let level: Float
            if parts.count > 1, let parsed = Float(parts[1]) {
                level = max(0.0, min(1.0, parsed))
            } else {
                level = defaultLevel
            }
            levelsById[id] = level
        }

        let mix = allSounds
            .filter { levelsById[$0.id] != nil }
            .prefix(maxActiveSounds)
            .map { ActiveSound(sound: $0, level: levelsById[$0.id] ?? defaultLevel) }

        if mix.isEmpty, let first = allSounds.first {
            return [ActiveSound(sound: first, level: defaultLevel)]
        }
        return Array(mix)
    }

    /// Emits ids in catalogue order, guaranteeing canonical deterministic strings.
    public static func encode(_ mix: [ActiveSound], withLevels: Bool) -> String {
        mix.map { active in
            if withLevels {
                return "\(active.sound.id):\(String(format: "%.2f", active.level))"
            } else {
                return active.sound.id
            }
        }.joined(separator: ",")
    }
}
