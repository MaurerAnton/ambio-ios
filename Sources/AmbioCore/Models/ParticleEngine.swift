// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

public enum ParticleType: String, CaseIterable, Equatable, Hashable, Sendable {
    case droplet = "DROPLET"
    case ember = "EMBER"
    case leaf = "LEAF"
    case bubble = "BUBBLE"
    case wisp = "WISP"
    case mote = "MOTE"

    public var ordinal: Int {
        switch self {
        case .droplet: return 0
        case .ember: return 1
        case .leaf: return 2
        case .bubble: return 3
        case .wisp: return 4
        case .mote: return 5
        }
    }

    /// Palette colors per particle type (4 variants per type, matching upstream `COLORS_PER_TYPE`).
    public var palette: [RGBAColor] {
        switch self {
        case .droplet:
            return [
                RGBAColor(argb: 0xFF8FB4F8),
                RGBAColor(argb: 0xFF6481EB),
                RGBAColor(argb: 0xFFA9C4FF),
                RGBAColor(argb: 0xFF4D68D6)
            ]
        case .ember:
            return [
                RGBAColor(argb: 0xFFFF8A2B),
                RGBAColor(argb: 0xFFE85D04),
                RGBAColor(argb: 0xFFFAA307),
                RGBAColor(argb: 0xFFFFC857)
            ]
        case .leaf:
            return [
                RGBAColor(argb: 0xFF44A178),
                RGBAColor(argb: 0xFF52B788),
                RGBAColor(argb: 0xFF74C69D),
                RGBAColor(argb: 0xFF2D6A4F)
            ]
        case .bubble:
            return [
                RGBAColor(argb: 0xFF48CAE4),
                RGBAColor(argb: 0xFF0087CE),
                RGBAColor(argb: 0xFF90E0EF),
                RGBAColor(argb: 0xFF0077B6)
            ]
        case .wisp:
            return [
                RGBAColor(argb: 0xFF927D6C),
                RGBAColor(argb: 0xFF9C8A7C),
                RGBAColor(argb: 0xFFB8A696),
                RGBAColor(argb: 0xFF6B5A4E)
            ]
        case .mote:
            return [
                RGBAColor(argb: 0xFFA3B0C4),
                RGBAColor(argb: 0xFFBAC5D2),
                RGBAColor(argb: 0xFFD0D8E4),
                RGBAColor(argb: 0xFF8391A8)
            ]
        }
    }
}

public struct ParticleSpec: Equatable, Sendable {
    public let type: ParticleType
    public let sizeDpMin: Float
    public let sizeDpMax: Float
    public let velocityXDpMin: Float
    public let velocityXDpMax: Float
    public let velocityYDpMin: Float
    public let velocityYDpMax: Float
    public let alphaMin: Float
    public let alphaMax: Float
    public let lifetimeMsMin: Int64
    public let lifetimeMsMax: Int64
    public let swayAmplitudeDp: Float
    public let ceiling: Int
    public let additive: Bool
    public let coreFraction: Float

    public static func spec(for type: ParticleType) -> ParticleSpec {
        specs[type.ordinal]
    }

