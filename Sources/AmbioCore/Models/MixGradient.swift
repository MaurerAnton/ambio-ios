// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// Per-sound glow colours for the dynamic gradient. Declaration order is catalogue order
/// matching upstream `SoundGlow.kt`.
public enum SoundGlow: String, CaseIterable, Equatable, Hashable, Sendable {
    case rain = "RAIN"
    case fireplace = "FIREPLACE"
    case cafe = "CAFE"
    case forest = "FOREST"
    case birds = "BIRDS"
    case crickets = "CRICKETS"
    case ocean = "OCEAN"
    case stream = "STREAM"
    case cave = "CAVE"
    case wind = "WIND"
    case whiteNoise = "WHITE_NOISE"
    case brownNoise = "BROWN_NOISE"

    public var color: RGBAColor {
        switch self {
        case .rain: return RGBAColor(argb: 0xFF181D3E)
        case .fireplace: return RGBAColor(argb: 0xFF582A1F)
        case .cafe: return RGBAColor(argb: 0xFF3D301A)
        case .forest: return RGBAColor(argb: 0xFF0D472F)
        case .birds: return RGBAColor(argb: 0xFF213007)
        case .crickets: return RGBAColor(argb: 0xFF062519)
        case .ocean: return RGBAColor(argb: 0xFF164062)
        case .stream: return RGBAColor(argb: 0xFF01454C)
        case .cave: return RGBAColor(argb: 0xFF50344B)
        case .wind: return RGBAColor(argb: 0xFF07222D)
        case .whiteNoise: return RGBAColor(argb: 0xFF3C3E3F)
        case .brownNoise: return RGBAColor(argb: 0xFF2E1A1D)
        }
    }

    public var ordinal: Int {
        switch self {
        case .rain: return 0
        case .fireplace: return 1
        case .cafe: return 2
        case .forest: return 3
        case .birds: return 4
        case .crickets: return 5
        case .ocean: return 6
        case .stream: return 7
        case .cave: return 8
        case .wind: return 9
        case .whiteNoise: return 10
        case .brownNoise: return 11
        }
    }
}

/// The near-black ground every mix is painted onto, under translucent blobs.
private let gradientBaseColor = RGBAColor(argb: 0xFF0C0E12)

/// Fixed stop count independent of `MixCodec.MAX_ACTIVE_SOUNDS`.
private let gradientStopCount = 3

/// Three colors and the ground they sit on — always three stops regardless of mix size.
public struct MixGradient: Equatable, Hashable, Sendable {
    public let base: RGBAColor
    public let stops: [RGBAColor]

    public init(base: RGBAColor, stops: [RGBAColor]) {
        precondition(stops.count == gradientStopCount, "A mix gradient always has \(gradientStopCount) stops")
        self.base = base
        self.stops = stops
    }

    public var baseArgb: UInt32 { base.argb }
    public var stopsArgb: [UInt32] { stops.map(\.argb) }
}

/// One stop per active sound, fixed at 3 stops regardless of how many sounds are playing.
/// Sorted by `SoundGlow.ordinal` first so output is independent of activation order.
public func gradientOf(glows: [SoundGlow]) -> MixGradient {
    precondition(!glows.isEmpty, "The active mix is never empty")
    precondition(
        glows.count <= MixCodec.maxActiveSounds,
        "The mix never holds more than \(MixCodec.maxActiveSounds) sounds"
    )

    let colors = glows.sorted { $0.ordinal < $1.ordinal }.map(\.color)
    let stops: [RGBAColor]
    switch colors.count {
    case 1:
        stops = [colors[0], colors[0], colors[0]]
    case 2:
        stops = [colors[0], averageOf(colors: colors), colors[1]]
    default:
        stops = colors
    }
    return MixGradient(base: gradientBaseColor, stops: stops)
}
