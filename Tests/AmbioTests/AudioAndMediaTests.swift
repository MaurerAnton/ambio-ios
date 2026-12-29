// SPDX-License-Identifier: AGPL-3.0-only
import XCTest
import AVFoundation
import MediaPlayer
import UIKit
@testable import AmbioCore

@MainActor
final class AudioAndMediaTests: XCTestCase {

    // MARK: - Bundled Audio Asset Verification (all 14 converted .m4a assets)

    func testAllFourteenRequiredAudioAssetsExistAndAreDecodableByAVFoundation() {
        let testBundle = Bundle(for: AudioAndMediaTests.self)
        var missingOrUnreadable: [String] = []
        var validLoops: [AudioAssetReport] = []
        var validChimes: [AudioAssetReport] = []

        for name in AudioDiagnostics.requiredAmbientNames {
            guard let report = AudioDiagnostics.inspect(resourceName: name, bundle: testBundle) else {
                missingOrUnreadable.append("\(name): missing file")
                continue
            }
            if !report.isLoopableAmbient {
                missingOrUnreadable.append("\(name): readable=\(report.isReadable), dur=\(report.durationSeconds), sr=\(report.sampleRate), ch=\(report.channelCount)")
            } else {
                validLoops.append(report)
            }
        }

        for name in AudioDiagnostics.requiredChimeNames {
            guard let report = AudioDiagnostics.inspect(resourceName: name, bundle: testBundle) else {
                missingOrUnreadable.append("\(name): missing file")
                continue
            }
            if !report.isShortChime {
                missingOrUnreadable.append("\(name): readable=\(report.isReadable), dur=\(report.durationSeconds)")
            } else {
                validChimes.append(report)
            }
        }

        XCTAssertTrue(
            missingOrUnreadable.isEmpty,
            "Audio asset verification failures: \(missingOrUnreadable.joined(separator: "; "))"
        )
        XCTAssertEqual(validLoops.count, 12)
        XCTAssertEqual(validChimes.count, 2)
    }

    // MARK: - MixArtwork PNG Rendering

    func testMixArtworkRendersValid256x256PNG() throws {
        let gradient = gradientOf(glows: [.rain, .fireplace, .forest])
        let colors = MixColors(gradient: gradient)
        let pngData = try XCTUnwrap(MixArtwork.encode(colors: colors))
        XCTAssertGreaterThan(pngData.count, 500)

        // PNG magic bytes: 89 50 4E 47 0D 0A 1A 0A
        let header = Array(pngData.prefix(8))
        XCTAssertEqual(header, [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])

        let image = try XCTUnwrap(UIImage(data: pngData))
        XCTAssertEqual(Int(image.size.width), MixArtwork.sizePx)
        XCTAssertEqual(Int(image.size.height), MixArtwork.sizePx)
    }

    // MARK: - MediaPlaybackController (Now Playing & Remote Commands)

    func testMediaPlaybackControllerRegistersCommandsAndDispatchesActions() {
        let controller = MediaPlaybackController()
        var received: [RemoteMediaAction] = []

        controller.configureRemoteCommands { action in
            received.append(action)
        }
        XCTAssertEqual(
            Set(controller.registeredActions),
            Set([.play, .pause, .togglePlayPause, .stop, .nextTrack, .previousTrack])
        )

        controller.simulateRemoteAction(.play)
        controller.simulateRemoteAction(.pause)
        controller.simulateRemoteAction(.togglePlayPause)
        controller.simulateRemoteAction(.stop)
        XCTAssertEqual(received, [.play, .pause, .togglePlayPause, .stop])

        controller.teardownRemoteCommands()
        XCTAssertTrue(controller.registeredActions.isEmpty)
    }

    func testMediaPlaybackControllerPublishesNowPlayingAndCachesArtwork() {
        let controller = MediaPlaybackController()
        let colorsA = MixColors(gradient: gradientOf(glows: [.rain]))
        let colorsB = MixColors(gradient: gradientOf(glows: [.fireplace, .ocean]))

        let meta1 = NowPlayingMetadata(title: "Rain", isPlaying: true, colors: colorsA)
        controller.updateNowPlaying(metadata: meta1)
        XCTAssertEqual(controller.currentMetadata, meta1)
        XCTAssertEqual(controller.playbackState, .playing)
        XCTAssertEqual(controller.artworkRenderCount, 1)
        XCTAssertNotNil(controller.cachedArtworkData)

        // Same colors -> artwork should be cached, not re-rendered
        let meta2 = NowPlayingMetadata(title: "Rain", isPlaying: false, colors: colorsA)
        controller.updateNowPlaying(metadata: meta2)
        XCTAssertEqual(controller.playbackState, .paused)
        XCTAssertEqual(controller.artworkRenderCount, 1)

        // Different colors -> re-render artwork
        let meta3 = NowPlayingMetadata(title: "Fireplace + Ocean", isPlaying: true, colors: colorsB)
        controller.updateNowPlaying(metadata: meta3)
        XCTAssertEqual(controller.artworkRenderCount, 2)

        controller.clearNowPlaying()
        XCTAssertNil(controller.currentMetadata)
        XCTAssertEqual(controller.playbackState, .stopped)
    }

    // MARK: - MockAudioEngine Interruption Handling

    func testAudioEngineInterruptionDucksAndAutoResumesOnlyWhenInterrupted() {
        let engine = MockAudioEngine()
        engine.connect()
        let entries = [MixEntry(soundId: "rain", audioResourceName: "rain_loop", level: 0.8)]
        engine.setMix(
            entries,
            title: "Rain",
            colors: MixColors(gradient: gradientOf(glows: [.rain]))
        )
        XCTAssertEqual(engine.currentBusGain, 1.0, accuracy: 0.001)

        engine.play()
        XCTAssertTrue(engine.isPlaying)

        engine.handleAudioInterruptionBegan()
        XCTAssertFalse(engine.isPlaying)
        XCTAssertTrue(engine.pausedByInterruption)

        engine.handleAudioInterruptionEnded(shouldResume: true)
        XCTAssertTrue(engine.isPlaying)
        XCTAssertFalse(engine.pausedByInterruption)

        // User pause is NOT overwritten by interruption ended
        engine.pause()
        engine.handleAudioInterruptionBegan()
        engine.handleAudioInterruptionEnded(shouldResume: true)
        XCTAssertFalse(engine.isPlaying)
    }

    func testTimerDisplayFormatterOutputs() {
        XCTAssertEqual(TimerDisplayFormatter.formatClock(remainingMs: 1), "00:01")
        XCTAssertEqual(TimerDisplayFormatter.formatClock(remainingMs: 60_000), "01:00")
        XCTAssertEqual(TimerDisplayFormatter.formatClock(remainingMs: 0), "00:00")
        XCTAssertEqual(TimerDisplayFormatter.formatLongClock(remainingMs: 3_661_000), "1:01:01")
        XCTAssertEqual(TimerDisplayFormatter.formatIdleMinutes(25), "25:00")
        XCTAssertEqual(
            TimerDisplayFormatter.formatPlanSummary(SessionPlan.quick(focusMinutes: 25, breakMinutes: 5)),
            "F25 → B5"
        )
    }
}