    private static let specs: [ParticleSpec] = [
        ParticleSpec(
            type: .droplet,
            sizeDpMin: 2.0, sizeDpMax: 4.5,
            velocityXDpMin: -8, velocityXDpMax: 8,
            velocityYDpMin: 430, velocityYDpMax: 660,
            alphaMin: 0.35, alphaMax: 0.75,
            lifetimeMsMin: 1400, lifetimeMsMax: 2200,
            swayAmplitudeDp: 0,
            ceiling: 40,
            additive: false,
            coreFraction: 0.45
        ),
        ParticleSpec(
            type: .ember,
            sizeDpMin: 2.0, sizeDpMax: 4.0,
            velocityXDpMin: -12, velocityXDpMax: 12,
            velocityYDpMin: -60, velocityYDpMax: -32,
            alphaMin: 0.55, alphaMax: 0.90,
            lifetimeMsMin: 3000, lifetimeMsMax: 5000,
            swayAmplitudeDp: 0,
            ceiling: 32,
            additive: true,
            coreFraction: 0.22
        ),
        ParticleSpec(
            type: .leaf,
            sizeDpMin: 3.5, sizeDpMax: 6.5,
            velocityXDpMin: 8, velocityXDpMax: 24,
            velocityYDpMin: 24, velocityYDpMax: 46,
            alphaMin: 0.50, alphaMax: 0.80,
            lifetimeMsMin: 5000, lifetimeMsMax: 8000,
            swayAmplitudeDp: 16,
            ceiling: 28,
            additive: false,
            coreFraction: 0
        ),
        ParticleSpec(
            type: .bubble,
            sizeDpMin: 3.0, sizeDpMax: 6.0,
            velocityXDpMin: -6, velocityXDpMax: 6,
            velocityYDpMin: -40, velocityYDpMax: -20,
            alphaMin: 0.40, alphaMax: 0.70,
            lifetimeMsMin: 4000, lifetimeMsMax: 7000,
            swayAmplitudeDp: 5,
            ceiling: 32,
            additive: false,
            coreFraction: 0.15
        ),
        ParticleSpec(
            type: .wisp,
            sizeDpMin: 14, sizeDpMax: 26,
            velocityXDpMin: -12, velocityXDpMax: 12,
            velocityYDpMin: -16, velocityYDpMax: 16,
            alphaMin: 0.08, alphaMax: 0.18,
            lifetimeMsMin: 4000, lifetimeMsMax: 7000,
            swayAmplitudeDp: 0,
            ceiling: 16,
            additive: true,
            coreFraction: 0
        ),
        ParticleSpec(
            type: .mote,
            sizeDpMin: 1.5, sizeDpMax: 3.0,
            velocityXDpMin: -6, velocityXDpMax: 6,
            velocityYDpMin: -10, velocityYDpMax: 10,
            alphaMin: 0.10, alphaMax: 0.24,
            lifetimeMsMin: 5000, lifetimeMsMax: 9000,
            swayAmplitudeDp: 8,
            ceiling: 24,
            additive: true,
            coreFraction: 0.10
        )
    ]
}

public struct FieldSource: Equatable, Hashable, Sendable {
    public let type: ParticleType
    public let weight: Float

    public init(type: ParticleType, weight: Float) {
        self.type = type
        self.weight = weight
    }
}

public enum ParticleBudget {
    public static let particleBudget = 60
    public static let floorPerSource = 3

    /// Exact port of upstream `BudgetAllocation.kt`.
    /// Reserves floor per source before proportional split, distributes remainder by
    /// largest remainder with deterministic `ParticleType.ordinal` tie-breaking, then
    /// applies per-type ceilings without redistributing freed budget.
    public static func allocate(
        sources: [FieldSource],
        budget: Int = particleBudget,
        floorPerSource: Int = floorPerSource
    ) -> [Int] {
        let n = sources.count
        if n == 0 { return [] }

        let effectiveFloor = min(floorPerSource, budget / n)
        let remainder = max(0, budget - effectiveFloor * n)
        let totalWeight = sources.reduce(0.0) { $0 + Double($1.weight) }

        var exact = [Double](repeating: 0, count: n)
        for i in 0..<n {
            let share: Double
            if totalWeight > 0.0 {
                share = Double(remainder) * Double(sources[i].weight) / totalWeight
            } else {
                share = Double(remainder) / Double(n)
            }
            exact[i] = Double(effectiveFloor) + share
        }

        var counts = exact.map { Int(floor($0)) }
        var leftover = budget - counts.reduce(0, +)

        let byFraction = (0..<n).sorted { lhs, rhs in
            let lhsFrac = exact[lhs] - Double(counts[lhs])
            let rhsFrac = exact[rhs] - Double(counts[rhs])
            if lhsFrac != rhsFrac {
                return lhsFrac > rhsFrac
            }
            return sources[lhs].type.ordinal < sources[rhs].type.ordinal
        }

        var idx = 0
        while leftover > 0 && n > 0 {
            counts[byFraction[idx % n]] += 1
            leftover -= 1
            idx += 1
        }

        for i in 0..<n {
            let ceiling = ParticleSpec.spec(for: sources[i].type).ceiling
            counts[i] = min(counts[i], ceiling)
        }
        return counts
    }
}

public struct Particle: Equatable, Sendable {
    public var x: Float
    public var y: Float
    public var baseX: Float
    public var vx: Float
    public var vy: Float
    public let radiusPx: Float
    public let baseAlpha: Float
    public let lifetimeMs: Int64
    public var ageMs: Int64
    public let seed: Float
    public let colorIndex: Int
    public let type: ParticleType

