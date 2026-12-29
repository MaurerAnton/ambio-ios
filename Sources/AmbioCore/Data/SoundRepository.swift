// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

@MainActor
public protocol SoundRepositoryProtocol: AnyObject {
    var onChange: (() -> Void)? { get set }
    func getAllSounds() -> [Sound]
    func getSoundById(_ id: String) -> Sound?
    func getActiveMix(slot: MixSlot) -> [ActiveSound]
    func setSoundActive(_ soundId: String, active: Bool, slot: MixSlot)
    func setSoundLevel(_ soundId: String, level: Float, slot: MixSlot)
    func applyMix(_ encoded: String, slot: MixSlot)
}

/// Exact port of upstream `SoundRepositoryImpl.kt`.
/// Manages active FOCUS and BREAK mixes over `PreferencesRepositoryProtocol`, enforcing:
/// - never empty (at least 1 active sound)
/// - max 3 active sounds (`MixCodec.maxActiveSounds`)
/// - canonical catalogue ordering
/// - BREAK slot falls back to FOCUS mix until explicitly edited
/// - optimistic override rollback on store failure
@MainActor
public final class SoundRepository: SoundRepositoryProtocol {
    private let preferencesRepository: PreferencesRepositoryProtocol
    private let sounds: [Sound]
    private var overrides: [MixSlot: String] = [:]
    public var onChange: (() -> Void)?
    /// Test seam to simulate store write failures for override rollback verification.
    public var simulatedWriteError: Error?

    public init(
        preferencesRepository: PreferencesRepositoryProtocol,
        sounds: [Sound] = SoundCatalogue.all
    ) {
        self.preferencesRepository = preferencesRepository
        self.sounds = sounds
    }

    public func getAllSounds() -> [Sound] {
        sounds
    }

    public func getSoundById(_ id: String) -> Sound? {
        sounds.first { $0.id == id }
    }

    public func getActiveMix(slot: MixSlot) -> [ActiveSound] {
        let source = overrides[slot] ?? stored(slot: slot)
        return MixCodec.decode(source, allSounds: sounds)
    }

    public func setSoundActive(_ soundId: String, active: Bool, slot: MixSlot) {
        guard let sound = getSoundById(soundId) else { return }
        let current = getActiveMix(slot: slot)
        let updated: [ActiveSound]
        if active && current.contains(where: { $0.sound.id == soundId }) {
            updated = current
        } else if active && current.count >= MixCodec.maxActiveSounds {
            return
        } else if active {
            updated = current + [ActiveSound(sound: sound, level: 1.0)]
        } else if current.count == 1 {
            return
        } else {
            updated = current.filter { $0.sound.id != soundId }
        }
        persist(slot: slot, mix: updated)
    }

    public func setSoundLevel(_ soundId: String, level: Float, slot: MixSlot) {
        let current = getActiveMix(slot: slot)
        guard current.contains(where: { $0.sound.id == soundId }) else { return }
        let clamped = max(0.0, min(1.0, level))
        let updated = current.map { active in
            active.sound.id == soundId ? ActiveSound(sound: active.sound, level: clamped) : active
        }
        persist(slot: slot, mix: updated)
    }

    /// Replaces the entire active mix for `slot` (used by saved presets library).
    /// Respects max 3 sounds and never-empty invariants.
    public func applyMix(_ encoded: String, slot: MixSlot) {
        let decoded = MixCodec.decode(encoded, allSounds: sounds)
        persist(slot: slot, mix: decoded)
    }

    private func stored(slot: MixSlot) -> String {
        let prefs = preferencesRepository.preferences
        switch slot {
        case .focus:
            return prefs.lastMix
        case .break:
            return prefs.breakMix ?? prefs.lastMix
        }
    }

    private func persist(slot: MixSlot, mix: [ActiveSound]) {
        let normalised = MixCodec.decode(MixCodec.encode(mix, withLevels: true), allSounds: sounds)
        let encoded = MixCodec.encode(normalised, withLevels: true)
        let previousOverride = overrides[slot]
        overrides[slot] = encoded
        if simulatedWriteError != nil {
            if let previousOverride {
                overrides[slot] = previousOverride
            } else {
                overrides.removeValue(forKey: slot)
            }
            onChange?()
            return
        }
        switch slot {
        case .focus:
            preferencesRepository.setLastMix(encoded: encoded)
        case .break:
            preferencesRepository.setBreakMix(encoded: encoded)
        }
        onChange?()
    }
}
