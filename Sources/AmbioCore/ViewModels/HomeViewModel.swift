// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

public struct HomeUiState: Equatable, Sendable {
    public var mode: AppMode = .timer
    public var focusMix: [ActiveSound] = []
    public var breakMix: [ActiveSound] = []
    /// The slot that plays, or would play, right now: BREAK only during a break with break sound on.
    public var audibleSlot: MixSlot = .focus
    /// The slot the picker edits. Independent of `audibleSlot`.
    public var pickerSlot: MixSlot = .focus
    public var availableSounds: [Sound] = []
    public var timerState: TimerState = .idle
    public var sessionProgress: SessionProgress? = nil
    public var selectedPreset: TimerPreset = .focus25
    public var customMinutes: Int = 25
    public var breakMinutes: Int = 5
    public var sleepMinutes: Int = 0
    public var sessionPlan: SessionPlan = .defaultPlan
    public var planDraft: SessionPlan? = nil
    public var volume: Float = 0.7
    public var isPlaying: Bool = false
    public var showSoundPicker: Bool = false
    public var isServiceConnected: Bool = false
    public var hapticsEnabled: Bool = true
    public var chimeEnabled: Bool = true
    public var effectsEnabled: Bool = true
    public var breakSoundEnabled: Bool = false

    public init() {}

    public func mixFor(slot: MixSlot) -> [ActiveSound] {
        slot == .break ? breakMix : focusMix
    }

    /// What sounds now, so the gradient, particles, and mix bar show what plays.
    public var activeMix: [ActiveSound] {
        mixFor(slot: audibleSlot)
    }

    /// What the picker shows.
    public var pickerMix: [ActiveSound] {
        mixFor(slot: pickerSlot)
    }

    /// What pressing play would run: quick presets are two-step plans, PLAN is the stored plan.
    public var planForStart: SessionPlan {
        switch selectedPreset {
        case .focus25:
            return SessionPlan.quick(focusMinutes: TimerPreset.focus25.focusMinutes, breakMinutes: breakMinutes)
        case .focus50:
            return SessionPlan.quick(focusMinutes: TimerPreset.focus50.focusMinutes, breakMinutes: breakMinutes)
        case .custom:
            return SessionPlan.quick(focusMinutes: customMinutes, breakMinutes: breakMinutes)
        case .plan:
            return sessionPlan
        }
    }

    /// The minutes the dial shows while idle: the first step of what would start.
    public var selectedMinutes: Int {
        planForStart.steps.first?.minutes ?? PlanStep.defaultFocusMinutes
    }

    public var activeGradient: MixGradient {
        let glows = activeMix.isEmpty ? [SoundGlow.rain] : activeMix.map(\.sound.glow)
        return gradientOf(glows: glows)
    }

    public var activePalette: AmbioPalette {
        let themes = activeMix.isEmpty ? [SoundTheme.rain] : activeMix.map(\.sound.theme)
        return mixPalettes(themes: themes)
    }

    public var mixTitle: String {
        HomeUiState.titleFor(mix: activeMix)
    }

    public static func titleFor(mix: [ActiveSound]) -> String {
        if mix.isEmpty { return "Rain" }
        if mix.count <= 2 {
            return mix.map(\.sound.name).joined(separator: " + ")
        }
        return "\(mix.count) sounds"
    }
}

public enum HomeEvent: Equatable, Sendable {
    case setMode(AppMode)
    case toggleSound(Sound)
    case setSoundLevel(soundId: String, level: Float)
    case soundLevelChangeFinished(soundId: String)
    case setPickerSlot(MixSlot)
    case selectPreset(TimerPreset)
    case setCustomMinutes(Int)
    case customMinutesChangeFinished
    case setBreakMinutes(Int)
    case breakMinutesChangeFinished
    case setSleepMinutes(Int)
    case setVolume(Float)
    case volumeChangeFinished
    case playPause
    case reset
    case showSoundPicker
    case hideSoundPicker
    case showPlanEditor
    case hidePlanEditor
    case setPlanRowChoice(index: Int, choice: PlanRowChoice)
    case setPlanStepMinutes(index: Int, minutes: Int)
    case addPlanStep
    case savePlan
}

/// Exact port of upstream `HomeViewModel.kt`, orchestrating Timer/Session, Mixer, AudioEngine,
/// Chimes, Haptics, Notifications, and Preferences.
@MainActor
public final class HomeViewModel {
    public private(set) var uiState: HomeUiState
    public var onStateChanged: ((HomeUiState) -> Void)?

