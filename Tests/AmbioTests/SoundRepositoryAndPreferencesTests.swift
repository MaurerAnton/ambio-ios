// SPDX-License-Identifier: AGPL-3.0-only
import XCTest
@testable import AmbioCore

@MainActor
final class SoundRepositoryAndPreferencesTests: XCTestCase {

    private var defaults: UserDefaults!
    private var suiteName: String!

    override func setUp() {
        super.setUp()
        suiteName = "ambio.tests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)!
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        suiteName = nil
        super.tearDown()
    }

    private func makeRepository(
        lastMix: String = "rain",
        breakMix: String? = nil
    ) -> (SoundRepository, UserDefaultsPreferencesRepository) {
        let prefs = UserDefaultsPreferencesRepository(defaults: defaults, keyPrefix: "test.")
        prefs.setLastMix(encoded: lastMix)
        if let breakMix {
            prefs.setBreakMix(encoded: breakMix)
        }
        let repo = SoundRepository(preferencesRepository: prefs)
        return (repo, prefs)
    }

    // MARK: - Complete Port of upstream 26 SoundRepositoryImplTest cases

    func testMixComesFromStoredPreferenceBeforeAnyToggle() {
        let (repo, _) = makeRepository(lastMix: "forest")
        XCTAssertEqual(repo.getActiveMix(slot: .focus).map(\.sound.id), ["forest"])
    }

    func testStoredMultiSoundMixRestoredWithLevels() {
        let (repo, _) = makeRepository(lastMix: "rain:1.00,ocean:0.40")
        let mix = repo.getActiveMix(slot: .focus)
        XCTAssertEqual(mix.map(\.sound.id), ["rain", "ocean"])
        XCTAssertEqual(mix.map(\.level), [1.0, 0.4])
    }

    func testActivatingSoundAddsToMix() {
        let (repo, _) = makeRepository(lastMix: "rain")
        repo.setSoundActive("cave", active: true, slot: .focus)
        XCTAssertEqual(repo.getActiveMix(slot: .focus).map(\.sound.id), ["rain", "cave"])
    }

    func testDeactivatingSoundRemovesFromMix() {
        let (repo, _) = makeRepository(lastMix: "rain,cave")
        repo.setSoundActive("rain", active: false, slot: .focus)
        XCTAssertEqual(repo.getActiveMix(slot: .focus).map(\.sound.id), ["cave"])
    }

    func testDeactivatingLastActiveSoundDoesNothing() {
        let (repo, _) = makeRepository(lastMix: "rain")
        repo.setSoundActive("rain", active: false, slot: .focus)
        XCTAssertEqual(repo.getActiveMix(slot: .focus).map(\.sound.id), ["rain"])
    }

    func testSettingLevelChangesOnlyTargetSound() {
        let (repo, _) = makeRepository(lastMix: "rain,ocean")
        repo.setSoundLevel("ocean", level: 0.25, slot: .focus)
        let mix = repo.getActiveMix(slot: .focus)
        XCTAssertEqual(mix.first { $0.sound.id == "ocean" }?.level, 0.25)
        XCTAssertEqual(mix.first { $0.sound.id == "rain" }?.level, 1.0)
    }

    func testLevelClampedIntoZeroToOne() {
        let (repo, _) = makeRepository(lastMix: "rain")
        repo.setSoundLevel("rain", level: 4.0, slot: .focus)
        XCTAssertEqual(repo.getActiveMix(slot: .focus)[0].level, 1.0)
        repo.setSoundLevel("rain", level: -3.0, slot: .focus)
        XCTAssertEqual(repo.getActiveMix(slot: .focus)[0].level, 0.0)
    }

    func testActivatingUnknownSoundDoesNothing() {
        let (repo, _) = makeRepository(lastMix: "rain")
        repo.setSoundActive("not_a_sound", active: true, slot: .focus)
        XCTAssertEqual(repo.getActiveMix(slot: .focus).map(\.sound.id), ["rain"])
    }

    func testEveryChangeWrittenBackWithLevels() {
        let (repo, prefs) = makeRepository(lastMix: "rain")
        repo.setSoundActive("cave", active: true, slot: .focus)
        XCTAssertEqual(prefs.preferences.lastMix, "rain:1.00,cave:1.00")
    }

