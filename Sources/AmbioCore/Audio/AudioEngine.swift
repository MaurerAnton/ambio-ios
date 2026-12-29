// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import AVFoundation
import MediaPlayer
import UIKit

/// One entry describing a sound to load in the audio engine (mirrors upstream `MixEntry`).
public struct MixEntry: Equatable, Hashable, Sendable {
    public let soundId: String
    public let audioResourceName: String
    public let level: Float

    public init(soundId: String, audioResourceName: String, level: Float) {
        self.soundId = soundId
        self.audioResourceName = audioResourceName
        self.level = max(0.0, min(1.0, level))
    }
}

/// Plain ARGB gradient representation passed to media/artwork layer (mirrors upstream `MixColors`).
public struct MixColors: Equatable, Hashable, Sendable {
    public let base: UInt32
    public let stops: [UInt32]

    public static let stopCount = 3

    public init(base: UInt32, stops: [UInt32]) {
        precondition(stops.count == Self.stopCount, "A mix gradient always has \(Self.stopCount) stops")
        self.base = base
        self.stops = stops
    }

    public init(gradient: MixGradient) {
        self.base = gradient.baseArgb
        self.stops = gradient.stopsArgb
    }
}

/// Paints a mix gradient into a square PNG for Lock Screen / Control Center Now Playing artwork,
/// mirroring upstream `MixArtwork.kt`.
public enum MixArtwork {
    public static let sizePx: Int = 256
    public static let anchors: [(CGFloat, CGFloat)] = [
        (0.14, 0.30),
        (0.88, 0.44),
        (0.40, 0.72)
    ]
    private static let blobAlpha: CGFloat = 0.8
    private static let blobRadius: CGFloat = 0.6

    public static func encode(colors: MixColors) -> Data? {
        let size = sizePx
        let side = CGFloat(size)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format)
        let image = renderer.image { ctx in
            let cg = ctx.cgContext
            let baseColor = Self.uiColor(argb: colors.base)
            cg.setFillColor(baseColor.cgColor)
            cg.fill(CGRect(x: 0, y: 0, width: side, height: side))

            let colorSpace = CGColorSpaceCreateDeviceRGB()
            for (index, anchor) in anchors.enumerated() {
                let c = Self.uiColor(argb: colors.stops[index])
                guard let startComp = c.cgColor.components else { continue }
                let r = startComp[0]
                let g = startComp[1]
                let b = startComp[2]
                let startColor = UIColor(red: r, green: g, blue: b, alpha: blobAlpha)
                let endColor = UIColor(red: r, green: g, blue: b, alpha: 0.0)
                if let gradient = CGGradient(
                    colorsSpace: colorSpace,
                    colors: [startColor.cgColor, endColor.cgColor] as CFArray,
                    locations: [0.0, 1.0]
                ) {
                    let center = CGPoint(x: side * anchor.0, y: side * anchor.1)
                    cg.drawRadialGradient(
                        gradient,
                        startCenter: center,
                        startRadius: 0,
                        endCenter: center,
                        endRadius: side * blobRadius,
                        options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
                    )
                }
            }
        }
        return image.pngData()
    }

    public static func uiColor(argb: UInt32) -> UIColor {
        let a = CGFloat((argb >> 24) & 0xFF) / 255.0
        let r = CGFloat((argb >> 16) & 0xFF) / 255.0
        let g = CGFloat((argb >> 8) & 0xFF) / 255.0
        let b = CGFloat(argb & 0xFF) / 255.0
        return UIColor(red: r, green: g, blue: b, alpha: a)
    }
}

/// Protocol representing the multi-track ambient mixer and playback transport.
@MainActor
public protocol AudioEngineProtocol: AnyObject {
    var isConnected: Bool { get }
    var isPlaying: Bool { get }
    var activeSoundIds: [String] { get }
    var currentMasterVolume: Float { get }
    var currentDuckMultiplier: Float { get }
    var currentBusGain: Float { get }

    func connect()
    func disconnect()
    func setMix(_ mix: [MixEntry], title: String, colors: MixColors)
    func setVolume(_ volume: Float)
    func play()
    func pause()
    func stop()
    func handleAudioInterruptionBegan()
    func handleAudioInterruptionEnded(shouldResume: Bool)
}

/// Deterministic in-memory audio engine used by unit/integration tests and previews.
@MainActor
public final class MockAudioEngine: AudioEngineProtocol {
    public private(set) var isConnected: Bool = false
    public private(set) var isPlaying: Bool = false
    public private(set) var activeSoundIds: [String] = []
    public private(set) var currentMasterVolume: Float = 1.0
    public private(set) var currentDuckMultiplier: Float = 1.0
    public private(set) var currentBusGain: Float = 1.0