    private let soundRepository: SoundRepositoryProtocol
    private let timerRepository: TimerRepositoryProtocol
    private let sessionRunner: SessionRunnerProtocol
    private let preferencesRepository: PreferencesRepositoryProtocol
    private let saveSessionUseCase: SaveSessionUseCase
    private let hapticManager: HapticManagerProtocol
    private let audioEngine: AudioEngineProtocol
    private let chimePlayer: ChimePlayerProtocol
    private let chimeRepository: ChimeRepositoryProtocol
    private let notificationScheduler: FocusNotificationSchedulerProtocol

    public init(
        soundRepository: SoundRepositoryProtocol,
        timerRepository: TimerRepositoryProtocol,
        sessionRunner: SessionRunnerProtocol,
        preferencesRepository: PreferencesRepositoryProtocol,
        saveSessionUseCase: SaveSessionUseCase,
        hapticManager: HapticManagerProtocol,
        audioEngine: AudioEngineProtocol,
        chimePlayer: ChimePlayerProtocol,
        chimeRepository: ChimeRepositoryProtocol,
        notificationScheduler: FocusNotificationSchedulerProtocol = MockNotificationScheduler()
    ) {
        self.soundRepository = soundRepository
        self.timerRepository = timerRepository
        self.sessionRunner = sessionRunner
        self.preferencesRepository = preferencesRepository
        self.saveSessionUseCase = saveSessionUseCase
        self.hapticManager = hapticManager
        self.audioEngine = audioEngine
        self.chimePlayer = chimePlayer
        self.chimeRepository = chimeRepository
        self.notificationScheduler = notificationScheduler
        self.uiState = HomeUiState()

        wireCallbacks()
        loadInitialData()
        observePreferences()
    }

    private func wireCallbacks() {
        timerRepository.onStateChanged = { [weak self] state in
            self?.handleTimerStateChanged(state)
        }
        soundRepository.onChange = { [weak self] in
            self?.reloadMixes()
        }
        preferencesRepository.onPreferencesChanged = { [weak self] prefs in
            self?.applyPreferences(prefs)
        }
    }

    private func loadInitialData() {
        uiState.availableSounds = soundRepository.getAllSounds()
        uiState.focusMix = soundRepository.getActiveMix(slot: .focus)
        uiState.breakMix = soundRepository.getActiveMix(slot: .break)
        audioEngine.connect()
        uiState.isServiceConnected = audioEngine.isConnected
        uiState.isPlaying = audioEngine.isPlaying
        pushMix()
    }

    private func reloadMixes() {
        let previousAudible = uiState.audibleSlot
        uiState.focusMix = soundRepository.getActiveMix(slot: .focus)
        uiState.breakMix = soundRepository.getActiveMix(slot: .break)
        if uiState.audibleSlot == .focus || uiState.audibleSlot == .break {
            pushMix()
        }
        _ = previousAudible
        notifyStateChanged()
    }

    private func observePreferences() {
        applyPreferences(preferencesRepository.preferences)
    }

    private func applyPreferences(_ prefs: UserPreferences) {
        let previous = uiState
        uiState.volume = prefs.volume
        uiState.mode = prefs.lastMode
        if prefs.lastTimerMinutes != 25 && prefs.lastTimerMinutes != 50 {
            uiState.customMinutes = prefs.lastTimerMinutes
        }
        uiState.breakMinutes = prefs.breakMinutes
        uiState.sleepMinutes = prefs.sleepMinutes
        uiState.sessionPlan = prefs.sessionPlan
        uiState.hapticsEnabled = prefs.hapticsEnabled
        uiState.chimeEnabled = prefs.chimeEnabled
        uiState.effectsEnabled = prefs.effectsEnabled
        uiState.breakSoundEnabled = prefs.breakSoundEnabled

        audioEngine.setVolume(prefs.volume)

        if previous.breakSoundEnabled != prefs.breakSoundEnabled {
            onBreakSoundToggled()
        } else {
            notifyStateChanged()
        }
    }

    private func pushMix() {
        let mix = uiState.activeMix
        if mix.isEmpty { return }
        let entries = mix.map {
            MixEntry(soundId: $0.sound.id, audioResourceName: $0.sound.audioResourceName, level: $0.level)
        }
        let colors = MixColors(gradient: gradientOf(glows: mix.map(\.sound.glow)))
        audioEngine.setMix(entries, title: HomeUiState.titleFor(mix: mix), colors: colors)
    }