    func testAtMostThreeSoundsActiveAtOnce() {
        let (repo, _) = makeRepository(lastMix: "rain")
        for id in ["fireplace", "forest", "ocean", "cave"] {
            repo.setSoundActive(id, active: true, slot: .focus)
        }
        let mix = repo.getActiveMix(slot: .focus)
        XCTAssertEqual(mix.count, 3)
        XCTAssertEqual(mix.map(\.sound.id), ["rain", "fireplace", "forest"])
    }

    func testActivatingFourthSoundDoesNothingWithCatalogueEarlierSound() {
        let (repo, _) = makeRepository(lastMix: "fireplace,forest,ocean")
        repo.setSoundActive("rain", active: true, slot: .focus)
        let mix = repo.getActiveMix(slot: .focus)
        XCTAssertEqual(mix.count, 3)
        XCTAssertEqual(mix.map(\.sound.id), ["fireplace", "forest", "ocean"])
    }

    func testSoundAlreadyInFullMixCanStillBeDeactivated() {
        let (repo, _) = makeRepository(lastMix: "rain,fireplace,forest")
        repo.setSoundActive("forest", active: false, slot: .focus)
        XCTAssertEqual(repo.getActiveMix(slot: .focus).map(\.sound.id), ["rain", "fireplace"])
    }

    func testSettingLevelInFullMixStillWorks() {
        let (repo, _) = makeRepository(lastMix: "rain,fireplace,forest")
        repo.setSoundLevel("fireplace", level: 0.4, slot: .focus)
        XCTAssertEqual(
            repo.getActiveMix(slot: .focus).first { $0.sound.id == "fireplace" }?.level,
            0.4
        )
    }

    func testSwappingOneSoundForAnotherWorksAtCeiling() {
        let (repo, _) = makeRepository(lastMix: "rain,fireplace,forest")
        repo.setSoundActive("forest", active: false, slot: .focus)
        repo.setSoundActive("ocean", active: true, slot: .focus)
        XCTAssertEqual(repo.getActiveMix(slot: .focus).map(\.sound.id), ["rain", "fireplace", "ocean"])
    }

    func testBreakSlotReadsFocusMixUntilEdited() {
        let (repo, _) = makeRepository(lastMix: "rain:1.00,ocean:0.40")
        let breakMix = repo.getActiveMix(slot: .break)
        XCTAssertEqual(breakMix.map(\.sound.id), ["rain", "ocean"])
        XCTAssertEqual(breakMix.map(\.level), [1.0, 0.4])
    }

    func testStoredBreakMixWinsOverFocusMix() {
        let (repo, _) = makeRepository(lastMix: "rain", breakMix: "cave")
        XCTAssertEqual(repo.getActiveMix(slot: .break).map(\.sound.id), ["cave"])
        XCTAssertEqual(repo.getActiveMix(slot: .focus).map(\.sound.id), ["rain"])
    }

    func testEditingBreakSlotWritesBreakKeyAndLeavesFocusAlone() {
        let (repo, prefs) = makeRepository(lastMix: "rain")
        repo.setSoundActive("cave", active: true, slot: .break)
        XCTAssertEqual(repo.getActiveMix(slot: .break).map(\.sound.id), ["rain", "cave"])
        XCTAssertEqual(repo.getActiveMix(slot: .focus).map(\.sound.id), ["rain"])
        XCTAssertEqual(prefs.preferences.breakMix, "rain:1.00,cave:1.00")
        XCTAssertEqual(prefs.preferences.lastMix, "rain")
    }

    func testLevelSetOnBreakSlotDoesNotTouchFocusSlot() {
        let (repo, _) = makeRepository(lastMix: "rain,ocean")
        repo.setSoundLevel("ocean", level: 0.3, slot: .break)
        XCTAssertEqual(repo.getActiveMix(slot: .break).first { $0.sound.id == "ocean" }?.level, 0.3)
        XCTAssertEqual(repo.getActiveMix(slot: .focus).first { $0.sound.id == "ocean" }?.level, 1.0)
    }

    func testBreakSlotKeepsNeverEmptyInvariant() {
        let (repo, _) = makeRepository(lastMix: "rain")
        repo.setSoundActive("rain", active: false, slot: .break)
        XCTAssertEqual(repo.getActiveMix(slot: .break).map(\.sound.id), ["rain"])
    }