    public private(set) var lastTitle: String = ""
    public private(set) var lastColors: MixColors?
    public private(set) var setMixHistory: [(entries: [MixEntry], title: String)] = []
    public private(set) var playCount: Int = 0
    public private(set) var pauseCount: Int = 0
    public private(set) var stopCount: Int = 0
    public private(set) var pausedByInterruption: Bool = false

    public init() {}

    public func connect() {
        isConnected = true
    }

    public func disconnect() {
        isConnected = false
        isPlaying = false
        activeSoundIds = []
    }

    public func setMix(_ mix: [MixEntry], title: String, colors: MixColors) {
        activeSoundIds = mix.map(\.soundId)
        lastTitle = title
        lastColors = colors
        setMixHistory.append((mix, title))
        currentBusGain = mix.isEmpty ? 1.0 : Float(1.0 / sqrt(Double(mix.count)))
    }

    public func setVolume(_ volume: Float) {
        currentMasterVolume = max(0.0, min(1.0, volume))
    }

    public func play() {
        guard !activeSoundIds.isEmpty else { return }
        playCount += 1
        pausedByInterruption = false
        currentDuckMultiplier = 1.0
        isPlaying = true
    }

    public func pause() {
        pauseCount += 1
        pausedByInterruption = false
        isPlaying = false
    }

    public func stop() {
        stopCount += 1
        pausedByInterruption = false
        isPlaying = false
        activeSoundIds = []
        currentBusGain = 1.0
        currentDuckMultiplier = 1.0
    }

    public func handleAudioInterruptionBegan() {
        guard isPlaying else { return }
        pausedByInterruption = true
        isPlaying = false
    }

    public func handleAudioInterruptionEnded(shouldResume: Bool) {
        currentDuckMultiplier = 1.0
        if pausedByInterruption && shouldResume {
            pausedByInterruption = false
            isPlaying = true
        }
    }
}

/// Full native iOS audio engine powered by `AVAudioEngine` + `AVAudioPlayerNode` with:
/// - Smooth per-track fade-in (1500 ms) / fade-out (600 ms) and equal-power bus attenuation (`1 / sqrt(N)`)
/// - Master fade-in (8000 ms) / fade-out (3000 ms)
/// - Interruption ducking (`0.2x`) and automatic resume only after system interruptions
/// - Background playback (`AVAudioSession.Category.playback`) + Now Playing metadata & Lock Screen remote commands.
@MainActor
public final class AmbientAudioEngine: NSObject, AudioEngineProtocol {
    public static let fadeInDurationMs: Double = 1500.0
    public static let fadeOutDurationMs: Double = 600.0
    public static let masterFadeInDurationMs: Double = 8000.0
    public static let masterFadeOutDurationMs: Double = 3000.0
    public static let duckMultiplier: Float = 0.2
    public static let tickIntervalMs: Double = 50.0

    private final class TrackNode {
        let soundId: String
        let playerNode: AVAudioPlayerNode
        let file: AVAudioFile
        var level: Float
        var ramp: Float = 0
        var volume: Float = 0

        init(soundId: String, playerNode: AVAudioPlayerNode, file: AVAudioFile, level: Float) {
            self.soundId = soundId
            self.playerNode = playerNode
            self.file = file
            self.level = level
        }
    }

    public private(set) var isConnected: Bool = false
    public private(set) var isPlaying: Bool = false
    public private(set) var activeSoundIds: [String] = []
    public private(set) var currentMasterVolume: Float = 1.0
    public private(set) var currentDuckMultiplier: Float = 1.0
    public private(set) var currentBusGain: Float = 1.0

    private let engine = AVAudioEngine()
    private var activeTracks: [String: TrackNode] = [:]
    private var retiringTracks: [String: TrackNode] = [:]
    private var busTarget: Float = 1.0
    private var busDurationMs: Double = 1500.0
    private var masterGain: Float = 1.0
    private var masterTarget: Float = 1.0
    private var masterDurationMs: Double = 8000.0
    private var fadeTimer: Timer?
    private var pausedByInterruption: Bool = false
    private var audioSessionConfigured: Bool = false

