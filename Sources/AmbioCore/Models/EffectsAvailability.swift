// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// Reasons ambient particle effects might be curtailed to protect battery or accessibility.
public struct EffectsAvailability: Equatable, Sendable {
    public let reduceMotionEnabled: Bool
    public let lowPowerModeEnabled: Bool

    public init(reduceMotionEnabled: Bool = false, lowPowerModeEnabled: Bool = false) {
        self.reduceMotionEnabled = reduceMotionEnabled
        self.lowPowerModeEnabled = lowPowerModeEnabled
    }

    /// Mirrors upstream `EffectsAvailability.kt`: disables heavy particle animations under
    /// system Reduce Motion or Low Power Mode.
    public var isAllowed: Bool {
        !reduceMotionEnabled && !lowPowerModeEnabled
    }

    /// Recommended simulation budget scaled down when battery is constrained.
    public func effectiveParticleBudget(base: Int = ParticleBudget.particleBudget) -> Int {
        if reduceMotionEnabled { return 0 }
        if lowPowerModeEnabled { return base / 2 }
        return base
    }
}

/// Adaptive display tier matching upstream `PaneLayout.kt` breakpoints (compact vs expanded at 840pt).
public enum PaneLayout: Equatable, Sendable {
    case compact
    case expanded

    public static let expandedThreshold: Double = 840.0

    public static func forWidth(_ width: Double) -> PaneLayout {
        width >= expandedThreshold ? .expanded : .compact
    }
}

/// Responsive sizing helpers matching upstream `HomeScreen.kt` + `TimerDisplay`.
public struct ResponsiveMetrics: Equatable, Sendable {
    public let isSmallScreen: Bool
    public let isVerySmallScreen: Bool
    public let timerDisplaySize: Double
    public let verticalPadding: Double
    public let sectionSpacing: Double
    public let controlsSpacing: Double
    public let playButtonSize: Double
    public let resetButtonSize: Double
    public let pinTransport: Bool

    public init(height: Double, width: Double) {
        let small = height < 600.0
        let verySmall = height < 500.0
        self.isSmallScreen = small
        self.isVerySmallScreen = verySmall
        if verySmall {
            self.timerDisplaySize = min(200.0, width * 0.55)
        } else if small {
            self.timerDisplaySize = min(240.0, width * 0.60)
        } else {
            self.timerDisplaySize = min(300.0, width * 0.75)
        }
        self.verticalPadding = small ? 12.0 : 24.0
        self.sectionSpacing = small ? 12.0 : 24.0
        self.controlsSpacing = small ? 16.0 : 24.0
        self.playButtonSize = small ? 60.0 : 76.0
        self.resetButtonSize = small ? 40.0 : 48.0
        self.pinTransport = !verySmall
    }
}