    private static let fadeInDuration: Float = 0.15
    private static let fadeOutStart: Float = 0.70

    public var isAlive: Bool {
        ageMs < lifetimeMs
    }

    public var lifeAlpha: Float {
        guard lifetimeMs > 0 else { return 0 }
        let progress = Float(ageMs) / Float(lifetimeMs)
        let raw: Float
        if progress < Self.fadeInDuration {
            raw = progress / Self.fadeInDuration
        } else if progress > Self.fadeOutStart {
            raw = 1.0 - (progress - Self.fadeOutStart) / (1.0 - Self.fadeOutStart)
        } else {
            raw = 1.0
        }
        return max(0.0, min(1.0, raw))
    }
}

/// Deterministic seedable PRNG (SplitMix64) so particle simulations replay identically in tests.
public struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    public init(seed: UInt64) {
        self.state = seed
    }

    public mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }

    mutating func nextFloat() -> Float {
        Float(next() >> 40) / Float(1 << 24)
    }

    mutating func nextInt(bound: Int) -> Int {
        guard bound > 0 else { return 0 }
        return Int(next() % UInt64(bound))
    }
}

/// Exact port of upstream `ParticleField.kt`.
public final class ParticleField {
    public static let intensityBuildupDurationMs: Float = 8000.0
    public static let intensityFadeoutDurationMs: Float = 3000.0
    public static let maxDeltaMs: Float = 100.0

    private static let spawnGate: Float = 0.01
    private static let swayPeriodMs: Float = 900.0
    private static let emberDriftDp: Float = 26.0
    private static let emberDriftDecay: Float = 0.9
    private static let spawnMarginDp: Float = 24.0
    private static let cullMarginDp: Float = 32.0

    private var rng: SeededGenerator
    private let budget: Int
    private let floorPerSource: Int

    public private(set) var particles: [Particle] = []
    public private(set) var intensity: Float = 0

    private var spawnAccumulator: [Float]
    private var cachedSources: [FieldSource] = []
    private var cachedQuotas: [Int] = []

    public init(seed: UInt64 = 0xA1B2_3C4D, budget: Int = ParticleBudget.particleBudget, floorPerSource: Int = ParticleBudget.floorPerSource) {
        self.rng = SeededGenerator(seed: seed)
        self.budget = budget
        self.floorPerSource = floorPerSource
        self.spawnAccumulator = [Float](repeating: 0, count: ParticleType.allCases.count)
    }

    public func restoreIntensity(_ value: Float) {
        intensity = max(0.0, min(1.0, value))
    }

    public func clear() {
        particles.removeAll(keepingCapacity: true)
        intensity = 0
        cachedSources = []
        cachedQuotas = []
        spawnAccumulator = [Float](repeating: 0, count: ParticleType.allCases.count)
    }

    public func update(
        deltaMs: Float,
        isPlaying: Bool,
        sources: [FieldSource],
        widthPx: Float,
        heightPx: Float,
        density: Float
    ) {
        let clamped = max(0.0, min(deltaMs, Self.maxDeltaMs))
        updateIntensity(deltaMs: clamped, isPlaying: isPlaying)

        let activeTypes = Set(sources.map(\.type))
        for type in ParticleType.allCases where !activeTypes.contains(type) {
            spawnAccumulator[type.ordinal] = 0
        }

        if widthPx <= 0 || heightPx <= 0 { return }

        if isPlaying && intensity > Self.spawnGate {
            spawn(deltaMs: clamped, sources: sources, widthPx: widthPx, heightPx: heightPx, density: density)
        }
        integrate(deltaMs: clamped, density: density)
        cull(widthPx: widthPx, heightPx: heightPx, density: density)
    }

    private func updateIntensity(deltaMs: Float, isPlaying: Bool) {
        let target: Float = isPlaying ? 1.0 : 0.0
        if intensity < target {
            intensity = min(target, intensity + deltaMs / Self.intensityBuildupDurationMs)
        } else if intensity > target {
            intensity = max(0.0, intensity - deltaMs / Self.intensityFadeoutDurationMs)
        }
    }