    func testBreakSlotKeepsThreeSoundCeiling() {
        let (repo, _) = makeRepository(lastMix: "rain,ocean,cave")
        repo.setSoundActive("wind", active: true, slot: .break)
        XCTAssertEqual(repo.getActiveMix(slot: .break).count, 3)
    }

    func testFailedFocusWriteRollsBackOverride() {
        let (repo, prefs) = makeRepository(lastMix: "rain")
        repo.simulatedWriteError = NSError(domain: "test", code: 1)
        repo.setSoundActive("cave", active: true, slot: .focus)
        XCTAssertEqual(repo.getActiveMix(slot: .focus).map(\.sound.id), ["rain"])
        XCTAssertEqual(prefs.preferences.lastMix, "rain")
    }

    func testFailedBreakWriteRollsBackOnlyBreakOverride() {
        let (repo, prefs) = makeRepository(lastMix: "rain")
        repo.simulatedWriteError = NSError(domain: "test", code: 1)
        repo.setSoundActive("cave", active: true, slot: .break)
        XCTAssertEqual(repo.getActiveMix(slot: .break).map(\.sound.id), ["rain"])
        XCTAssertNil(prefs.preferences.breakMix)
    }

    func testEverySoundHasUniqueGlowNamedAfterIt() {
        let (repo, _) = makeRepository()
        let sounds = repo.getAllSounds()
        XCTAssertEqual(Set(sounds.map(\.glow)).count, SoundGlow.allCases.count)
        for sound in sounds {
            XCTAssertEqual(sound.glow.rawValue, sound.id.uppercased())
        }
    }

    func testApplyEncodedMixReplacesSlotRespectingCeiling() {
        let (repo, _) = makeRepository(lastMix: "rain")
        repo.applyMix("fireplace:0.90,wind:0.45,ocean:0.80,cave:0.50", slot: .focus)
        let mix = repo.getActiveMix(slot: .focus)
        XCTAssertEqual(mix.map(\.sound.id), ["fireplace", "ocean", "cave"])
        XCTAssertEqual(mix.count, 3)
    }

    // MARK: - Preferences, Session & SavedMix Persistence Tests

    func testPreferencesPersistRoundTripAcrossFreshInstances() {
        let prefs1 = UserDefaultsPreferencesRepository(defaults: defaults, keyPrefix: "persist.")
        prefs1.setLastMix(encoded: "rain:0.80,cafe:0.60")
        prefs1.setBreakMix(encoded: "forest:0.70")
        prefs1.setVolume(volume: 0.55)
        prefs1.setLastTimerMinutes(minutes: 45)
        prefs1.setBreakMinutes(minutes: 10)
        prefs1.setLastMode(mode: .ambient)
        prefs1.setSleepMinutes(minutes: 30)
        prefs1.setHapticsEnabled(enabled: false)
        prefs1.setChimeEnabled(enabled: false)
        prefs1.setEffectsEnabled(enabled: false)
        prefs1.setBreakSoundEnabled(enabled: true)
        let customPlan = SessionPlan(steps: [.focus(minutes: 40), .break(minutes: 10)], repeatPlan: true)
        prefs1.setSessionPlan(plan: customPlan)

        let prefs2 = UserDefaultsPreferencesRepository(defaults: defaults, keyPrefix: "persist.")
        XCTAssertEqual(prefs2.preferences.lastMix, "rain:0.80,cafe:0.60")
        XCTAssertEqual(prefs2.preferences.breakMix, "forest:0.70")
        XCTAssertEqual(prefs2.preferences.volume, 0.55, accuracy: 0.001)
        XCTAssertEqual(prefs2.preferences.lastTimerMinutes, 45)
        XCTAssertEqual(prefs2.preferences.breakMinutes, 10)
        XCTAssertEqual(prefs2.preferences.lastMode, .ambient)
        XCTAssertEqual(prefs2.preferences.sleepMinutes, 30)
        XCTAssertFalse(prefs2.preferences.hapticsEnabled)
        XCTAssertFalse(prefs2.preferences.chimeEnabled)
        XCTAssertFalse(prefs2.preferences.effectsEnabled)
        XCTAssertTrue(prefs2.preferences.breakSoundEnabled)
        XCTAssertEqual(prefs2.preferences.sessionPlan, customPlan)
    }

