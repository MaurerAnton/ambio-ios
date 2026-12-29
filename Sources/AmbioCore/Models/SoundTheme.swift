// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// Exact port of upstream `SoundTheme` enum with identical hand-tuned hex palettes.
public enum SoundTheme: String, CaseIterable, Equatable, Hashable, Sendable {
    case rain
    case fireplace
    case forest
    case ocean
    case cave
    case noise

    public var primaryColor: RGBAColor {
        switch self {
        case .rain: return RGBAColor(argb: 0xFF6481EB)
        case .fireplace: return RGBAColor(argb: 0xFFE85D04)
        case .forest: return RGBAColor(argb: 0xFF44A178)
        case .ocean: return RGBAColor(argb: 0xFF0087CE)
        case .cave: return RGBAColor(argb: 0xFF927D6C)
        case .noise: return RGBAColor(argb: 0xFFA3B0C4)
        }
    }

    public var onPrimaryColor: RGBAColor {
        switch self {
        case .rain: return RGBAColor(argb: 0xFF1A1F3C)
        case .fireplace: return RGBAColor(argb: 0xFF2D1810)
        case .forest: return RGBAColor(argb: 0xFF1B2E1F)
        case .ocean: return RGBAColor(argb: 0xFF0A1929)
        case .cave: return RGBAColor(argb: 0xFF1C1816)
        case .noise: return RGBAColor(argb: 0xFF0B0E13)
        }
    }

    public var secondaryColor: RGBAColor {
        switch self {
        case .rain: return RGBAColor(argb: 0xFF8B9DC3)
        case .fireplace: return RGBAColor(argb: 0xFFFAA307)
        case .forest: return RGBAColor(argb: 0xFF52B788)
        case .ocean: return RGBAColor(argb: 0xFF48CAE4)
        case .cave: return RGBAColor(argb: 0xFF9C8A7C)
        case .noise: return RGBAColor(argb: 0xFFBAC5D2)
        }
    }

    public var backgroundColor: RGBAColor {
        switch self {
        case .rain: return RGBAColor(argb: 0xFF1A1F3C)
        case .fireplace: return RGBAColor(argb: 0xFF2D1810)
        case .forest: return RGBAColor(argb: 0xFF1B2E1F)
        case .ocean: return RGBAColor(argb: 0xFF0A1929)
        case .cave: return RGBAColor(argb: 0xFF1C1816)
        case .noise: return RGBAColor(argb: 0xFF0B0E13)
        }
    }

    public var surfaceColor: RGBAColor {
        switch self {
        case .rain: return RGBAColor(argb: 0xFF252B4A)
        case .fireplace: return RGBAColor(argb: 0xFF3D2216)
        case .forest: return RGBAColor(argb: 0xFF243C2A)
        case .ocean: return RGBAColor(argb: 0xFF132F4C)
        case .cave: return RGBAColor(argb: 0xFF2A2420)
        case .noise: return RGBAColor(argb: 0xFF151A21)
        }
    }

    public var surfaceVariantColor: RGBAColor {
        switch self {
        case .rain: return RGBAColor(argb: 0xFF2E3555)
        case .fireplace: return RGBAColor(argb: 0xFF4D2E1E)
        case .forest: return RGBAColor(argb: 0xFF2D4A35)
        case .ocean: return RGBAColor(argb: 0xFF1A3D5C)
        case .cave: return RGBAColor(argb: 0xFF38302A)
        case .noise: return RGBAColor(argb: 0xFF20272F)
        }
    }

    public func toPalette() -> AmbioPalette {
        AmbioPalette(
            primary: primaryColor,
            onPrimary: onPrimaryColor,
            secondary: secondaryColor,
            background: backgroundColor,
            surface: surfaceColor,
            surfaceVariant: surfaceVariantColor
        )
    }
}
