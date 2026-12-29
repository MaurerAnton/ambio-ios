// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// A user-saved soundscape preset (mix) with custom name and up to 3 active sounds & levels.
public struct SavedMix: Identifiable, Equatable, Hashable, Codable, Sendable {
    public let id: UUID
    public var name: String
    public var encodedMix: String
    public var isBuiltIn: Bool
    public var createdAt: Int64

    public init(
        id: UUID = UUID(),
        name: String,
        encodedMix: String,
        isBuiltIn: Bool = false,
        createdAt: Int64 = Int64(Date().timeIntervalSince1970 * 1000)
    ) {
        self.id = id
        self.name = name
        self.encodedMix = encodedMix
        self.isBuiltIn = isBuiltIn
        self.createdAt = createdAt
    }

    public func decodedSounds() -> [ActiveSound] {
        MixCodec.decode(encodedMix)
    }

    /// Built-in curated soundscape presets inspired by Ambio's signature blends.
    public static let builtInPresets: [SavedMix] = [
        SavedMix(
            id: UUID(uuidString: "11111111-1111-4111-8111-111111111111")!,
            name: "Rainy Café",
            encodedMix: "rain:0.85,cafe:0.65",
            isBuiltIn: true,
            createdAt: 0
        ),
        SavedMix(
            id: UUID(uuidString: "22222222-2222-4222-8222-222222222222")!,
            name: "Cozy Fireplace",
            encodedMix: "fireplace:0.90,wind:0.45",
            isBuiltIn: true,
            createdAt: 1000
        ),
        SavedMix(
            id: UUID(uuidString: "33333333-3333-4333-8333-333333333333")!,
            name: "Forest Retreat",
            encodedMix: "forest:0.80,birds:0.60,stream:0.50",
            isBuiltIn: true,
            createdAt: 2000
        ),
        SavedMix(
            id: UUID(uuidString: "44444444-4444-4444-8444-444444444444")!,
            name: "Deep Ocean",
            encodedMix: "ocean:0.90,stream:0.40,cave:0.30",
            isBuiltIn: true,
            createdAt: 3000
        ),
        SavedMix(
            id: UUID(uuidString: "55555555-5555-4555-8555-555555555555")!,
            name: "Night Crickets",
            encodedMix: "crickets:0.75,cave:0.50",
            isBuiltIn: true,
            createdAt: 4000
        ),
        SavedMix(
            id: UUID(uuidString: "66666666-6666-4666-8666-666666666666")!,
            name: "Pure Noise",
            encodedMix: "brown_noise:0.85,white_noise:0.25",
            isBuiltIn: true,
            createdAt: 5000
        )
    ]
}

/// Protocol mirroring upstream `PreferencesRepository`.
@MainActor
public protocol PreferencesRepositoryProtocol: AnyObject {
    var preferences: UserPreferences { get }
    var onPreferencesChanged: ((UserPreferences) -> Void)? { get set }
    func addObserver(_ handler: @escaping (UserPreferences) -> Void)
    func setLastMix(encoded: String)
    func setVolume(volume: Float)
    func setLastTimerMinutes(minutes: Int)
    func setBreakMinutes(minutes: Int)
    func setBreakMix(encoded: String)
    func setSessionPlan(plan: SessionPlan)
    func setBreakSoundEnabled(enabled: Bool)
    func setLastMode(mode: AppMode)
    func setSleepMinutes(minutes: Int)
    func setHapticsEnabled(enabled: Bool)
    func setChimeEnabled(enabled: Bool)
    func setEffectsEnabled(enabled: Bool)
}

/// UserDefaults-backed preferences repository mirroring upstream `PreferencesDataStore`.
public final class UserDefaultsPreferencesRepository: PreferencesRepositoryProtocol {
    private let defaults: UserDefaults
    private let prefix: String
    @MainActor public private(set) var preferences: UserPreferences
    @MainActor public var onPreferencesChanged: ((UserPreferences) -> Void)?
    @MainActor private var observers: [(UUID, (UserPreferences) -> Void)] = []

    public init(defaults: UserDefaults = .standard, keyPrefix: String = "ambio.") {
        self.defaults = defaults
        self.prefix = keyPrefix
        self.preferences = Self.load(from: defaults, prefix: keyPrefix)
    }

    @MainActor
    public func addObserver(_ handler: @escaping (UserPreferences) -> Void) {
        observers.append((UUID(), handler))
    }