    func testSessionRepositoryPersistsAndComputesStats() {
        let tmpURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("ambio_session_test_\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: tmpURL) }

        let repo1 = SessionRepository(storageURL: tmpURL)
        repo1.saveSession(Session(soundId: "rain,cafe", durationMinutes: 25, completedAt: 1000, wasCompleted: true))
        repo1.saveSession(Session(soundId: "forest", durationMinutes: 50, completedAt: 2000, wasCompleted: true))
        repo1.saveSession(Session(soundId: "ocean", durationMinutes: 10, completedAt: 3000, wasCompleted: false))

        XCTAssertEqual(repo1.getAllSessions().count, 3)
        XCTAssertEqual(repo1.getAllSessions().first?.completedAt, 3000) // newest first
        XCTAssertEqual(repo1.getTotalFocusMinutes(), 85)
        XCTAssertEqual(repo1.getCompletedSessionCount(), 2)

        // Reload from disk
        let repo2 = SessionRepository(storageURL: tmpURL)
        XCTAssertEqual(repo2.getAllSessions().count, 3)
        XCTAssertEqual(repo2.getTotalFocusMinutes(), 85)

        let firstId = repo2.getAllSessions().first!.id
        repo2.deleteSession(id: firstId)
        XCTAssertEqual(repo2.getAllSessions().count, 2)
    }

    func testSavedMixRepositorySupportsBuiltInsCRUDAndRestore() {
        let suite = "ambio.savedmix.tests.\(UUID().uuidString)"
        let mixDefaults = UserDefaults(suiteName: suite)!
        defer { mixDefaults.removePersistentDomain(forName: suite) }
        let tmpURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("ambio_mix_test_\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: tmpURL) }

        let repo = SavedMixRepository(storageURL: tmpURL, defaults: mixDefaults)
        let initial = repo.loadAll()
        XCTAssertEqual(initial.count, SavedMix.builtInPresets.count)

        let created = repo.save(name: "  Deep Work  ", encodedMix: "rain:0.80,brown_noise:0.50")
        XCTAssertEqual(created.name, "Deep Work")
        XCTAssertEqual(repo.loadAll().count, SavedMix.builtInPresets.count + 1)

        XCTAssertTrue(repo.rename(id: created.id, newName: "Ultra Focus"))
        XCTAssertTrue(repo.loadAll().contains { $0.id == created.id && $0.name == "Ultra Focus" })
        XCTAssertFalse(repo.rename(id: created.id, newName: "   "))

        XCTAssertTrue(repo.delete(id: created.id))
        XCTAssertFalse(repo.loadAll().contains { $0.id == created.id })

        let builtInId = SavedMix.builtInPresets[0].id
        XCTAssertTrue(repo.delete(id: builtInId))
        XCTAssertFalse(repo.loadAll().contains { $0.id == builtInId })
        repo.restoreBuiltInPresets()
        XCTAssertEqual(repo.loadAll().count, SavedMix.builtInPresets.count)
    }

    func testBackupServiceRoundTripAndValidation() throws {
        let prefs = UserPreferences(
            lastMix: "rain:0.8,cafe:0.6",
            volume: 0.65,
            lastTimerMinutes: 30,
            breakMinutes: 8,
            sessionPlan: .quick(focusMinutes: 30, breakMinutes: 8),
            lastMode: .ambient,
            sleepMinutes: 15,
            hapticsEnabled: true,
            chimeEnabled: false,
            effectsEnabled: true,
            breakSoundEnabled: true
        )
        let saved = [SavedMix(name: "Test", encodedMix: "ocean:0.9,wind:0.5")]
        let sessions = [Session(id: 1, soundId: "ocean", durationMinutes: 30, completedAt: 123456, wasCompleted: true)]

        let data = try BackupService.exportBundle(preferences: prefs, savedMixes: saved, sessions: sessions)
        let decoded = try BackupService.decodeBundle(from: data)
        try BackupService.validateMixes(in: decoded)

        XCTAssertEqual(decoded.preferences.toUserPreferences(), prefs)
        XCTAssertEqual(decoded.savedMixes.count, 1)
        XCTAssertEqual(decoded.sessions.count, 1)

        XCTAssertThrowsError(try BackupService.decodeBundle(from: Data("not json".utf8))) { err in
            XCTAssertEqual(err as? BackupError, .corruptedData)
        }
    }
}
