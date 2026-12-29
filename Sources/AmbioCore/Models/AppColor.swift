// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// Pure Swift RGBA color value (0...1 channels) that mirrors upstream Compose Color logic
/// without depending on SwiftUI/UIKit in the core computation layer.
public struct RGBAColor: Equatable, Hashable, Sendable {
    public let red: Double
    public let green: Double
    public let blue: Double
    public let alpha: Double

    public init(red: Double, green: Double, blue: Double, alpha: Double = 1.0) {
        self.red = red
        self.green = green
        self.blue = blue
        self.alpha = alpha
    }

    /// Creates a color from an 8-digit ARGB hex integer (matching Android's `Color(0xFFxxxxxx)`).
    public init(argb: UInt32) {
        let a = Double((argb >> 24) & 0xFF) / 255.0
        let r = Double((argb >> 16) & 0xFF) / 255.0
        let g = Double((argb >> 8) & 0xFF) / 255.0
        let b = Double(argb & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b, alpha: a)
    }

    /// Creates a color from 8-bit RGB channels (0...255), matching Android's `Color(r, g, b)`.
    public init(r8: Int, g8: Int, b8: Int, a8: Int = 255) {
        self.init(
            red: Double(r8) / 255.0,
            green: Double(g8) / 255.0,
            blue: Double(b8) / 255.0,
            alpha: Double(a8) / 255.0
        )
    }

    public static let white = RGBAColor(red: 1, green: 1, blue: 1, alpha: 1)
    public static let black = RGBAColor(red: 0, green: 0, blue: 0, alpha: 1)

    public var red8: Int { Int((red * 255.0).rounded()) }
    public var green8: Int { Int((green * 255.0).rounded()) }
    public var blue8: Int { Int((blue * 255.0).rounded()) }
    public var alpha8: Int { Int((alpha * 255.0).rounded()) }

    public var argb: UInt32 {
        let a = UInt32(max(0, min(255, alpha8)))
        let r = UInt32(max(0, min(255, red8)))
        let g = UInt32(max(0, min(255, green8)))
        let b = UInt32(max(0, min(255, blue8)))
        return (a << 24) | (r << 16) | (g << 8) | b
    }

    public var hexString: String {
        String(format: "#%02X%02X%02X", red8, green8, blue8)
    }

    public func withAlpha(_ newAlpha: Double) -> RGBAColor {
        RGBAColor(red: red, green: green, blue: blue, alpha: max(0.0, min(1.0, newAlpha)))
    }
}

/// The six color roles the app themes, independent of where they came from.
public struct AmbioPalette: Equatable, Hashable, Sendable {
    public let primary: RGBAColor
    public let onPrimary: RGBAColor
    public let secondary: RGBAColor
    public let background: RGBAColor
    public let surface: RGBAColor
    public let surfaceVariant: RGBAColor

    public init(
        primary: RGBAColor,
        onPrimary: RGBAColor,
        secondary: RGBAColor,
        background: RGBAColor,
        surface: RGBAColor,
        surfaceVariant: RGBAColor
    ) {
        self.primary = primary
        self.onPrimary = onPrimary
        self.secondary = secondary
        self.background = background
        self.surface = surface
        self.surfaceVariant = surfaceVariant
    }

    public static let defaultRain = SoundTheme.rain.toPalette()
}

private let textContrastThreshold = 4.5
private let adjustStep = 0.01
private let maxAdjustSteps = 100

public extension RGBAColor {
    /// WCAG 2.1 relative luminance calculation matching upstream `Color.relativeLuminance()`.
    var relativeLuminance: Double {
        func channel(_ v: Double) -> Double {
            if v <= 0.03928 {
                return v / 12.92
            } else {
                return pow((v + 0.055) / 1.055, 2.4)
            }
        }
        return 0.2126 * channel(red) + 0.7152 * channel(green) + 0.0722 * channel(blue)
    }

    /// WCAG contrast ratio between two colors.
    static func contrast(_ a: RGBAColor, _ b: RGBAColor) -> Double {
        let la = a.relativeLuminance
        let lb = b.relativeLuminance
        return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)
    }

    fileprivate func lightenOneStep() -> RGBAColor {
        RGBAColor(
            red: (red * 255.0 + (255.0 - red * 255.0) * adjustStep / 255.0).clampedUnit,
            green: (green * 255.0 + (255.0 - green * 255.0) * adjustStep / 255.0).clampedUnit,
            blue: (blue * 255.0 + (255.0 - blue * 255.0) * adjustStep / 255.0).clampedUnit,
            alpha: alpha
        )
    }

    fileprivate func darkenOneStep() -> RGBAColor {
        RGBAColor(
            red: (red * (1.0 - adjustStep)).clampedUnit,
            green: (green * (1.0 - adjustStep)).clampedUnit,
            blue: (blue * (1.0 - adjustStep)).clampedUnit,
            alpha: alpha
        )
    }

    fileprivate func adjustedUntilLegible(against background: RGBAColor) -> RGBAColor {
        var result = self
        var steps = 0
        while RGBAColor.contrast(background, result) < textContrastThreshold && steps < maxAdjustSteps {
            if background == RGBAColor.black {
                result = result.lightenOneStep()
            } else {
                result = result.darkenOneStep()
            }
            steps += 1
        }
        return result
    }
}

private extension Double {
    var clampedUnit: Double {
        max(0.0, min(1.0, self))
    }
}

/// Per-channel arithmetic mean, half-up, in 8-bit space. Shared with `gradientOf`.
public func averageOf(colors: [RGBAColor]) -> RGBAColor {
    precondition(!colors.isEmpty, "Cannot average an empty color list")
    let count = Double(colors.count)
    let r = colors.reduce(0.0) { $0 + Double($1.red8) } / count
    let g = colors.reduce(0.0) { $0 + Double($1.green8) } / count
    let b = colors.reduce(0.0) { $0 + Double($1.blue8) } / count
    return RGBAColor(
        r8: Int(r.rounded()),
        g8: Int(g.rounded()),
        b8: Int(b.rounded())
    )
}

/// A single sound keeps its hand-tuned palette untouched. Two or more average all
/// six roles per channel, ignoring volume, then derive `onPrimary` and nudge
/// `primary` and `secondary` until WCAG AA legibility (>= 4.5) is satisfied.
public func mixPalettes(themes: [SoundTheme]) -> AmbioPalette {
    precondition(!themes.isEmpty, "The active mix is never empty")
    if themes.count == 1 {
        return themes[0].toPalette()
    }

    var primary = averageOf(colors: themes.map(\.primaryColor))
    var secondary = averageOf(colors: themes.map(\.secondaryColor))

    let candidates = [RGBAColor.white, RGBAColor.black]
    let on = candidates.max { lhs, rhs in
        let lhsScore = min(
            RGBAColor.contrast(lhs, primary),
            RGBAColor.contrast(lhs, secondary)
        )
        let rhsScore = min(
            RGBAColor.contrast(rhs, primary),
            RGBAColor.contrast(rhs, secondary)
        )
        return lhsScore < rhsScore
    } ?? RGBAColor.black

    primary = primary.adjustedUntilLegible(against: on)
    secondary = secondary.adjustedUntilLegible(against: on)

    return AmbioPalette(
        primary: primary,
        onPrimary: on,
        secondary: secondary,
        background: averageOf(colors: themes.map(\.backgroundColor)),
        surface: averageOf(colors: themes.map(\.surfaceColor)),
        surfaceVariant: averageOf(colors: themes.map(\.surfaceVariantColor))
    )
}
