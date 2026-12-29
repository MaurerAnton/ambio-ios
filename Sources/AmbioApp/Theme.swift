// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import AmbioCore

public extension RGBAColor {
    var swiftUIColor: Color {
        Color(.sRGB, red: red, green: green, blue: blue, opacity: alpha)
    }

    var uiColor: UIColor {
        UIColor(red: CGFloat(red), green: CGFloat(green), blue: CGFloat(blue), alpha: CGFloat(alpha))
    }
}

public extension MixGradient {
    var swiftBaseColor: Color { base.swiftUIColor }
    var swiftStops: [Color] { stops.map(\.swiftUIColor) }
}

public enum AmbioTheme {
    public static let animationDuration: Double = 0.4
    public static let expandedPaneThreshold: CGFloat = 840
    public static let contentMaxWidth: CGFloat = 520
}
