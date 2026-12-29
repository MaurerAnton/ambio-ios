// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import AmbioCore

public enum AppRoute: Equatable {
    case home
    case mixes
    case stats
    case settings
    case about
}

@MainActor
public final class AmbioCoordinator: ObservableObject {
    @Published public var route: AppRoute = .home
    @Published public var revision: Int = 0

    public let preferencesRepository: PreferencesRepositoryProtocol
    public let soundRepository: SoundRepository
    public let timerRepository: TimerRepository
    public let sessionRunner: SessionRunner
    public let sessionRepository: SessionRepository
    public let savedMixRepository: SavedMixRepository
    public let audioEngine: AudioEngineProtocol
    public let chimePlayer: ChimePlayerProtocol
    public let hapticManager: HapticManagerProtocol
    public let notificationScheduler: FocusNotificationSchedulerProtocol

    public let homeViewModel: HomeViewModel
    public let settingsViewModel: SettingsViewModel
    public let statsViewModel: StatsViewModel
    public let mixesViewModel: MixesViewModel

    public init(
        preferencesRepository: PreferencesRepositoryProtocol? = nil,
        soundRepository: SoundRepository? = nil,
        sessionRepository: SessionRepository? = nil,
        savedMixRepository: SavedMixRepository? = nil,
        audioEngine: AudioEngineProtocol? = nil,
        chimePlayer: ChimePlayerProtocol? = nil,
        hapticManager: HapticManagerProtocol? = nil,
        notificationScheduler: FocusNotificationSchedulerProtocol? = nil,
        timerRepository: TimerRepository? = nil,
        resetStore: Bool = false
    ) {
        let defaults: UserDefaults
        let prefix: String
        if resetStore {
            defaults = UserDefaults.standard
            prefix = "ambio.uitest.\(UUID().uuidString)."
            self.preferencesRepository = UserDefaultsPreferencesRepository(defaults: defaults, keyPrefix: prefix)
        } else {
            defaults = UserDefaults.standard
            prefix = "ambio."
            self.preferencesRepository = preferencesRepository
                ?? UserDefaultsPreferencesRepository(defaults: defaults, keyPrefix: prefix)
        }

        let soundRepo = soundRepository ?? SoundRepository(preferencesRepository: self.preferencesRepository)
        self.soundRepository = soundRepo

        let sessionRepo: SessionRepository
        if let sessionRepository {
            sessionRepo = sessionRepository
        } else if resetStore {
            let tmp = FileManager.default.temporaryDirectory
                .appendingPathComponent("ambio_uitest_\(UUID().uuidString)_sessions.json")
            sessionRepo = SessionRepository(storageURL: tmp)
        } else {
            sessionRepo = SessionRepository()
        }
        self.sessionRepository = sessionRepo

        let savedRepo: SavedMixRepository
        if let savedMixRepository {
            savedRepo = savedMixRepository
        } else if resetStore {
            savedRepo = SavedMixRepository(
                storageURL: FileManager.default.temporaryDirectory
                    .appendingPathComponent("ambio_uitest_\(UUID().uuidString)_mixes.json"),
                defaults: UserDefaults(suiteName: "ambio.uitest.mixes.\(UUID().uuidString)") ?? .standard
            )
        } else {
            savedRepo = SavedMixRepository()
        }
        self.savedMixRepository = savedRepo

        let engine = audioEngine ?? AmbientAudioEngine()
        self.audioEngine = engine
        self.chimePlayer = chimePlayer ?? ChimePlayer()
        self.hapticManager = hapticManager ?? HapticManager()
        self.notificationScheduler = notificationScheduler ?? FocusNotificationScheduler()

        let timerRepo = timerRepository ?? TimerRepository()
        self.timerRepository = timerRepo
        let runner = SessionRunner(timerRepository: timerRepo)
        self.sessionRunner = runner

        let saveSession = SaveSessionUseCase(sessionRepository: sessionRepo)
        let homeVM = HomeViewModel(
            soundRepository: soundRepo,
            timerRepository: timerRepo,
            sessionRunner: runner,
            preferencesRepository: self.preferencesRepository,
            saveSessionUseCase: saveSession,
            hapticManager: self.hapticManager,
            audioEngine: engine,
            chimePlayer: self.chimePlayer,
            chimeRepository: ChimeRepository(),
            notificationScheduler: self.notificationScheduler
        )
        self.homeViewModel = homeVM
        self.settingsViewModel = SettingsViewModel(preferencesRepository: self.preferencesRepository)
        self.statsViewModel = StatsViewModel(sessionRepository: sessionRepo, soundRepository: soundRepo)
        self.mixesViewModel = MixesViewModel(repository: savedRepo)

        homeVM.onStateChanged = { [weak self] _ in
            self?.revision += 1
        }
        settingsViewModel.onStateChanged = { [weak self] _ in
            self?.revision += 1
        }
        statsViewModel.onStateChanged = { [weak self] _ in
            self?.revision += 1
        }
        mixesViewModel.onStateChanged = { [weak self] _ in
            self?.revision += 1
        }
    }

    public func applyPreset(_ preset: SavedMix) {
        homeViewModel.applySavedPreset(preset)
        mixesViewModel.markApplied(preset)
    }
}

@main
struct AmbioApp: App {
    @StateObject private var coordinator: AmbioCoordinator
    @Environment(\.scenePhase) private var scenePhase

    init() {
        let resetStore = ProcessInfo.processInfo.arguments.contains("-ambioUITestReset")
        _coordinator = StateObject(wrappedValue: AmbioCoordinator(resetStore: resetStore))
    }

    var body: some Scene {
        WindowGroup {
            RootView(coordinator: coordinator)
                .task {
                    // Drive timer UI updates smoothly every 0.25s while active
                    while !Task.isCancelled {
                        try? await Task.sleep(nanoseconds: 250_000_000)
                        coordinator.homeViewModel.tickTimer()
                    }
                }
        }
        .onChange(of: scenePhase) { phase in
            if phase == .background {
                // Let audio engine continue with UIBackgroundModes audio; notifications are already scheduled.
            }
        }
    }
}

public struct RootView: View {
    @ObservedObject public var coordinator: AmbioCoordinator

    public init(coordinator: AmbioCoordinator) {
        self.coordinator = coordinator
    }

    public var body: some View {
        let _ = coordinator.revision
        switch coordinator.route {
        case .home:
            HomeScreen(coordinator: coordinator)
        case .mixes:
            MixesLibraryView(coordinator: coordinator)
        case .stats:
            StatsScreen(coordinator: coordinator)
        case .settings:
            SettingsScreen(coordinator: coordinator)
        case .about:
            AboutCreditsScreen(coordinator: coordinator)
        }
    }
}
