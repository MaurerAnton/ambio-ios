// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import AmbioCore

/// Paints the near-black ground and three soft radial blobs matching upstream `MixGradientBackground.kt`.
public struct MixGradientBackground: View {
    public let gradient: MixGradient
    public let panoramaIndex: Int
    public let panoramaCount: Int

    private static let anchors: [(CGFloat, CGFloat)] = [
        (0.12, 0.04),
        (0.92, 0.42),
        (0.26, 1.00)
    ]
    private static let blobAlpha: CGFloat = 0.8
    private static let blobRadius: CGFloat = 0.75

    public init(gradient: MixGradient, panoramaIndex: Int = 0, panoramaCount: Int = 1) {
        self.gradient = gradient
        self.panoramaIndex = panoramaIndex
        self.panoramaCount = panoramaCount
    }

    public var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let height = geo.size.height
            let virtualWidth = width * CGFloat(max(1, panoramaCount))
            let originX = -width * CGFloat(panoramaIndex)
            let radius = max(virtualWidth, height) * Self.blobRadius

            ZStack {
                gradient.swiftBaseColor
                ForEach(0..<3, id: \.self) { index in
                    let anchor = Self.anchors[index]
                    let stopColor = gradient.swiftStops[index]
                    RadialGradient(
                        colors: [
                            stopColor.opacity(Self.blobAlpha),
                            stopColor.opacity(0.0)
                        ],
                        center: .init(
                            x: (originX + virtualWidth * anchor.0) / max(1, width),
                            y: anchor.1
                        ),
                        startRadius: 0,
                        endRadius: radius
                    )
                }
            }
        }
        .ignoresSafeArea()
        .animation(.easeInOut(duration: AmbioTheme.animationDuration), value: gradient)
        .allowsHitTesting(false)
    }
}

/// 60fps ambient particle simulation overlay matching upstream `ParticleField` + `ParticleRenderer`.
public struct AmbientEffectsCanvas: View {
    public let isPlaying: Bool
    public let mix: [ActiveSound]
    public let effectsEnabled: Bool

    @State private var field = ParticleField(seed: 0xA1B2_3C4D)
    @State private var lastTick: Date = Date()

    public init(isPlaying: Bool, mix: [ActiveSound], effectsEnabled: Bool) {
        self.isPlaying = isPlaying
        self.mix = mix
        self.effectsEnabled = effectsEnabled
    }

    public var body: some View {
        if !effectsEnabled {
            EmptyView()
        } else {
            TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { context in
                Canvas { ctx, size in
                    guard size.width > 0, size.height > 0 else { return }
                    let sources = mix.map { FieldSource(type: $0.sound.particleType, weight: $0.level) }
                    let density: Float = 2.0
                    let deltaMs = Float(max(0.0, min(100.0, context.date.timeIntervalSince(lastTick) * 1000.0)))
                    _ = deltaMs
                    for particle in field.particles {
                        let alpha = Double(particle.baseAlpha * particle.lifeAlpha * field.intensity)
                        guard alpha > 0.01 else { continue }
                        let palette = particle.type.palette
                        let color = palette[particle.colorIndex % palette.count].swiftUIColor
                        let rect = CGRect(
                            x: CGFloat(particle.x - particle.radiusPx),
                            y: CGFloat(particle.y - particle.radiusPx),
                            width: CGFloat(particle.radiusPx * 2),
                            height: CGFloat(particle.radiusPx * 2)
                        )
                        if particle.type == .droplet {
                            ctx.fill(
                                Path(ellipseIn: rect),
                                with: .color(color.opacity(alpha))
                            )
                        } else {
                            let spec = ParticleSpec.spec(for: particle.type)
                            let gradient = Gradient(colors: [
                                color.opacity(alpha),
                                color.opacity(alpha * (spec.additive ? 0.45 : 0.8)),
                                color.opacity(0.0)
                            ])
                            ctx.fill(
                                Path(ellipseIn: rect),
                                with: .radialGradient(
                                    gradient,
                                    center: CGPoint(x: CGFloat(particle.x), y: CGFloat(particle.y)),
                                    startRadius: 0,
                                    endRadius: CGFloat(max(1, particle.radiusPx))
                                )
                            )
                        }
                    }
                }
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .task(id: isPlaying) {
                await runSimulationLoop()
            }
        }
    }

    private func runSimulationLoop() async {
        lastTick = Date()
        while !Task.isCancelled {
            try? await Task.sleep(nanoseconds: 16_666_666)
            let now = Date()
            let deltaMs = Float(max(0.0, min(100.0, now.timeIntervalSince(lastTick) * 1000.0)))
            lastTick = now
            let sources = mix.map { FieldSource(type: $0.sound.particleType, weight: $0.level) }
            let size = UIScreen.main.bounds.size
            field.update(
                deltaMs: deltaMs,
                isPlaying: isPlaying,
                sources: sources,
                widthPx: Float(size.width * 2.0),
                heightPx: Float(size.height * 2.0),
                density: 2.0
            )
        }
    }
}
