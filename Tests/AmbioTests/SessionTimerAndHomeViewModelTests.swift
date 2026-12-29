// SPDX-License-Identifier: AGPL-3.0-only
import XCTest
@testable import AmbioCore

@MainActor
final class SessionTimerAndHomeViewModelTests: XCTestCase {

    private final class FakeClock {
        var now: Date = Date(timeIntervalSince1970: 1_700_000_000)
        func advance(seconds: TimeInterval) {
            now = now.addingTimeInterval(seconds)
        }
    }

    private struct Harness {
        let clock: FakeClock
        let prefs: UserDefaultsPreferencesRepository
        let soundRepo: SoundRepository
        let sessionRepo: SessionRepository
        let timerRepo: TimerRepository
        let runner: SessionRunner
        let engine: MockAudioEngine
        let chime: MockChimePlayer
        let haptic: MockHapticManager
        let notifications: MockNotificationScheduler
        let viewModel: HomeViewModel
        let settingsVM: SettingsViewModel
        let statsVM: StatsViewModel
    }

    private var defaultsSuite: String!
    private var defaults: UserDefaults!
    private var tmpSessionURL: URL!

    override func setUp() {
        super.setUp()
        defaultsSuite = "ambio.vm.tests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: defaultsSuite)!
        tmpSessionURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("ambio_vm_\(UUID().uuidString).json")
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: defaultsSuite)
        try? FileManager.default.removeItem(at: tmpSessionURL)
        defaults = nil
        defaultsSuite = nil
        tmpSessionURL = nil
        super.tearDown()
    }

    private func makeHarness(lastMix: String = "rain", lastMode: AppMode = .timer, breakSound: Bool = false) -> Harness {
        let clock = FakeClock()
        let prefs = UserDefaultsPreferencesRepository(defaults: defaults, keyPrefix: "vm.")
        prefs.setLastMix(encoded: lastMix)
        prefs.setLastMode(mode: lastMode)
        prefs.setBreakSoundEnabled(enabled: breakSound)
        let soundRepo = SoundRepository(preferencesRepository: prefs)
        let sessionRepo = SessionRepository(storageURL: tmpSessionURL)
        let timerRepo = TimerRepository(now: { clock.now })
        let runner = SessionRunner(timerRepository: timerRepo)
        let engine = MockAudioEngine()
        let chime = MockChimePlayer()
        let haptic = MockHapticManager()
        let notifications = MockNotificationScheduler()
        let saveUC = SaveSessionUseCase(sessionRepository: sessionRepo, nowMs: { Int64(clock.now.timeIntervalSince1970 * 1000) })

        let homeVM = HomeViewModel(
            soundRepository: soundRepo,
            timerRepository: timerRepo,
            sessionRunner: runner,
            preferencesRepository: prefs,
            saveSessionUseCase: saveUC,
            hapticManager: haptic,
            audioEngine: engine,
            chimePlayer: chime,
            chimeRepository: ChimeRepository(),
            notificationScheduler: notifications
        )
        let settingsVM = SettingsViewModel(preferencesRepository: prefs)
        let statsVM = StatsViewModel(sessionRepository: sessionRepo, soundRepository: soundRepo)

        return Harness(
            clock: clock,
            prefs: prefs,
            soundRepo: soundRepo,
            sessionRepo: sessionRepo,
            timerRepo: timerRepo,
            runner: runner,
            engine: engine,
            chime: chime,
            haptic: haptic,
            notifications: notifications,
            viewModel: homeVM,
            settingsVM: settingsVM,
            statsVM: statsVM
        )
    }

    // MARK: - TimerRepository & SessionRunner Tests

    func testTimerRepositoryCountsDownPausesResumesAndCompletes() {
        let clock = FakeClock()
        let repo = TimerRepository(now: { clock.now })

        repo.startTimer(durationMs: 60_000)
        XCTAssertEqual(repo.timerState, .running(remainingMs: 60_000, totalMs: 60_000, isBreak: false))

        clock.advance(seconds: 15)
        repo.tick()
        XCTAssertEqual(repo.timerState, .running(remainingMs: 45_000, totalMs: 60_000, isBreak: false))

        repo.pauseTimer()
        XCTAssertEqual(repo.timerState, .paused(remainingMs: 45_000, totalMs: 60_000))

        clock.advance(seconds: 30) // time passes while paused; remaining stays 45s
        repo.tick()
        XCTAssertEqual(repo.timerState, .paused(remainingMs: 45_000, totalMs: 60_000))

        repo.resumeTimer()
        XCTAssertEqual(repo.timerState, .running(remainingMs: 45_000, totalMs: 60_000, isBreak: false))

        clock.advance(seconds: 45)
        repo.tick()
        XCTAssertEqual(repo.timerState, .completed(wasBreak: false))

        repo.resetTimer()
        XCTAssertEqual(repo.timerState, .idle)
    }

    func testSessionRunnerRunsFullPlanToCompletionAndRecordsEvents() {
        let clock = FakeClock()
        let timerRepo = TimerRepository(now: { clock.now })
        let runner = SessionRunner(timerRepository: timerRepo)
        let plan = SessionPlan(steps: [.focus(minutes: 1), .break(minutes: 1)], repeatPlan: false)

        runner.start(plan: plan)
        XCTAssertEqual(runner.progress?.stepIndex, 0)
        XCTAssertEqual(runner.progress?.step, .focus(minutes: 1))
        XCTAssertEqual(runner.consumeEvents(), [.stepStarted(step: .focus(minutes: 1), stepIndex: 0)])

        // Finish focus step
        clock.advance(seconds: 60)
        timerRepo.tick()
        runner.handleTimerCompleted(timerRepo.timerState)
        let events1 = runner.consumeEvents()
        XCTAssertEqual(events1, [
            .stepCompleted(step: .focus(minutes: 1), stepIndex: 0),
            .stepStarted(step: .break(minutes: 1), stepIndex: 1)
        ])
        XCTAssertEqual(runner.progress?.stepIndex, 1)
        XCTAssertEqual(runner.progress?.step, .break(minutes: 1))

        // Finish break step -> PlanCompleted
        clock.advance(seconds: 60)
        timerRepo.tick()
        runner.handleTimerCompleted(timerRepo.timerState)
        let events2 = runner.consumeEvents()
        XCTAssertEqual(events2, [.planCompleted(lastStep: .break(minutes: 1))])
        XCTAssertNil(runner.progress)
        XCTAssertEqual(timerRepo.timerState, .idle)
    }

    func testSessionRunnerLoopsPlanIncrementingLap() {
        let clock = FakeClock()
        let timerRepo = TimerRepository(now: { clock.now })
        let runner = SessionRunner(timerRepository: timerRepo)
        let plan = SessionPlan(steps: [.focus(minutes: 5)], repeatPlan: true)

        runner.start(plan: plan)
        _ = runner.consumeEvents()
        clock.advance(seconds: 300)
        timerRepo.tick()
        runner.handleTimerCompleted(timerRepo.timerState)

        XCTAssertEqual(runner.progress?.lap, 1)
        XCTAssertEqual(runner.progress?.stepIndex, 0)
        XCTAssertEqual(runner.consumeEvents().first, .stepCompleted(step: .focus(minutes: 5), stepIndex: 0))
    }

    // MARK: - HomeViewModel Comprehensive Tests

    func testInitialStateLoadsCatalogueAndConnectedAudioService() {
        let h = makeHarness(lastMix: "rain:0.80,ocean:0.50")
        XCTAssertEqual(h.viewModel.uiState.availableSounds.count, 12)
        XCTAssertEqual(h.viewModel.uiState.mode, .timer)
        XCTAssertEqual(h.viewModel.uiState.selectedPreset, .focus25)
        XCTAssertEqual(h.viewModel.uiState.timerState, .idle)
        XCTAssertTrue(h.viewModel.uiState.isServiceConnected)
        XCTAssertEqual(h.viewModel.uiState.focusMix.map(\.sound.id), ["rain", "ocean"])
        XCTAssertFalse(h.viewModel.uiState.showSoundPicker)
    }

    func testTimerModePlayPauseResumeAndReset() {
        let h = makeHarness(lastMix: "rain")
        h.viewModel.onEvent(.playPause)

        XCTAssertTrue(h.viewModel.uiState.isPlaying)
        XCTAssertTrue(h.engine.isPlaying)
        XCTAssertEqual(h.viewModel.uiState.timerState, .running(remainingMs: 25 * 60_000, totalMs: 25 * 60_000, isBreak: false))
        XCTAssertTrue(h.haptic.actions.contains("heavyClick"))
        XCTAssertTrue(h.notifications.requestedAuth)

        // Pause
        h.viewModel.onEvent(.playPause)
        XCTAssertFalse(h.viewModel.uiState.isPlaying)
        XCTAssertFalse(h.engine.isPlaying)
        XCTAssertTrue(h.viewModel.uiState.timerState.isPaused)

        // Resume
        h.viewModel.onEvent(.playPause)
        XCTAssertTrue(h.viewModel.uiState.isPlaying)
        XCTAssertTrue(h.viewModel.uiState.timerState.isRunning)

        // Reset
        h.viewModel.onEvent(.reset)
        XCTAssertEqual(h.viewModel.uiState.timerState, .idle)
        XCTAssertFalse(h.viewModel.uiState.isPlaying)
        XCTAssertNil(h.viewModel.uiState.sessionProgress)
    }

    func testCompletingFocusStepPlaysTimerChimeAndRecordsSession() {
        let h = makeHarness(lastMix: "rain,cafe")
        h.viewModel.onEvent(.playPause)

        // Advance 25 min -> focus completes, break starts
        h.clock.advance(seconds: 25 * 60)
        h.viewModel.tickTimer()

        XCTAssertEqual(h.chime.playedChimes, [.timerChime])
        XCTAssertTrue(h.haptic.actions.contains("timerComplete"))
        XCTAssertEqual(h.sessionRepo.getAllSessions().count, 1)
        XCTAssertEqual(h.sessionRepo.getAllSessions()[0].soundId, "rain,cafe")
        XCTAssertEqual(h.sessionRepo.getAllSessions()[0].durationMinutes, 25)
        XCTAssertTrue(h.sessionRepo.getAllSessions()[0].wasCompleted)

        // Break with breakSound disabled stops audio
        XCTAssertEqual(h.viewModel.uiState.audibleSlot, .focus)
        XCTAssertFalse(h.engine.isPlaying)

        // Advance 5 min -> plan completes with success chime
        h.clock.advance(seconds: 5 * 60)
        h.viewModel.tickTimer()
        XCTAssertEqual(h.chime.playedChimes, [.timerChime, .successChime])
        XCTAssertNil(h.viewModel.uiState.sessionProgress)
    }

    func testBreakSoundEnabledPlaysBreakMixDuringBreak() {
        let h = makeHarness(lastMix: "rain", breakSound: true)
        h.soundRepo.setSoundActive("cave", active: true, slot: .break)
        h.viewModel.onEvent(.playPause)

        // Complete focus -> enters break
        h.clock.advance(seconds: 25 * 60)
        h.viewModel.tickTimer()

        XCTAssertEqual(h.viewModel.uiState.audibleSlot, .break)
        XCTAssertTrue(h.engine.isPlaying)
        XCTAssertEqual(h.engine.activeSoundIds, ["rain", "cave"])
        XCTAssertEqual(h.viewModel.uiState.activeMix.map(\.sound.id), ["rain", "cave"])
    }

    func testTogglingBreakSoundMidBreakUpdatesAudibilityAndResetsPickerSlotOff() {
        let h = makeHarness(lastMix: "rain")
        h.viewModel.onEvent(.playPause)
        h.clock.advance(seconds: 25 * 60)
        h.viewModel.tickTimer()
        XCTAssertFalse(h.engine.isPlaying) // silent break

        // Turn break sound on mid-break
        h.viewModel.onEvent(.setPickerSlot(.break))
        h.settingsVM.onBreakSoundChanged(enabled: true)
        XCTAssertEqual(h.viewModel.uiState.audibleSlot, .break)
        XCTAssertTrue(h.engine.isPlaying)

        // Turn off -> pickerSlot moves back to focus
        h.settingsVM.onBreakSoundChanged(enabled: false)
        XCTAssertEqual(h.viewModel.uiState.pickerSlot, .focus)
        XCTAssertEqual(h.viewModel.uiState.audibleSlot, .focus)
    }

    func testAmbientModePlayPauseAndSleepTimerCompletesSilently() {
        let h = makeHarness(lastMix: "ocean")
        h.viewModel.onEvent(.setMode(.ambient))
        XCTAssertEqual(h.viewModel.uiState.mode, .ambient)

        h.viewModel.onEvent(.setSleepMinutes(15))
        XCTAssertEqual(h.viewModel.uiState.sleepMinutes, 15)

        h.viewModel.onEvent(.playPause)
        XCTAssertTrue(h.viewModel.uiState.isPlaying)
        XCTAssertTrue(h.viewModel.uiState.timerState.isRunning)

        // Sleep timer reaches 0 -> stops audio silently with NO chime, NO haptic, NO recorded session
        h.clock.advance(seconds: 15 * 60)
        h.viewModel.tickTimer()
        XCTAssertFalse(h.viewModel.uiState.isPlaying)
        XCTAssertEqual(h.viewModel.uiState.timerState, .idle)
        XCTAssertTrue(h.chime.playedChimes.isEmpty)
        XCTAssertEqual(h.sessionRepo.getAllSessions().count, 0)
    }

    func testSoundTogglingAndLevelDraggingPushUpdatedMix() {
        let h = makeHarness(lastMix: "rain")
        h.viewModel.onEvent(.showSoundPicker)
        XCTAssertTrue(h.viewModel.uiState.showSoundPicker)

        let fire = SoundCatalogue.sound(byId: "fireplace")!
        h.viewModel.onEvent(.toggleSound(fire))
        XCTAssertEqual(h.viewModel.uiState.focusMix.map(\.sound.id), ["rain", "fireplace"])
        XCTAssertEqual(h.engine.activeSoundIds, ["rain", "fireplace"])

        h.viewModel.onEvent(.setSoundLevel(soundId: "fireplace", level: 0.4))
        XCTAssertEqual(h.viewModel.encodeCurrentFocusMix(), "rain:1.00,fireplace:0.40")
        XCTAssertEqual(h.engine.setMixHistory.last?.entries.first { $0.soundId == "fireplace" }?.level, 0.4)

        h.viewModel.onEvent(.soundLevelChangeFinished(soundId: "fireplace"))
        XCTAssertEqual(h.prefs.preferences.lastMix, "rain:1.00,fireplace:0.40")
    }

    func testMasterVolumeUpdatesEngineImmediatelyAndPersistsOnFinish() {
        let h = makeHarness(lastMix: "rain")
        h.viewModel.onEvent(.setVolume(0.35))
        XCTAssertEqual(h.engine.currentMasterVolume, 0.35, accuracy: 0.001)
        XCTAssertEqual(h.prefs.preferences.volume, 0.7, accuracy: 0.001) // not yet persisted

        h.viewModel.onEvent(.volumeChangeFinished)
        XCTAssertEqual(h.prefs.preferences.volume, 0.35, accuracy: 0.001)
    }

    func testPresetSelectionCustomMinutesAndPlanEditorDraftFlow() {
        let h = makeHarness()
        h.viewModel.onEvent(.selectPreset(.focus50))
        XCTAssertEqual(h.viewModel.uiState.selectedPreset, .focus50)
        XCTAssertEqual(h.viewModel.uiState.selectedMinutes, 50)
        XCTAssertEqual(h.prefs.preferences.lastTimerMinutes, 50)

        h.viewModel.onEvent(.selectPreset(.custom))
        h.viewModel.onEvent(.setCustomMinutes(35))
        h.viewModel.onEvent(.customMinutesChangeFinished)
        h.viewModel.onEvent(.setBreakMinutes(8))
        h.viewModel.onEvent(.breakMinutesChangeFinished)
        XCTAssertEqual(h.viewModel.uiState.selectedMinutes, 35)
        XCTAssertEqual(h.prefs.preferences.breakMinutes, 8)

        // Plan editor draft does not modify stored plan until saved
        h.viewModel.onEvent(.selectPreset(.plan))
        h.viewModel.onEvent(.showPlanEditor)
        XCTAssertNotNil(h.viewModel.uiState.planDraft)
        h.viewModel.onEvent(.addPlanStep)
        XCTAssertEqual(h.viewModel.uiState.planDraft?.steps.count, 3)
        h.viewModel.onEvent(.setPlanRowChoice(index: 3, choice: .loop))
        XCTAssertTrue(h.viewModel.uiState.planDraft?.repeatPlan ?? false)
        h.viewModel.onEvent(.savePlan)
        XCTAssertNil(h.viewModel.uiState.planDraft)
        XCTAssertEqual(h.viewModel.uiState.sessionPlan.steps.count, 3)
        XCTAssertTrue(h.viewModel.uiState.sessionPlan.repeatPlan)
    }

    func testApplyingSavedPresetUpdatesFocusMixImmediately() {
        let h = makeHarness(lastMix: "rain")
        let preset = SavedMix(name: "Cozy", encodedMix: "fireplace:0.90,wind:0.45")
        h.viewModel.applySavedPreset(preset)
        XCTAssertEqual(h.viewModel.uiState.focusMix.map(\.sound.id), ["fireplace", "wind"])
        XCTAssertEqual(h.engine.activeSoundIds, ["fireplace", "wind"])
    }

    func testChimeAndHapticsDisabledRespectSettings() {
        let h = makeHarness(lastMix: "rain")
        h.settingsVM.onChimeChanged(enabled: false)
        h.settingsVM.onHapticsChanged(enabled: false)
        h.viewModel.onEvent(.playPause)

        h.clock.advance(seconds: 25 * 60)
        h.viewModel.tickTimer()

        XCTAssertTrue(h.chime.playedChimes.isEmpty)
        XCTAssertTrue(h.haptic.actions.isEmpty)
    }

    func testStatsViewModelAggregatesHistoryAndWeeklyPoints() {
        let h = makeHarness(lastMix: "rain")
        let nowDate = Date()
        let nowMs = Int64(nowDate.timeIntervalSince1970 * 1000)
        h.sessionRepo.saveSession(Session(soundId: "rain,cafe", durationMinutes: 25, completedAt: nowMs, wasCompleted: true))
        h.sessionRepo.saveSession(Session(soundId: "ocean", durationMinutes: 50, completedAt: nowMs - 86_400_000, wasCompleted: true))

        h.statsVM.reload()
        XCTAssertEqual(h.statsVM.uiState.totalFocusMinutes, 75)
        XCTAssertEqual(h.statsVM.uiState.completedSessionCount, 2)
        XCTAssertEqual(h.statsVM.uiState.sessions.first?.soundNames, ["Rain", "Café"])
        XCTAssertEqual(h.statsVM.uiState.insights.currentStreakDays, 2)
        XCTAssertEqual(h.statsVM.uiState.insights.longestSessionMinutes, 50)
        XCTAssertEqual(h.statsVM.uiState.insights.averageSessionMinutes, 38)

        let weekly = h.statsVM.weeklyFocusPoints(referenceDate: nowDate)
        XCTAssertEqual(weekly.count, 7)
        XCTAssertEqual(weekly.reduce(0) { $0 + $1.minutes }, 75)

        let idToDelete = h.statsVM.uiState.sessions[0].id
        h.statsVM.onDeleteSession(id: idToDelete)
        XCTAssertEqual(h.statsVM.uiState.totalFocusMinutes, 50)
    }
}