    private func handleTimerStateChanged(_ state: TimerState) {
        uiState.timerState = state
        if state.isCompleted {
            if uiState.mode == .ambient && uiState.sessionProgress == nil {
                onAmbientSleepTimerCompleted()
            } else {
                sessionRunner.handleTimerCompleted(state)
                drainSessionEvents()
                uiState.timerState = timerRepository.timerState
            }
        }
        notifyStateChanged()
    }

    /// Ambient mode's sleep timer has no plan behind it: audio stops silently with no chime,
    /// haptic buzz, or history record, and the dial returns to Idle.
    private func onAmbientSleepTimerCompleted() {
        audioEngine.stop()
        uiState.isPlaying = false
        timerRepository.resetTimer()
        notificationScheduler.cancelPendingNotifications()
    }

    private func syncSessionProgress() {
        let newProgress = sessionRunner.progress
        let oldProgress = uiState.sessionProgress
        if oldProgress == newProgress { return }

        let wasAudible = uiState.audibleSlot
        uiState.sessionProgress = newProgress
        if newProgress == nil {
            if wasAudible == .break {
                audioEngine.stop()
                uiState.isPlaying = false
            }
            applyAudibility(step: nil)
        } else if let progress = newProgress {
            uiState.audibleSlot = audibleSlotFor(step: progress.step, breakSoundEnabled: uiState.breakSoundEnabled)
        }
    }

    private func drainSessionEvents() {
        syncSessionProgress()
        let events = sessionRunner.consumeEvents()
        for event in events {
            onSessionEvent(event)
        }
        syncSessionProgress()
    }

    private func onBreakSoundToggled() {
        if !uiState.breakSoundEnabled {
            uiState.pickerSlot = .focus
        }
        if uiState.timerState.isRunning {
            applyAudibility(step: uiState.sessionProgress?.step)
        } else {
            let slot = audibleSlotFor(
                step: uiState.sessionProgress?.step,
                breakSoundEnabled: uiState.breakSoundEnabled
            )
            uiState.audibleSlot = slot
            notifyStateChanged()
        }
    }

    public func onEvent(_ event: HomeEvent) {
        switch event {
        case let .setMode(mode):
            setMode(mode)
        case let .toggleSound(sound):
            toggleSound(sound)
        case let .setSoundLevel(soundId, level):
            setSoundLevel(soundId: soundId, level: level)
        case let .soundLevelChangeFinished(soundId):
            persistSoundLevel(soundId: soundId)
        case let .setPickerSlot(slot):
            setPickerSlot(slot)
        case let .selectPreset(preset):
            selectPreset(preset)
        case let .setCustomMinutes(minutes):
            setCustomMinutes(minutes)
        case .customMinutesChangeFinished:
            persistCustomMinutes()
        case let .setBreakMinutes(minutes):
            setBreakMinutes(minutes)
        case .breakMinutesChangeFinished:
            persistBreakMinutes()
        case let .setSleepMinutes(minutes):
            setSleepMinutes(minutes)
        case let .setVolume(volume):
            setVolume(volume, persist: false)
        case .volumeChangeFinished:
            persistVolume()
        case .playPause:
            playPause()
        case .reset:
            reset()
        case .showSoundPicker:
            showSoundPicker()
        case .hideSoundPicker:
            hideSoundPicker()
        case .showPlanEditor:
            showPlanEditor()
        case .hidePlanEditor:
            uiState.planDraft = nil
            notifyStateChanged()
        case let .setPlanRowChoice(index, choice):
            editDraft { $0.withRowChoice(index: index, choice: choice) }
        case let .setPlanStepMinutes(index, minutes):
            editDraft { $0.withStepMinutes(index: index, minutes: minutes) }
        case .addPlanStep:
            editDraft { $0.withAddedStep() }
        case .savePlan:
            savePlan()
        }
    }

    private func setMode(_ mode: AppMode) {
        haptic { $0.click() }

        if mode == .ambient && uiState.sessionProgress != nil {
            sessionRunner.stop()
            drainSessionEvents()
        }

        if mode == .timer {
            if uiState.isPlaying {
                audioEngine.stop()
                uiState.isPlaying = false
            }
            if uiState.sessionProgress == nil && uiState.timerState != .idle {
                timerRepository.resetTimer()
            }
        }

        uiState.mode = mode
        preferencesRepository.setLastMode(mode: mode)
        notifyStateChanged()
    }

