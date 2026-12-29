// SPDX-License-Identifier: AGPL-3.0-only
import XCTest
@testable import AmbioCore

final class ParticleAndEffectsTests: XCTestCase {

    // MARK: - BudgetAllocationTests

    func testEmptySourcesReturnsEmptyAllocation() {
        XCTAssertEqual(ParticleBudget.allocate(sources: []), [])
        XCTAssertEqual(ParticleBudget.allocate(sources: [], budget: 0), [])
    }

    func testSingleSourceReceivesClampedCeilingNotExceedingBudget() {
        // Rain (droplet) has ceiling 40
        let counts = ParticleBudget.allocate(sources: [FieldSource(type: .droplet, weight: 1.0)], budget: 60)
        XCTAssertEqual(counts, [40])

        // Cave (wisp) has ceiling 16
        let wispCounts = ParticleBudget.allocate(sources: [FieldSource(type: .wisp, weight: 1.0)], budget: 60)
        XCTAssertEqual(wispCounts, [16])
    }

    func testFloorReservedBeforeProportionalSplitPreventsOvershoot() {
        // Budget 36 with weights 1.0 / 0.05 / 0.05: upstream BudgetAllocationTest exact scenario
        let sources = [
            FieldSource(type: .droplet, weight: 1.0),
            FieldSource(type: .ember, weight: 0.05),
            FieldSource(type: .leaf, weight: 0.05)
        ]
        let counts = ParticleBudget.allocate(sources: sources, budget: 36, floorPerSource: 3)
        XCTAssertEqual(counts.reduce(0, +), 36)
        XCTAssertEqual(counts, [28, 4, 4])
        XCTAssertGreaterThanOrEqual(counts[1], 3)
        XCTAssertGreaterThanOrEqual(counts[2], 3)
    }

    func testLargestRemainderTieBreakUsesTypeOrdinalNotListIndex() {
        // DROPLET 0.25 and LEAF 0.75 tie on remainder .5 in a tight budget
        let a = [
            FieldSource(type: .droplet, weight: 0.25),
            FieldSource(type: .leaf, weight: 0.75)
        ]
        let b = [
            FieldSource(type: .leaf, weight: 0.75),
            FieldSource(type: .droplet, weight: 0.25)
        ]
        let countsA = ParticleBudget.allocate(sources: a, budget: 5, floorPerSource: 1)
        let countsB = ParticleBudget.allocate(sources: b, budget: 5, floorPerSource: 1)
        XCTAssertEqual(countsA, [2, 3])
        XCTAssertEqual(countsB, [3, 2])
    }

    func testCeilingAppliedAfterDistributionWithoutRedistribution() {
        let sources = [
            FieldSource(type: .droplet, weight: 1.0), // ceiling 40
            FieldSource(type: .ember, weight: 1.0),   // ceiling 32
            FieldSource(type: .wisp, weight: 1.0)     // ceiling 16
        ]
        let counts = ParticleBudget.allocate(sources: sources, budget: 60, floorPerSource: 3)
        XCTAssertLessThanOrEqual(counts[0], 40)
        XCTAssertLessThanOrEqual(counts[1], 32)
        XCTAssertLessThanOrEqual(counts[2], 16)
        XCTAssertEqual(counts[2], 16)
    }

    func testTinyBudgetShrinksFloorInsteadOfBreakingTotal() {
        let sources = [
            FieldSource(type: .droplet, weight: 1.0),
            FieldSource(type: .ember, weight: 1.0),
            FieldSource(type: .leaf, weight: 1.0)
        ]
        let counts = ParticleBudget.allocate(sources: sources, budget: 6, floorPerSource: 3)
        XCTAssertEqual(counts.reduce(0, +), 6)
        XCTAssertTrue(counts.allSatisfy { $0 == 2 })
    }

    // MARK: - ParticleFieldTests

    func testParticleLifeAlphaRampsInAndFadesOut() {
        let p = Particle(
            x: 0, y: 0, baseX: 0, vx: 0, vy: 0,
            radiusPx: 2, baseAlpha: 0.8,
            lifetimeMs: 1000, ageMs: 0, seed: 1, colorIndex: 0, type: .droplet
        )
        XCTAssertEqual(p.lifeAlpha, 0.0, accuracy: 0.001)
        XCTAssertTrue(p.isAlive)

        var mid = p
        mid.ageMs = 500
        XCTAssertEqual(mid.lifeAlpha, 1.0, accuracy: 0.001)

        var fading = p
        fading.ageMs = 850 // (1 - (0.85 - 0.70)/0.30) = 0.5
        XCTAssertEqual(fading.lifeAlpha, 0.5, accuracy: 0.01)

        var dead = p
        dead.ageMs = 1000
        XCTAssertFalse(dead.isAlive)
    }

    func testParticleFieldIntensityBuildsOverEightSecondsAndFadesOverThree() {
        let field = ParticleField(seed: 42)
        let sources = [FieldSource(type: .droplet, weight: 1.0)]

        // 80 ticks of 100ms = 8 seconds -> full intensity
        for _ in 0..<80 {
            field.update(deltaMs: 100, isPlaying: true, sources: sources, widthPx: 400, heightPx: 800, density: 2.0)
        }
        XCTAssertEqual(field.intensity, 1.0, accuracy: 0.02)
        XCTAssertGreaterThan(field.particles.count, 0)

        // 30 ticks of 100ms = 3 seconds -> back to 0 intensity
        for _ in 0..<30 {
            field.update(deltaMs: 100, isPlaying: false, sources: sources, widthPx: 400, heightPx: 800, density: 2.0)
        }
        XCTAssertEqual(field.intensity, 0.0, accuracy: 0.02)
    }