    public override init() {
        super.init()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleInterruption(_:)),
            name: AVAudioSession.interruptionNotification,
            object: AVAudioSession.sharedInstance()
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleRouteChange(_:)),
            name: AVAudioSession.routeChangeNotification,
            object: AVAudioSession.sharedInstance()
        )
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    public func connect() {
        guard !isConnected else { return }
        configureAudioSessionIfNeeded()
        setupRemoteCommands()
        isConnected = true
    }

    public func disconnect() {
        stopInternal(resetVolume: true)
        removeRemoteCommands()
        isConnected = false
    }

    public func setMix(_ mix: [MixEntry], title: String, colors: MixColors) {
        let desiredIds = Set(mix.map(\.soundId))
        for existingId in activeTracks.keys where !desiredIds.contains(existingId) {
            deactivateTrack(existingId)
        }

        for entry in mix {
            activateTrack(entry)
        }

        retargetBus()

        if !mix.isEmpty {
            publishNowPlaying(title: title, colors: colors)
        }
        refreshAllTrackVolumes()
    }

    public func setVolume(_ volume: Float) {
        currentMasterVolume = max(0.0, min(1.0, volume))
        refreshAllTrackVolumes()
    }

    public func play() {
        guard !activeTracks.isEmpty else { return }
        if !audioSessionConfigured {
            configureAudioSessionIfNeeded()
        }
        do {
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            // Session activation can fail in simulator without audio route; playback continues gracefully.
        }
        ensureEngineRunning()
        pausedByInterruption = false
        currentDuckMultiplier = 1.0
        isPlaying = true
        for track in activeTracks.values {
            if !track.playerNode.isPlaying {
                track.playerNode.play()
            }
        }
        masterTarget = 1.0
        masterDurationMs = Self.masterFadeInDurationMs
        startFadeTimer()
        updateNowPlayingPlaybackState()
    }

    public func pause() {
        pausedByInterruption = false
        isPlaying = false
        masterTarget = 0.0
        masterDurationMs = Self.masterFadeOutDurationMs
        settleFades()
        for track in activeTracks.values {
            track.playerNode.pause()
        }
        updateNowPlayingPlaybackState()
    }

    public func stop() {
        stopInternal(resetVolume: true)
    }

    public func handleAudioInterruptionBegan() {
        guard isPlaying else { return }
        pausedByInterruption = true
        for track in activeTracks.values {
            track.playerNode.pause()
        }
        isPlaying = false
        updateNowPlayingPlaybackState()
    }

    public func handleAudioInterruptionEnded(shouldResume: Bool) {
        currentDuckMultiplier = 1.0
        refreshAllTrackVolumes()
        if pausedByInterruption && shouldResume && !activeTracks.isEmpty {
            pausedByInterruption = false
            play()
        }
    }

    /// Advances one fade tick by `deltaMs` (exposed for deterministic unit testing of fade curves).
    public func advanceFade(byMs deltaMs: Double) {
        var stillMoving = false
        if abs(masterGain - masterTarget) > 0.0001 {
            masterGain = stepToward(masterGain, target: masterTarget, durationMs: max(1.0, masterDurationMs), deltaMs: deltaMs)
            if abs(masterGain - masterTarget) > 0.0001 { stillMoving = true }
        }
        if abs(currentBusGain - busTarget) > 0.0001 {
            currentBusGain = stepToward(currentBusGain, target: busTarget, durationMs: max(1.0, busDurationMs), deltaMs: deltaMs)
            if abs(currentBusGain - busTarget) > 0.0001 { stillMoving = true }
        }
        for track in activeTracks.values where track.ramp < 1.0 {
            track.ramp = stepToward(track.ramp, target: 1.0, durationMs: Self.fadeInDurationMs, deltaMs: deltaMs)
            if track.ramp < 1.0 { stillMoving = true }
        }
        for (id, track) in Array(retiringTracks) {
            track.ramp = stepToward(track.ramp, target: 0.0, durationMs: Self.fadeOutDurationMs, deltaMs: deltaMs)
            if track.ramp <= 0.0 {
                track.playerNode.stop()
                engine.detach(track.playerNode)
                retiringTracks.removeValue(forKey: id)
            } else {
                stillMoving = true
            }
        }
        refreshAllTrackVolumes()
        if !stillMoving {
            fadeTimer?.invalidate()
            fadeTimer = nil
        }
    }

    private func activateTrack(_ entry: MixEntry) {
        if activeTracks[entry.soundId] != nil {
            activeTracks[entry.soundId]?.level = entry.level
            return
        }
        if let revived = retiringTracks.removeValue(forKey: entry.soundId) {
            revived.level = entry.level
            activeTracks[entry.soundId] = revived
            if isPlaying {
                scheduleLoop(for: revived)
                revived.playerNode.play()
                busDurationMs = Self.fadeInDurationMs
                startFadeTimer()
            } else {
                revived.ramp = 1.0
                revived.playerNode.volume = 0.0
            }
            activeSoundIds = Array(activeTracks.keys)
            return
        }
        guard let url = AudioResourceLocator.url(for: entry.audioResourceName) else {
            return
        }
        guard let file = try? AVAudioFile(forReading: url) else {
            return
        }
        let playerNode = AVAudioPlayerNode()
        engine.attach(playerNode)
        engine.connect(playerNode, to: engine.mainMixerNode, format: file.processingFormat)

        let node = TrackNode(soundId: entry.soundId, playerNode: playerNode, file: file, level: entry.level)
        activeTracks[entry.soundId] = node

        if isPlaying {
            scheduleLoop(for: node)
            node.playerNode.play()
            busDurationMs = Self.fadeInDurationMs
            startFadeTimer()
        } else {
            node.ramp = 1.0
            node.playerNode.volume = 0.0
        }
        activeSoundIds = Array(activeTracks.keys)
    }

    private func scheduleLoop(for track: TrackNode) {
        track.playerNode.scheduleFile(track.file, at: nil, completionCallbackType: .dataPlayedBack) { [weak self, weak track] _ in
            Task { @MainActor in
                guard let self, let track, self.isPlaying, self.activeTracks[track.soundId] != nil else { return }
                self.scheduleLoop(for: track)
            }
        }
    }

    private func deactivateTrack(_ soundId: String) {
        guard let track = activeTracks.removeValue(forKey: soundId) else { return }
        busDurationMs = Self.fadeOutDurationMs
        if isPlaying {
            retiringTracks[soundId] = track
            startFadeTimer()
        } else {
            track.playerNode.stop()
            engine.detach(track.playerNode)
        }
        activeSoundIds = Array(activeTracks.keys)
        if activeTracks.isEmpty {
            busTarget = 1.0
        }
    }

    private func retargetBus() {
        busTarget = activeTracks.isEmpty
            ? 1.0
            : Float(1.0 / sqrt(Double(activeTracks.count)))
    }

    private func refreshAllTrackVolumes() {
        let effectiveMultiplier = currentBusGain * masterGain * currentMasterVolume * currentDuckMultiplier
        for track in activeTracks.values {
            let computed = max(0.0, min(1.0, track.level * track.ramp * effectiveMultiplier))
            track.volume = computed
            track.playerNode.volume = computed
        }
        for track in retiringTracks.values {
            let computed = max(0.0, min(1.0, track.level * track.ramp * effectiveMultiplier))
            track.volume = computed
            track.playerNode.volume = computed
        }
    }

    private func settleFades() {
        fadeTimer?.invalidate()
        fadeTimer = nil
        masterGain = masterTarget
        currentBusGain = busTarget
        for track in activeTracks.values {
            track.ramp = 1.0
        }
        for (id, track) in Array(retiringTracks) {
            track.playerNode.stop()
            engine.detach(track.playerNode)
            retiringTracks.removeValue(forKey: id)
        }
        refreshAllTrackVolumes()
    }

    private func stopInternal(resetVolume: Bool) {
        fadeTimer?.invalidate()
        fadeTimer = nil
        for track in activeTracks.values {
            track.playerNode.stop()
            engine.detach(track.playerNode)
        }
        for track in retiringTracks.values {
            track.playerNode.stop()
            engine.detach(track.playerNode)
        }
        activeTracks.removeAll()
        retiringTracks.removeAll()
        activeSoundIds.removeAll()
        isPlaying = false
        pausedByInterruption = false
        currentDuckMultiplier = 1.0
        if resetVolume {
            masterGain = 1.0
            masterTarget = 1.0
            currentBusGain = 1.0
            busTarget = 1.0
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        MPNowPlayingInfoCenter.default().playbackState = .stopped
    }

    private func startFadeTimer() {
        guard fadeTimer == nil else { return }
        fadeTimer = Timer.scheduledTimer(withTimeInterval: Self.tickIntervalMs / 1000.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.advanceFade(byMs: Self.tickIntervalMs)
            }
        }
    }

    private func stepToward(_ current: Float, target: Float, durationMs: Double, deltaMs: Double) -> Float {
        let delta = Float(deltaMs / durationMs)
        if target > current {
            return min(target, current + delta)
        } else {
            return max(target, current - delta)
        }
    }

    private func ensureEngineRunning() {
        guard !engine.isRunning else { return }
        do {
            engine.prepare()
            try engine.start()
        } catch {
            // Engine start errors are non-fatal in simulator environments.
        }
    }

    private func configureAudioSessionIfNeeded() {
        guard !audioSessionConfigured else { return }
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            audioSessionConfigured = true
        } catch {
            // Continue gracefully if audio session is unavailable.
        }
    }

    private func setupRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.isEnabled = true
        center.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.play() }
            return .success
        }
        center.pauseCommand.isEnabled = true
        center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.pause() }
            return .success
        }
        center.stopCommand.isEnabled = true
        center.stopCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.stop() }
            return .success
        }
        center.togglePlayPauseCommand.isEnabled = true
        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                if self.isPlaying { self.pause() } else { self.play() }
            }
            return .success
        }
    }

    private func removeRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.removeTarget(nil)
        center.pauseCommand.removeTarget(nil)
        center.stopCommand.removeTarget(nil)
        center.togglePlayPauseCommand.removeTarget(nil)
    }

    private func publishNowPlaying(title: String, colors: MixColors) {
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: title,
            MPMediaItemPropertyArtist: "Ambio",
            MPNowPlayingInfoPropertyIsLiveStream: true,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0
        ]
        if let data = MixArtwork.encode(colors: colors), let image = UIImage(data: data) {
            info[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: image.size) { _ in image }
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    private func updateNowPlayingPlaybackState() {
        MPNowPlayingInfoCenter.default().playbackState = isPlaying ? .playing : .paused
        if var info = MPNowPlayingInfoCenter.default().nowPlayingInfo {
            info[MPNowPlayingInfoPropertyPlaybackRate] = isPlaying ? 1.0 : 0.0
            MPNowPlayingInfoCenter.default().nowPlayingInfo = info
        }
    }

    @objc private func handleInterruption(_ notification: Notification) {
        guard let userInfo = notification.userInfo,
              let rawType = userInfo[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(rawValue: rawType)
        else { return }
        switch type {
        case .began:
            handleAudioInterruptionBegan()
        case .ended:
            let optionsRaw = userInfo[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
            let options = AVAudioSession.InterruptionOptions(rawValue: optionsRaw)
            handleAudioInterruptionEnded(shouldResume: options.contains(.shouldResume))
        @unknown default:
            break
        }
    }

    @objc private func handleRouteChange(_ notification: Notification) {
        guard let userInfo = notification.userInfo,
              let reasonRaw = userInfo[AVAudioSessionRouteChangeReasonKey] as? UInt,
              let reason = AVAudioSession.RouteChangeReason(rawValue: reasonRaw)
        else { return }
        if reason == .oldDeviceUnavailable {
            pause()
        }
    }
}

/// Resolves bundled `.m4a` audio files across the app bundle and test bundles.
public enum AudioResourceLocator {
    public static let audioExtensions = ["m4a", "caf", "wav", "mp3"]

    public static func url(for resourceName: String, bundle: Bundle? = nil) -> URL? {
        let targetBundle = bundle ?? Bundle.main
        for ext in audioExtensions {
            if let url = targetBundle.url(forResource: resourceName, withExtension: ext) {
                return url
            }
            if let subURL = targetBundle.url(forResource: resourceName, withExtension: ext, subdirectory: "Audio") {
                return subURL
            }
        }
        // Fallback: search sibling bundle (for unit tests loading main app resources)
        if bundle == nil, let resURL = Bundle.main.resourceURL {
            let subdirs = ["Audio", "Resources/Audio"]
            for sub in subdirs {
                for ext in audioExtensions {
                    let candidate = resURL.appendingPathComponent(sub).appendingPathComponent("\(resourceName).\(ext)")
                    if FileManager.default.fileExists(atPath: candidate.path) {
                        return candidate
                    }
                }
            }
        }
        return nil
    }

    public static func allBundledAudioFiles() -> [URL] {
        var results: [URL] = []
        let fm = FileManager.default
        if let resURL = Bundle.main.resourceURL {
            for sub in ["Audio", "Resources/Audio", ""] {
                let dir = sub.isEmpty ? resURL : resURL.appendingPathComponent(sub)
                if let items = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) {
                    for item in items where audioExtensions.contains(item.pathExtension.lowercased()) {
                        if !results.contains(where: { $0.lastPathComponent == item.lastPathComponent }) {
                            results.append(item)
                        }
                    }
                }
            }
        }
        return results.sorted { $0.lastPathComponent < $1.lastPathComponent }
    }
}