    private func toggleSound(_ sound: Sound) {
        let slot = uiState.pickerSlot
        let mix = uiState.pickerMix
        let isActive = mix.contains { $0.sound.id == sound.id }
        if isActive && mix.count == 1 { return }
        haptic { $0.heavyClick() }
        soundRepository.setSoundActive(sound.id, active: !isActive, slot: slot)
        reloadMixes()
    }

    private func setSoundLevel(soundId: String, level: Float) {
        let clamped = max(0.0, min(1.0, level))
        let slot = uiState.pickerSlot
        let updated = uiState.mixFor(slot: slot).map { active in
            active.sound.id == soundId ? ActiveSound(sound: active.sound, level: clamped) : active
        }
        if slot == .break {
            uiState.breakMix = updated
        } else {
            uiState.focusMix = updated
        }
        if slot == uiState.audibleSlot {
            pushMix()
        }
        notifyStateChanged()
    }

    private func persistSoundLevel(soundId: String) {
        let slot = uiState.pickerSlot
        guard let level = uiState.mixFor(slot: slot).first(where: { $0.sound.id == soundId })?.level else {
            return
        }
        soundRepository.setSoundLevel(soundId, level: level, slot: slot)
        reloadMixes()
    }

    private func setPickerSlot(_ slot: MixSlot) {
        haptic { $0.click() }
        uiState.pickerSlot = slot
        notifyStateChanged()
    }

    private func startPlayback() {
        pushMix()
        audioEngine.setVolume(uiState.volume)
        audioEngine.play()
        uiState.isPlaying = audioEngine.isPlaying
    }

    private func selectPreset(_ preset: TimerPreset) {
        haptic { $0.click() }
        uiState.selectedPreset = preset
        if preset.focusMinutes > 0 {
            preferencesRepository.setLastTimerMinutes(minutes: preset.focusMinutes)
        }
        notifyStateChanged()
    }

    private func setCustomMinutes(_ minutes: Int) {
        uiState.customMinutes = max(1, min(120, minutes))
        notifyStateChanged()
    }

    private func persistCustomMinutes() {
        haptic { $0.tick() }
        preferencesRepository.setLastTimerMinutes(minutes: uiState.customMinutes)
    }

    private func setBreakMinutes(_ minutes: Int) {
        uiState.breakMinutes = max(1, min(30, minutes))
        notifyStateChanged()
    }

    private func persistBreakMinutes() {
        haptic { $0.tick() }
        preferencesRepository.setBreakMinutes(minutes: uiState.breakMinutes)
    }

    private func setSleepMinutes(_ minutes: Int) {
        haptic { $0.click() }
        uiState.sleepMinutes = minutes
        preferencesRepository.setSleepMinutes(minutes: minutes)
        if uiState.mode == .ambient && uiState.timerState != .idle {
            if uiState.isPlaying && minutes > 0 {
                timerRepository.startTimer(durationMs: Int64(minutes) * 60_000)
                notificationScheduler.scheduleSessionEnd(afterSeconds: TimeInterval(minutes * 60), isBreak: false)
            } else {
                timerRepository.resetTimer()
                notificationScheduler.cancelPendingNotifications()
            }
        }
        notifyStateChanged()
    }

    private func setVolume(_ volume: Float, persist: Bool) {
        let clamped = max(0.0, min(1.0, volume))
        uiState.volume = clamped
        audioEngine.setVolume(clamped)
        if persist {
            preferencesRepository.setVolume(volume: clamped)
        }
        notifyStateChanged()
    }

    private func persistVolume() {
        preferencesRepository.setVolume(volume: uiState.volume)
    }

    private func playPause() {
        haptic { $0.heavyClick() }
        let state = uiState

        switch state.mode {
        case .ambient:
            if state.isPlaying {
                audioEngine.pause()
                uiState.isPlaying = false
                if state.timerState.isRunning {
                    timerRepository.pauseTimer()
                }
            } else {
                startPlayback()
                if state.timerState.isPaused {
                    timerRepository.resumeTimer()
                } else if state.sleepMinutes > 0 {
                    timerRepository.startTimer(durationMs: Int64(state.sleepMinutes) * 60_000)
                    notificationScheduler.scheduleSessionEnd(afterSeconds: TimeInterval(state.sleepMinutes * 60), isBreak: false)
                }
            }
        case .timer:
            if state.timerState.isRunning {
                sessionRunner.pause()
                audioEngine.pause()
                uiState.isPlaying = false
            } else if state.timerState.isPaused {
                sessionRunner.resume()
                applyAudibility(step: uiState.sessionProgress?.step)
                if let step = uiState.sessionProgress?.step,
                   let rem = uiState.timerState.remainingMs {
                    notificationScheduler.scheduleSessionEnd(
                        afterSeconds: Double(rem) / 1000.0,
                        isBreak: step.isBreak
                    )
                }
            } else {
                notificationScheduler.requestAuthorization()
                sessionRunner.start(plan: state.planForStart)
                drainSessionEvents()
            }
        }
        notifyStateChanged()
    }