    private static func load(from defaults: UserDefaults, prefix: String) -> UserPreferences {
        let lastMix = defaults.string(forKey: prefix + "last_sound_id") ?? "rain"
        let breakMix = defaults.string(forKey: prefix + "break_mix")
        let volume = defaults.object(forKey: prefix + "volume") != nil
            ? defaults.float(forKey: prefix + "volume")
            : 0.7
        let lastTimer = defaults.object(forKey: prefix + "last_timer_minutes") != nil
            ? defaults.integer(forKey: prefix + "last_timer_minutes")
            : 25
        let breakMinutes = defaults.object(forKey: prefix + "break_minutes") != nil
            ? defaults.integer(forKey: prefix + "break_minutes")
            : 5
        let planString = defaults.string(forKey: prefix + "session_plan")
        let plan = planString.map(PlanCodec.decode) ?? SessionPlan.defaultPlan
        let modeString = defaults.string(forKey: prefix + "last_mode") ?? AppMode.timer.rawValue
        let mode = AppMode(rawValue: modeString) ?? .timer
        let sleepMinutes = defaults.object(forKey: prefix + "sleep_minutes") != nil
            ? defaults.integer(forKey: prefix + "sleep_minutes")
            : 0
        let haptics = defaults.object(forKey: prefix + "haptics_enabled") != nil
            ? defaults.bool(forKey: prefix + "haptics_enabled")
            : true
        let chime = defaults.object(forKey: prefix + "chime_enabled") != nil
            ? defaults.bool(forKey: prefix + "chime_enabled")
            : true
        let effects = defaults.object(forKey: prefix + "effects_enabled") != nil
            ? defaults.bool(forKey: prefix + "effects_enabled")
            : true
        let breakSound = defaults.object(forKey: prefix + "break_sound_enabled") != nil
            ? defaults.bool(forKey: prefix + "break_sound_enabled")
            : false

        return UserPreferences(
            lastMix: lastMix,
            breakMix: breakMix,
            volume: volume,
            lastTimerMinutes: lastTimer,
            breakMinutes: breakMinutes,
            sessionPlan: plan,
            lastMode: mode,
            sleepMinutes: sleepMinutes,
            hapticsEnabled: haptics,
            chimeEnabled: chime,
            effectsEnabled: effects,
            breakSoundEnabled: breakSound
        )
    }

    @MainActor
    private func mutate(_ block: (inout UserPreferences) -> Void) {
        var updated = preferences
        block(&updated)
        preferences = updated
        onPreferencesChanged?(updated)
        for (_, handler) in observers {
            handler(updated)
        }
    }

    public func setLastMix(encoded: String) {
        defaults.set(encoded, forKey: prefix + "last_sound_id")
        mutate { $0.lastMix = encoded }
    }

    public func setVolume(volume: Float) {
        let clamped = max(0.0, min(1.0, volume))
        defaults.set(clamped, forKey: prefix + "volume")
        mutate { $0.volume = clamped }
    }

    public func setLastTimerMinutes(minutes: Int) {
        defaults.set(minutes, forKey: prefix + "last_timer_minutes")
        mutate { $0.lastTimerMinutes = minutes }
    }

    public func setBreakMinutes(minutes: Int) {
        defaults.set(minutes, forKey: prefix + "break_minutes")
        mutate { $0.breakMinutes = minutes }
    }

    public func setBreakMix(encoded: String) {
        defaults.set(encoded, forKey: prefix + "break_mix")
        mutate { $0.breakMix = encoded }
    }

    public func setSessionPlan(plan: SessionPlan) {
        defaults.set(PlanCodec.encode(plan), forKey: prefix + "session_plan")
        mutate { $0.sessionPlan = plan }
    }

    public func setBreakSoundEnabled(enabled: Bool) {
        defaults.set(enabled, forKey: prefix + "break_sound_enabled")
        mutate { $0.breakSoundEnabled = enabled }
    }

    public func setLastMode(mode: AppMode) {
        defaults.set(mode.rawValue, forKey: prefix + "last_mode")
        mutate { $0.lastMode = mode }
    }

    public func setSleepMinutes(minutes: Int) {
        defaults.set(minutes, forKey: prefix + "sleep_minutes")
        mutate { $0.sleepMinutes = minutes }
    }

    public func setHapticsEnabled(enabled: Bool) {
        defaults.set(enabled, forKey: prefix + "haptics_enabled")
        mutate { $0.hapticsEnabled = enabled }
    }

    public func setChimeEnabled(enabled: Bool) {
        defaults.set(enabled, forKey: prefix + "chime_enabled")
        mutate { $0.chimeEnabled = enabled }
    }

    public func setEffectsEnabled(enabled: Bool) {
        defaults.set(enabled, forKey: prefix + "effects_enabled")
        mutate { $0.effectsEnabled = enabled }
    }
}
