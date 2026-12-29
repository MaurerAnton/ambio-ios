// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// A single ambient soundscape entry in the catalogue.
public struct Sound: Identifiable, Equatable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let symbolName: String
    public let audioResourceName: String
    public let theme: SoundTheme
    public let glow: SoundGlow
    public let particleType: ParticleType

    public init(
        id: String,
        name: String,
        symbolName: String,
        audioResourceName: String,
        theme: SoundTheme,
        glow: SoundGlow,
        particleType: ParticleType
    ) {
        self.id = id
        self.name = name
        self.symbolName = symbolName
        self.audioResourceName = audioResourceName
        self.theme = theme
        self.glow = glow
        self.particleType = particleType
    }
}

/// A sound that is currently part of the mix, with its own level (0...1).
public struct ActiveSound: Equatable, Hashable, Sendable {
    public let sound: Sound
    public let level: Float

    public init(sound: Sound, level: Float) {
        self.sound = sound
        self.level = level
    }
}

/// Exact port of upstream `SOUND_CATALOGUE` in `SoundRepositoryImpl.kt`.
/// Order matters twice: picker grid layout and canonical `MixCodec.encode` ordering.
public enum SoundCatalogue {
    public static let all: [Sound] = [
        Sound(
            id: "rain",
            name: "Rain",
            symbolName: "drop.fill",
            audioResourceName: "rain_loop",
            theme: .rain,
            glow: .rain,
            particleType: .droplet
        ),
        Sound(
            id: "fireplace",
            name: "Fireplace",
            symbolName: "flame.fill",
            audioResourceName: "fireplace_loop",
            theme: .fireplace,
            glow: .fireplace,
            particleType: .ember
        ),
        Sound(
            id: "cafe",
            name: "Café",
            symbolName: "cup.and.saucer.fill",
            audioResourceName: "cafe_loop",
            theme: .fireplace,
            glow: .cafe,
            particleType: .wisp
        ),
        Sound(
            id: "forest",
            name: "Forest",
            symbolName: "tree.fill",
            audioResourceName: "forest_loop",
            theme: .forest,
            glow: .forest,
            particleType: .leaf
        ),
        Sound(
            id: "birds",
            name: "Birds",
            symbolName: "bird.fill",
            audioResourceName: "birds_loop",
            theme: .forest,
            glow: .birds,
            particleType: .leaf
        ),
        Sound(
            id: "crickets",
            name: "Crickets",
            symbolName: "moon.stars.fill",
            audioResourceName: "crickets_loop",
            theme: .forest,
            glow: .crickets,
            particleType: .mote
        ),
        Sound(
            id: "ocean",
            name: "Ocean",
            symbolName: "water.waves",
            audioResourceName: "ocean_loop",
            theme: .ocean,
            glow: .ocean,
            particleType: .bubble
        ),
        Sound(
            id: "stream",
            name: "Stream",
            symbolName: "drop.triangle.fill",
            audioResourceName: "stream_loop",
            theme: .ocean,
            glow: .stream,
            particleType: .bubble
        ),
        Sound(
            id: "cave",
            name: "Cave",
            symbolName: "mountain.2.fill",
            audioResourceName: "cave_loop",
            theme: .cave,
            glow: .cave,
            particleType: .wisp
        ),
        Sound(
            id: "wind",
            name: "Wind",
            symbolName: "wind",
            audioResourceName: "wind_loop",
            theme: .cave,
            glow: .wind,
            particleType: .leaf
        ),
        Sound(
            id: "white_noise",
            name: "White Noise",
            symbolName: "waveform",
            audioResourceName: "white_noise_loop",
            theme: .noise,
            glow: .whiteNoise,
            particleType: .mote
        ),
        Sound(
            id: "brown_noise",
            name: "Brown Noise",
            symbolName: "aqi.medium",
            audioResourceName: "brown_noise_loop",
            theme: .noise,
            glow: .brownNoise,
            particleType: .mote
        )
    ]

    public static func sound(byId id: String) -> Sound? {
        all.first { $0.id == id }
    }
}