    private func reset() {
        haptic { $0.click() }
        sessionRunner.stop()
        drainSessionEvents()
        audioEngine.stop()
        uiState.isPlaying = false
        uiState.audibleSlot = .focus
        notificationScheduler.cancelPendingNotifications()
        notifyStateChanged()
    }

    private func showSoundPicker() {
        haptic { $0.click() }
        uiState.showSoundPicker = true
        notifyStateChanged()
    }

    private func hideSoundPicker() {
        uiState.showSoundPicker = false
        notifyStateChanged()
    }

    private func showPlanEditor() {
        haptic { $0.click() }
        uiState.planDraft = uiState.sessionPlan
        notifyStateChanged()
    }

    private func editDraft(_ edit: (SessionPlan) -> SessionPlan) {
        guard let draft = uiState.planDraft else { return }
        haptic { $0.tick() }
        uiState.planDraft = edit(draft)
        notifyStateChanged()
    }

    private func savePlan() {
        guard let draft = uiState.planDraft else { return }
        guard draft.isValid else { return }
        haptic { $0.click() }
        preferencesRepository.setSessionPlan(plan: draft)
        uiState.planDraft = nil
        notifyStateChanged()
    }

    private func onSessionEvent(_ event: SessionEvent) {
        switch event {
        case let .stepStarted(step, _):
            applyAudibility(step: step)
            if let rem = timerRepository.timerState.remainingMs {
                notificationScheduler.scheduleSessionEnd(
                    afterSeconds: Double(rem) / 1000.0,
                    isBreak: step.isBreak
                )
            }
        case let .stepCompleted(step, _):
            audioEngine.stop()
            uiState.isPlaying = false
            chime(chimeRepository.timerChimeResource())
            haptic { $0.timerComplete() }
            recordIfFocus(step: step)
        case let .planCompleted(lastStep):
            audioEngine.stop()
            uiState.isPlaying = false
            chime(chimeRepository.successChimeResource())
            haptic { $0.timerComplete() }
            recordIfFocus(step: lastStep)
            notificationScheduler.cancelPendingNotifications()
        }
    }

    private func applyAudibility(step: PlanStep?) {
        let slot = audibleSlotFor(step: step, breakSoundEnabled: uiState.breakSoundEnabled)
        uiState.audibleSlot = slot
        guard let step else {
            notifyStateChanged()
            return
        }
        switch step {
        case .focus:
            startPlayback()
        case .break:
            if slot == .break {
                startPlayback()
            } else {
                audioEngine.stop()
                uiState.isPlaying = false
            }
        }
        notifyStateChanged()
    }

    private func audibleSlotFor(step: PlanStep?, breakSoundEnabled: Bool) -> MixSlot {
        if let step, step.isBreak, breakSoundEnabled {
            return .break
        }
        return .focus
    }

    private func chime(_ resource: ChimeResource) {
        if uiState.chimeEnabled {
            chimePlayer.playChime(resource)
        }
    }

    private func recordIfFocus(step: PlanStep) {
        guard step.isFocus else { return }
        let mix = uiState.focusMix
        if mix.isEmpty { return }
        saveSessionUseCase(
            soundId: MixCodec.encode(mix, withLevels: false),
            durationMinutes: step.minutes,
            wasCompleted: true
        )
    }

    private func haptic(_ action: (HapticManagerProtocol) -> Void) {
        if uiState.hapticsEnabled {
            action(hapticManager)
        }
    }

    private func notifyStateChanged() {
        onStateChanged?(uiState)
    }

    // MARK: - Public helpers for UI/Integration driving

    /// Advances the active timer by one tick and drains session transitions.
    public func tickTimer() {
        timerRepository.tick()
        drainSessionEvents()
        notifyStateChanged()
    }

    /// Applies a saved soundscape preset to the FOCUS slot and updates state.
    public func applySavedPreset(_ savedMix: SavedMix) {
        soundRepository.applyMix(savedMix.encodedMix, slot: .focus)
        reloadMixes()
    }

    /// Saves the current audible mix under the given name.
    public func encodeCurrentFocusMix() -> String {
        MixCodec.encode(uiState.focusMix, withLevels: true)
    }
}
