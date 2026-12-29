// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import AVFoundation
import AudioToolbox
import UIKit
import UserNotifications

/// Chime audio identifiers matching upstream `ChimeRepository`.
public enum ChimeResource: String, Equatable, Sendable {
    case timerChime = "timer_chime"
    case successChime = "success_chime"
}

public protocol ChimeRepositoryProtocol {
    func timerChimeResource() -> ChimeResource
    func successChimeResource() -> ChimeResource
}

public struct ChimeRepository: ChimeRepositoryProtocol {
    public init() {}
    public func timerChimeResource() -> ChimeResource { .timerChime }
    public func successChimeResource() -> ChimeResource { .successChime }
}

@MainActor
public protocol ChimePlayerProtocol: AnyObject {
    var playedChimes: [ChimeResource] { get }
    func playChime(_ resource: ChimeResource)
    func stop()
}

/// One-shot chime player with `AVAudioPlayer` + `AudioServicesPlaySystemSound` fallback chain.
@MainActor
public final class ChimePlayer: NSObject, ChimePlayerProtocol, AVAudioPlayerDelegate {
    public private(set) var playedChimes: [ChimeResource] = []
    private var player: AVAudioPlayer?

    public override init() {
        super.init()
    }

    public func playChime(_ resource: ChimeResource) {
        stop()
        playedChimes.append(resource)
        if let url = AudioResourceLocator.url(for: resource.rawValue),
           let audioPlayer = try? AVAudioPlayer(contentsOf: url) {
            audioPlayer.delegate = self
            self.player = audioPlayer
            audioPlayer.prepareToPlay()
            if audioPlayer.play() {
                return
            }
        }
        // System notification sound fallback when custom chime unavailable.
        AudioServicesPlaySystemSound(1007)
    }

    public func stop() {
        player?.stop()
        player = nil
    }

    public nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in
            self.player = nil
        }
    }
}

/// In-memory mock chime player for deterministic ViewModel tests.
@MainActor
public final class MockChimePlayer: ChimePlayerProtocol {
    public private(set) var playedChimes: [ChimeResource] = []
    public init() {}
    public func playChime(_ resource: ChimeResource) {
        playedChimes.append(resource)
    }
    public func stop() {}
}

@MainActor
public protocol HapticManagerProtocol: AnyObject {
    var actions: [String] { get }
    func click()
    func tick()
    func heavyClick()
    func timerComplete()
}

@MainActor
public final class HapticManager: HapticManagerProtocol {
    public private(set) var actions: [String] = []

    public init() {}

    public func click() {
        actions.append("click")
        let gen = UIImpactFeedbackGenerator(style: .light)
        gen.impactOccurred()
    }

    public func tick() {
        actions.append("tick")
        let gen = UISelectionFeedbackGenerator()
        gen.selectionChanged()
    }

    public func heavyClick() {
        actions.append("heavyClick")
        let gen = UIImpactFeedbackGenerator(style: .medium)
        gen.impactOccurred()
    }

    public func timerComplete() {
        actions.append("timerComplete")
        let gen = UINotificationFeedbackGenerator()
        gen.notificationOccurred(.success)
    }
}

@MainActor
public final class MockHapticManager: HapticManagerProtocol {
    public private(set) var actions: [String] = []
    public init() {}
    public func click() { actions.append("click") }
    public func tick() { actions.append("tick") }
    public func heavyClick() { actions.append("heavyClick") }
    public func timerComplete() { actions.append("timerComplete") }
}

/// Schedules local notifications when focus/break sessions complete while app is backgrounded.
public protocol FocusNotificationSchedulerProtocol {
    func requestAuthorization()
    func scheduleSessionEnd(afterSeconds seconds: TimeInterval, isBreak: Bool)
    func cancelPendingNotifications()
}

public final class FocusNotificationScheduler: FocusNotificationSchedulerProtocol {
    public init() {}

    public func requestAuthorization() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    public func scheduleSessionEnd(afterSeconds seconds: TimeInterval, isBreak: Bool) {
        cancelPendingNotifications()
        guard seconds > 0 else { return }
        let content = UNMutableNotificationContent()
        content.title = isBreak ? "Break Over!" : "Focus Session Complete!"
        content.body = isBreak ? "Time to get back to focus." : "Great work! Take a well-earned break."
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)
        let request = UNNotificationRequest(
            identifier: isBreak ? "ambio.break.complete" : "ambio.focus.complete",
            content: content,
            trigger: trigger
        )
        UNUserNotificationCenter.current().add(request, withCompletionHandler: nil)
    }

    public func cancelPendingNotifications() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [
            "ambio.focus.complete",
            "ambio.break.complete"
        ])
    }
}

public final class MockNotificationScheduler: FocusNotificationSchedulerProtocol {
    public var requestedAuth = false
    public var scheduled: [(seconds: TimeInterval, isBreak: Bool)] = []
    public var cancelCount = 0

    public init() {}

    public func requestAuthorization() { requestedAuth = true }
    public func scheduleSessionEnd(afterSeconds seconds: TimeInterval, isBreak: Bool) {
        scheduled.append((seconds, isBreak))
    }
    public func cancelPendingNotifications() {
        cancelCount += 1
    }
}
