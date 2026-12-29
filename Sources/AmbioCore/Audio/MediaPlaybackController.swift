// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import AVFoundation
import MediaPlayer
import UIKit

/// Metadata published for Lock Screen, Control Center, CarPlay, and AirPods controls.
public struct NowPlayingMetadata: Equatable, Sendable {
    public let title: String
    public let artist: String
    public let isLiveStream: Bool
    public let isPlaying: Bool
    public let colors: MixColors?

    public init(
        title: String,
        artist: String = "Ambio",
        isLiveStream: Bool = true,
        isPlaying: Bool,
        colors: MixColors? = nil
    ) {
        self.title = title
        self.artist = artist
        self.isLiveStream = isLiveStream
        self.isPlaying = isPlaying
        self.colors = colors
    }

    public func asNowPlayingInfo(artwork: MPMediaItemArtwork? = nil) -> [String: Any] {
        var dict: [String: Any] = [
            MPMediaItemPropertyTitle: title,
            MPMediaItemPropertyArtist: artist,
            MPNowPlayingInfoPropertyIsLiveStream: isLiveStream,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0
        ]
        if let artwork {
            dict[MPMediaItemPropertyArtwork] = artwork
        }
        return dict
    }
}

/// Remote command actions emitted by Lock Screen / Control Center / AirPods controls.
public enum RemoteMediaAction: Equatable, Sendable {
    case play
    case pause
    case togglePlayPause
    case stop
    case nextTrack
    case previousTrack
}

/// Abstract interface for media playback & system remote command wiring (testable without UIKit globals).
@MainActor
public protocol MediaPlaybackControllerProtocol: AnyObject {
    var currentMetadata: NowPlayingMetadata? { get }
    var registeredActions: [RemoteMediaAction] { get }
    var playbackState: MPNowPlayingPlaybackState { get }
    var cachedArtworkData: Data? { get }
    var artworkRenderCount: Int { get }

    func configureRemoteCommands(handler: @escaping @MainActor (RemoteMediaAction) -> Void)
    func teardownRemoteCommands()
    func updateNowPlaying(metadata: NowPlayingMetadata)
    func clearNowPlaying()
    func simulateRemoteAction(_ action: RemoteMediaAction)
}

/// Native MediaPlayer + AVFoundation session & Now Playing controller with cached artwork rendering.
/// Mirrors upstream `MixArtwork.kt` caching in `MixPlayer.setColors` and `AudioService.kt` session setup.
@MainActor
public final class MediaPlaybackController: NSObject, MediaPlaybackControllerProtocol {
    public private(set) var currentMetadata: NowPlayingMetadata?
    public private(set) var registeredActions: [RemoteMediaAction] = []
    public private(set) var playbackState: MPNowPlayingPlaybackState = .stopped
    public private(set) var cachedArtworkData: Data?
    public private(set) var artworkRenderCount: Int = 0

    private var cachedColors: MixColors?
    private var cachedArtwork: MPMediaItemArtwork?
    private var actionHandler: (@MainActor (RemoteMediaAction) -> Void)?
    private var audioSessionActive: Bool = false

    public override init() {
        super.init()
    }

    /// Configures `AVAudioSession` for background ambient playback (`UIBackgroundModes: [audio]`).
    public func configureAudioSession() throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
        try session.setActive(true)
        audioSessionActive = true
    }

    public func deactivateAudioSession() {
        guard audioSessionActive else { return }
        try? AVAudioSession.sharedInstance().setActive(false, options: [.notifyOthersOnDeactivation])
        audioSessionActive = false
    }

    public func configureRemoteCommands(handler: @escaping @MainActor (RemoteMediaAction) -> Void) {
        actionHandler = handler
        registeredActions = []
        let center = MPRemoteCommandCenter.shared()

        center.playCommand.isEnabled = true
        center.playCommand.addTarget(self, action: #selector(handlePlayCommand))
        registeredActions.append(.play)

        center.pauseCommand.isEnabled = true
        center.pauseCommand.addTarget(self, action: #selector(handlePauseCommand))
        registeredActions.append(.pause)

        center.togglePlayPauseCommand.isEnabled = true
        center.togglePlayPauseCommand.addTarget(self, action: #selector(handleToggleCommand))
        registeredActions.append(.togglePlayPause)

        center.stopCommand.isEnabled = true
        center.stopCommand.addTarget(self, action: #selector(handleStopCommand))
        registeredActions.append(.stop)

        center.nextTrackCommand.isEnabled = true
        center.nextTrackCommand.addTarget(self, action: #selector(handleNextCommand))
        registeredActions.append(.nextTrack)

        center.previousTrackCommand.isEnabled = true
        center.previousTrackCommand.addTarget(self, action: #selector(handlePreviousCommand))
        registeredActions.append(.previousTrack)
    }

    public func teardownRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.removeTarget(self)
        center.pauseCommand.removeTarget(self)
        center.togglePlayPauseCommand.removeTarget(self)
        center.stopCommand.removeTarget(self)
        center.nextTrackCommand.removeTarget(self)
        center.previousTrackCommand.removeTarget(self)
        registeredActions = []
        actionHandler = nil
    }

    public func updateNowPlaying(metadata: NowPlayingMetadata) {
        currentMetadata = metadata
        let artwork = artworkForColors(metadata.colors)
        MPNowPlayingInfoCenter.default().nowPlayingInfo = metadata.asNowPlayingInfo(artwork: artwork)
        playbackState = metadata.isPlaying ? .playing : .paused
        MPNowPlayingInfoCenter.default().playbackState = playbackState
    }

    public func clearNowPlaying() {
        currentMetadata = nil
        playbackState = .stopped
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        MPNowPlayingInfoCenter.default().playbackState = .stopped
    }

    public func simulateRemoteAction(_ action: RemoteMediaAction) {
        actionHandler?(action)
    }

    /// Caches rendered PNG artwork keyed by `MixColors` so repeated state updates do not re-rasterize.
    public func artworkForColors(_ colors: MixColors?) -> MPMediaItemArtwork? {
        guard let colors else {
            cachedColors = nil
            cachedArtwork = nil
            cachedArtworkData = nil
            return nil
        }
        if colors == cachedColors, let existing = cachedArtwork {
            return existing
        }
        guard let data = MixArtwork.encode(colors: colors), let image = UIImage(data: data) else {
            return nil
        }
        artworkRenderCount += 1
        cachedColors = colors
        cachedArtworkData = data
        let artwork = MPMediaItemArtwork(boundsSize: image.size) { _ in image }
        cachedArtwork = artwork
        return artwork
    }

    @objc private func handlePlayCommand() -> MPRemoteCommandHandlerStatus {
        actionHandler?(.play)
        return .success
    }

    @objc private func handlePauseCommand() -> MPRemoteCommandHandlerStatus {
        actionHandler?(.pause)
        return .success
    }

    @objc private func handleToggleCommand() -> MPRemoteCommandHandlerStatus {
        actionHandler?(.togglePlayPause)
        return .success
    }

    @objc private func handleStopCommand() -> MPRemoteCommandHandlerStatus {
        actionHandler?(.stop)
        return .success
    }

    @objc private func handleNextCommand() -> MPRemoteCommandHandlerStatus {
        actionHandler?(.nextTrack)
        return .success
    }

    @objc private func handlePreviousCommand() -> MPRemoteCommandHandlerStatus {
        actionHandler?(.previousTrack)
        return .success
    }
}