    func testParticleFieldIsDeterministicWithSameSeed() {
        let f1 = ParticleField(seed: 12345)
        let f2 = ParticleField(seed: 12345)
        let sources = [
            FieldSource(type: .droplet, weight: 0.7),
            FieldSource(type: .ember, weight: 0.5)
        ]
        for _ in 0..<40 {
            f1.update(deltaMs: 100, isPlaying: true, sources: sources, widthPx: 390, heightPx: 844, density: 2.0)
            f2.update(deltaMs: 100, isPlaying: true, sources: sources, widthPx: 390, heightPx: 844, density: 2.0)
        }
        XCTAssertEqual(f1.particles, f2.particles)
    }

    func testRestoreIntensityClampsToUnitRange() {
        let field = ParticleField()
        field.restoreIntensity(0.42)
        XCTAssertEqual(field.intensity, 0.42, accuracy: 0.001)
        field.restoreIntensity(5.0)
        XCTAssertEqual(field.intensity, 1.0, accuracy: 0.001)
        field.restoreIntensity(-2.0)
        XCTAssertEqual(field.intensity, 0.0, accuracy: 0.001)
    }

    // MARK: - EffectsAvailability & Layout Metrics

    func testEffectsAvailabilityRespectsReduceMotionAndLowPowerMode() {
        XCTAssertTrue(EffectsAvailability(reduceMotionEnabled: false, lowPowerModeEnabled: false).isAllowed)
        XCTAssertFalse(EffectsAvailability(reduceMotionEnabled: true, lowPowerModeEnabled: false).isAllowed)
        XCTAssertFalse(EffectsAvailability(reduceMotionEnabled: false, lowPowerModeEnabled: true).isAllowed)
        XCTAssertEqual(EffectsAvailability(reduceMotionEnabled: false, lowPowerModeEnabled: true).effectiveParticleBudget(), 30)
        XCTAssertEqual(EffectsAvailability(reduceMotionEnabled: true, lowPowerModeEnabled: false).effectiveParticleBudget(), 0)
    }

    func testPaneLayoutBreakpointAndResponsiveMetrics() {
        XCTAssertEqual(PaneLayout.forWidth(390), .compact)
        XCTAssertEqual(PaneLayout.forWidth(839), .compact)
        XCTAssertEqual(PaneLayout.forWidth(840), .expanded)
        XCTAssertEqual(PaneLayout.forWidth(1024), .expanded)

        let normal = ResponsiveMetrics(height: 844, width: 390)
        XCTAssertFalse(normal.isSmallScreen)
        XCTAssertFalse(normal.isVerySmallScreen)
        XCTAssertEqual(normal.playButtonSize, 76)
        XCTAssertTrue(normal.pinTransport)

        let landscapePhone = ResponsiveMetrics(height: 410, width: 844)
        XCTAssertTrue(landscapePhone.isVerySmallScreen)
        XCTAssertFalse(landscapePhone.pinTransport)
        XCTAssertEqual(landscapePhone.playButtonSize, 60)
    }

    // MARK: - MixGainCalculator & Transitions

    func testEqualPowerBusAttenuationMatchesUpstreamValues() {
        XCTAssertEqual(MixGainCalculator.equalPowerBusGain(trackCount: 0), 1.0, accuracy: 0.001)
        XCTAssertEqual(MixGainCalculator.equalPowerBusGain(trackCount: 1), 1.0, accuracy: 0.001)
        XCTAssertEqual(MixGainCalculator.equalPowerBusGain(trackCount: 2), 0.7071, accuracy: 0.001)
        XCTAssertEqual(MixGainCalculator.equalPowerBusGain(trackCount: 3), 0.5774, accuracy: 0.001)
        XCTAssertEqual(MixGainCalculator.totalPowerEnergy(trackLevels: [1.0, 1.0, 1.0]), 1.0, accuracy: 0.001)
    }

    func testCrossfadeStateAdvancesLinearlyToCompletion() {
        var fade = MixCrossfadeState(fromSoundIds: ["rain"], toSoundIds: ["cave"], progress: 0, durationMs: 1000)
        XCTAssertEqual(fade.outgoingGain, 1.0, accuracy: 0.001)
        XCTAssertEqual(fade.incomingGain, 0.0, accuracy: 0.001)

        fade.advance(byMs: 500)
        XCTAssertEqual(fade.progress, 0.5, accuracy: 0.001)
        XCTAssertEqual(fade.outgoingGain, 0.5, accuracy: 0.001)
        XCTAssertEqual(fade.incomingGain, 0.5, accuracy: 0.001)
        XCTAssertFalse(fade.isComplete)

        fade.advance(byMs: 600)
        XCTAssertTrue(fade.isComplete)
        XCTAssertEqual(fade.incomingGain, 1.0, accuracy: 0.001)
    }

    func testPomodoroCycleTrackerCountsStepsAndLongBreakSuggestion() {
        var tracker = PomodoroCycleTracker()
        XCTAssertFalse(tracker.shouldSuggestLongBreak)
        tracker.record(step: .focus(minutes: 25), completedAt: 1000)
        XCTAssertEqual(tracker.completedFocusSteps, 1)
        XCTAssertFalse(tracker.shouldSuggestLongBreak)
        tracker.record(step: .focus(minutes: 25), completedAt: 2000)
        tracker.record(step: .focus(minutes: 25), completedAt: 3000)
        XCTAssertEqual(tracker.completedFocusSteps, 3)
        XCTAssertTrue(tracker.shouldSuggestLongBreak)
    }
}