    private func spawn(
        deltaMs: Float,
        sources: [FieldSource],
        widthPx: Float,
        heightPx: Float,
        density: Float
    ) {
        let quotas = quotasFor(sources: sources)
        let deltaSeconds = deltaMs / 1000.0

        for (index, source) in sources.enumerated() {
            let spec = ParticleSpec.spec(for: source.type)
            let quota = quotas[index]
            if quota <= 0 { continue }

            let meanLifeSeconds = Float(spec.lifetimeMsMin + spec.lifetimeMsMax) / 2000.0
            let rate = Float(quota) / max(0.001, meanLifeSeconds)

            spawnAccumulator[source.type.ordinal] += rate * deltaSeconds
            while spawnAccumulator[source.type.ordinal] >= 1.0 {
                spawnAccumulator[source.type.ordinal] -= 1.0
                if countOf(type: source.type) >= quota { break }
                particles.append(newParticle(spec: spec, widthPx: widthPx, heightPx: heightPx, density: density))
            }
        }
    }

    private func countOf(type: ParticleType) -> Int {
        particles.reduce(0) { $0 + ($1.type == type ? 1 : 0) }
    }

    private func quotasFor(sources: [FieldSource]) -> [Int] {
        if sources != cachedSources {
            cachedSources = sources
            cachedQuotas = ParticleBudget.allocate(
                sources: sources,
                budget: budget,
                floorPerSource: floorPerSource
            )
        }
        return cachedQuotas
    }

    private func newParticle(spec: ParticleSpec, widthPx: Float, heightPx: Float, density: Float) -> Particle {
        let margin = Self.spawnMarginDp * density
        let x: Float
        let y: Float
        switch spec.type {
        case .droplet:
            x = rng.nextFloat() * widthPx
            y = -margin
        case .ember:
            x = widthPx * (0.15 + rng.nextFloat() * 0.7)
            y = heightPx + margin
        case .leaf:
            x = -margin + rng.nextFloat() * (widthPx * 0.9 + margin)
            y = -margin + rng.nextFloat() * (heightPx * 0.35 + margin)
        case .bubble:
            x = rng.nextFloat() * widthPx
            y = heightPx + margin
        case .wisp, .mote:
            x = rng.nextFloat() * widthPx
            y = rng.nextFloat() * heightPx
        }

        let span = spec.lifetimeMsMax - spec.lifetimeMsMin
        let lifetime = spec.lifetimeMsMin + Int64(rng.nextFloat() * Float(span))
        return Particle(
            x: x,
            y: y,
            baseX: x,
            vx: inRange(spec.velocityXDpMin, spec.velocityXDpMax) * density,
            vy: inRange(spec.velocityYDpMin, spec.velocityYDpMax) * density,
            radiusPx: inRange(spec.sizeDpMin, spec.sizeDpMax) * density,
            baseAlpha: inRange(spec.alphaMin, spec.alphaMax),
            lifetimeMs: lifetime,
            ageMs: 0,
            seed: rng.nextFloat() * 100.0,
            colorIndex: rng.nextInt(bound: 4),
            type: spec.type
        )
    }

    private func integrate(deltaMs: Float, density: Float) {
        let deltaSeconds = deltaMs / 1000.0
        for index in particles.indices {
            let spec = ParticleSpec.spec(for: particles[index].type)
            particles[index].ageMs += Int64(deltaMs)

            if particles[index].type == .ember {
                let push = (rng.nextFloat() - 0.5) * Self.emberDriftDp * density
                particles[index].vx += (push - particles[index].vx * Self.emberDriftDecay) * deltaSeconds
            }

            particles[index].baseX += particles[index].vx * deltaSeconds
            particles[index].y += particles[index].vy * deltaSeconds

            if spec.swayAmplitudeDp > 0 {
                let ageSec = Float(particles[index].ageMs) / Self.swayPeriodMs
                particles[index].x = particles[index].baseX + sin(ageSec + particles[index].seed) * spec.swayAmplitudeDp * density
            } else {
                particles[index].x = particles[index].baseX
            }
        }
    }

    private func cull(widthPx: Float, heightPx: Float, density: Float) {
        particles.removeAll { particle in
            let margin = particle.radiusPx + Self.cullMarginDp * density
            return !particle.isAlive
                || particle.x < -margin || particle.x > widthPx + margin
                || particle.y < -margin || particle.y > heightPx + margin
        }
    }

    private func inRange(_ minVal: Float, _ maxVal: Float) -> Float {
        minVal + rng.nextFloat() * (maxVal - minVal)
    }
}
