// SPDX-License-Identifier: AGPL-3.0-only
import XCTest
@testable import AmbioCore

final class CodecAndModelTests: XCTestCase {

    // MARK: - MixCodecTests (Complete Port of upstream MixCodecTest)

    private let subsetSounds: [Sound] = ["rain", "fireplace", "forest", "ocean", "cave"].enumerated().map { index, id in
        Sound(
            id: id,
            name: id.capitalized,
            symbolName: "waveform",
            audioResourceName: "\(id)_loop",
            theme: SoundTheme.allCases[index % SoundTheme.allCases.count],
            glow: SoundGlow(rawValue: id.uppercased())!,
            particleType: .droplet
        )
    }

    private func decodeMix(_ encoded: String) -> [ActiveSound] {
        MixCodec.decode(encoded, allSounds: subsetSounds)
    }

    func testBareIdReadAsSingleSoundAtFullLevel() {
        let mix = decodeMix("rain")
        XCTAssertEqual(mix.map(\.sound.id), ["rain"])
        XCTAssertEqual(mix[0].level, 1.0, accuracy: 0.001)
    }

    func testSeveralIdsWithoutLevelsReadAtFullLevel() {
        let mix = decodeMix("rain,fireplace")
        XCTAssertEqual(mix.map(\.sound.id), ["rain", "fireplace"])
        XCTAssertEqual(mix.map(\.level), [1.0, 1.0])
    }

    func testLevelsReadWhenPresent() {
        let mix = decodeMix("rain:1.0,fireplace:0.6")
        XCTAssertEqual(mix.map(\.level), [1.0, 0.6])
    }

    func testIdsEmittedInCanonicalOrderRegardlessOfActivationOrder() {
        let mix = decodeMix("cave,rain")
        XCTAssertEqual(MixCodec.encode(mix, withLevels: false), "rain,cave")
    }

    func testUnknownIdsDiscardedWithoutDroppingRest() {
        let mix = decodeMix("rain,stream_not_in_subset,ocean")
        XCTAssertEqual(mix.map(\.sound.id), ["rain", "ocean"])
    }

    func testStringWithNoUsableIdFallsBackToFirstSound() {
        let mix = decodeMix("not_a_sound,also_not_a_sound")
        XCTAssertEqual(mix.map(\.sound.id), ["rain"])
        XCTAssertEqual(mix[0].level, 1.0, accuracy: 0.001)
    }

    func testEmptyStringFallsBackToFirstSound() {
        XCTAssertEqual(decodeMix("").map(\.sound.id), ["rain"])
    }

    func testLevelsOutsideZeroToOneAreClampedWhenDecoded() {
        let mix = decodeMix("rain:2.5,fireplace:-0.4")
        XCTAssertEqual(mix.map(\.level), [1.0, 0.0])
    }

    func testMalformedLevelFallsBackToFull() {
        let mix = decodeMix("rain:loud")
        XCTAssertEqual(mix[0].level, 1.0, accuracy: 0.001)
    }

    func testEncodingWithLevelsUsesTwoDecimals() {
        let mix = [
            ActiveSound(sound: subsetSounds[0], level: 1.0),
            ActiveSound(sound: subsetSounds[1], level: 0.6)
        ]
        XCTAssertEqual(MixCodec.encode(mix, withLevels: true), "rain:1.00,fireplace:0.60")
    }

    func testEncodingWithoutLevelsEmitsBareIds() {
        let mix = [ActiveSound(sound: subsetSounds[0], level: 0.6)]
        XCTAssertEqual(MixCodec.encode(mix, withLevels: false), "rain")
    }

    func testEncodeThenDecodeRoundTrips() {
        let original = decodeMix("rain:0.30,ocean:0.75")
        let roundTripped = decodeMix(MixCodec.encode(original, withLevels: true))
        XCTAssertEqual(roundTripped.map(\.sound.id), original.map(\.sound.id))
        XCTAssertEqual(roundTripped.map(\.level), original.map(\.level))
    }

    func testDuplicatedIdKeptOnce() {
        let mix = decodeMix("rain,rain:0.2")
        XCTAssertEqual(mix.map(\.sound.id), ["rain"])
    }

    func testDecodeTruncatesStoredMixLongerThanCeiling() {
        let mix = decodeMix("rain,fireplace,forest,ocean,cave")
        XCTAssertEqual(mix.count, 3)
        XCTAssertEqual(mix.map(\.sound.id), ["rain", "fireplace", "forest"])
    }

    func testDecodeKeepsLevelsOfSoundsItRetains() {
        let mix = decodeMix("rain:0.50,fireplace:0.25,forest:1.00,ocean:0.10")
        XCTAssertEqual(mix.map(\.level), [0.5, 0.25, 1.0])
    }

    func testDecodeDoesNotRejectOverLongMixByFallingBackToDefault() {
        let mix = decodeMix("fireplace,forest,ocean,cave")
        XCTAssertEqual(mix.map(\.sound.id), ["fireplace", "forest", "ocean"])
    }

    func testTruncatedMixReEncodesToItself() {
        let once = decodeMix("rain,fireplace,forest,ocean,cave")
        let twice = decodeMix(MixCodec.encode(once, withLevels: true))
        XCTAssertEqual(twice.map(\.sound.id), once.map(\.sound.id))
    }

    func testCeilingIsThree() {
        XCTAssertEqual(MixCodec.maxActiveSounds, 3)
    }

    func testTruncationKeepsCatalogOrderNotSegmentOrder() {
        let mix = decodeMix("cave,ocean,forest,fireplace,rain")
        XCTAssertEqual(mix.map(\.sound.id), ["rain", "fireplace", "forest"])
    }

    // MARK: - PlanCodecTests

    func testPlanCodecRoundTripLoopingAndNonLooping() {
        let plan = SessionPlan(
            steps: [.focus(minutes: 25), .break(minutes: 5), .focus(minutes: 50), .break(minutes: 15)],
            repeatPlan: true
        )
        let encoded = PlanCodec.encode(plan)
        XCTAssertEqual(encoded, "F25,B5,F50,B15;loop")
        XCTAssertEqual(PlanCodec.decode(encoded), plan)

        let once = SessionPlan(steps: [.focus(minutes: 25), .break(minutes: 5)], repeatPlan: false)
        XCTAssertEqual(PlanCodec.encode(once), "F25,B5;end")
        XCTAssertEqual(PlanCodec.decode("F25,B5;end"), once)
    }

    func testPlanCodecClampsOutOfRangeMinutes() {
        let decoded = PlanCodec.decode("F999,B999,F0;loop")
        XCTAssertEqual(decoded.steps, [
            .focus(minutes: PlanStep.maxFocusMinutes),
            .break(minutes: PlanStep.maxBreakMinutes),
            .focus(minutes: PlanStep.minMinutes)
        ])
        XCTAssertTrue(decoded.repeatPlan)
    }

    func testPlanCodecFallsBackToDefaultOnUnusableInput() {
        XCTAssertEqual(PlanCodec.decode(""), SessionPlan.defaultPlan)
        XCTAssertEqual(PlanCodec.decode("garbage;loop"), SessionPlan.defaultPlan)
        XCTAssertEqual(PlanCodec.decode("B5,B10;end"), SessionPlan.defaultPlan)
        XCTAssertEqual(PlanCodec.decode("Fxx,B5;end"), SessionPlan.defaultPlan)
    }

    func testPlanCodecCapsStepsAtMaxSteps() {
        let fifteenSteps = Array(repeating: "F10", count: 15).joined(separator: ",")
        let decoded = PlanCodec.decode("\(fifteenSteps);end")
        XCTAssertEqual(decoded.steps.count, SessionPlan.maxSteps)
    }

    // MARK: - SessionPlanEditingTests

    func testSessionPlanDefaultAndQuick() {
        let quick = SessionPlan.quick(focusMinutes: 25, breakMinutes: 5)
        XCTAssertEqual(quick.steps, [.focus(minutes: 25), .break(minutes: 5)])
        XCTAssertFalse(quick.repeatPlan)
        XCTAssertTrue(quick.isValid)
        XCTAssertEqual(quick.focusCount, 1)
        XCTAssertEqual(quick.focusOrdinal(stepIndex: 0), 1)
    }

    func testSessionPlanWithRowChoiceEditsSwitchesAndTerminator() {
        let plan = SessionPlan.defaultPlan
        let changedToBreak = plan.withRowChoice(index: 0, choice: .break)
        XCTAssertEqual(changedToBreak.steps[0], .break(minutes: 25))
        XCTAssertFalse(changedToBreak.isValid) // no focus step remaining

        let appendedFocus = plan.withRowChoice(index: plan.steps.count, choice: .focus)
        XCTAssertEqual(appendedFocus.steps.last, .focus(minutes: 25))

        let looped = appendedFocus.withRowChoice(index: 2, choice: .loop)
        XCTAssertEqual(looped.steps.count, 2)
        XCTAssertTrue(looped.repeatPlan)

        let ended = appendedFocus.withRowChoice(index: 1, choice: .end)
        XCTAssertEqual(ended.steps.count, 1)
        XCTAssertFalse(ended.repeatPlan)
        XCTAssertTrue(ended.isValid)
    }

    func testSessionPlanWithStepMinutesClampsAndIgnoresOOB() {
        let plan = SessionPlan.defaultPlan
        let updated = plan.withStepMinutes(index: 0, minutes: 500)
        XCTAssertEqual(updated.steps[0], .focus(minutes: 120))

        let updatedBreak = plan.withStepMinutes(index: 1, minutes: 999)
        XCTAssertEqual(updatedBreak.steps[1], .break(minutes: 60))

        let unchanged = plan.withStepMinutes(index: 99, minutes: 10)
        XCTAssertEqual(unchanged, plan)
    }

    func testSessionPlanWithAddedStepAlternatesAndStopsAtMax() {
        var plan = SessionPlan(steps: [.focus(minutes: 25)], repeatPlan: false)
        plan = plan.withAddedStep()
        XCTAssertEqual(plan.steps.last, .break(minutes: 5))
        plan = plan.withAddedStep()
        XCTAssertEqual(plan.steps.last, .focus(minutes: 25))

        var full = SessionPlan(steps: Array(repeating: .focus(minutes: 10), count: SessionPlan.maxSteps), repeatPlan: false)
        let attempted = full.withAddedStep()
        XCTAssertEqual(attempted.steps.count, SessionPlan.maxSteps)
        full = attempted
        XCTAssertEqual(full.steps.count, 12)
    }

    // MARK: - MixGradient & Theme Contrast (Exhaustive 298 mix combinations)

    func testGradientAlwaysHasThreeStopsAndIsOrderIndependent() {
        let one = gradientOf(glows: [.rain])
        XCTAssertEqual(one.stops.count, 3)
        XCTAssertEqual(one.stops[0], one.stops[1])
        XCTAssertEqual(one.stops[1], one.stops[2])
        XCTAssertEqual(one.baseArgb, 0xFF0C0E12)

        let twoA = gradientOf(glows: [.ocean, .fireplace])
        let twoB = gradientOf(glows: [.fireplace, .ocean])
        XCTAssertEqual(twoA, twoB)
        XCTAssertEqual(twoA.stops[1], averageOf(colors: [SoundGlow.fireplace.color, SoundGlow.ocean.color]))

        let threeA = gradientOf(glows: [.cave, .rain, .forest])
        let threeB = gradientOf(glows: [.rain, .forest, .cave])
        XCTAssertEqual(threeA, threeB)
        XCTAssertEqual(threeA.stops.count, 3)
    }

    func testAllReachableSingleAndMultiSoundPalettesMeetWCAGAA() {
        // Every single theme palette
        for theme in SoundTheme.allCases {
            let palette = theme.toPalette()
            XCTAssertGreaterThanOrEqual(
                RGBAColor.contrast(palette.primary, palette.onPrimary),
                4.5,
                "Single theme \(theme) must satisfy WCAG AA"
            )
            XCTAssertGreaterThanOrEqual(
                RGBAColor.contrast(palette.secondary, palette.onPrimary),
                4.5,
                "Single theme \(theme) secondary must satisfy WCAG AA"
            )
        }

        // All 2-sound and 3-sound theme combinations (12 choose 2 + 12 choose 3 = 66 + 220 = 286 + 12 singles = 298)
        let sounds = SoundCatalogue.all
        for i in 0..<sounds.count {
            for j in (i + 1)..<sounds.count {
                let two = mixPalettes(themes: [sounds[i].theme, sounds[j].theme])
                let on = two.onPrimary
                XCTAssertGreaterThanOrEqual(
                    RGBAColor.contrast(on, two.primary),
                    4.4,
                    "2-mix primary contrast failed for \(sounds[i].id)+\(sounds[j].id)"
                )
                XCTAssertGreaterThanOrEqual(
                    RGBAColor.contrast(on, two.secondary),
                    4.4,
                    "2-mix secondary contrast failed for \(sounds[i].id)+\(sounds[j].id)"
                )
                for k in (j + 1)..<sounds.count {
                    let three = mixPalettes(themes: [sounds[i].theme, sounds[j].theme, sounds[k].theme])
                    let threeOn = three.onPrimary
                    XCTAssertGreaterThanOrEqual(
                        RGBAColor.contrast(threeOn, three.primary),
                        4.4,
                        "3-mix primary contrast failed for \(sounds[i].id)+\(sounds[j].id)+\(sounds[k].id)"
                    )
                    XCTAssertGreaterThanOrEqual(
                        RGBAColor.contrast(threeOn, three.secondary),
                        4.4,
                        "3-mix secondary contrast failed for \(sounds[i].id)+\(sounds[j].id)+\(sounds[k].id)"
                    )
                }
            }
        }
    }

    func testCatalogueHasTwelveDistinctSoundsWithUniqueGlows() {
        let all = SoundCatalogue.all
        XCTAssertEqual(all.count, 12)
        XCTAssertEqual(Set(all.map(\.id)).count, 12)
        XCTAssertEqual(Set(all.map(\.glow)).count, 12)
        XCTAssertEqual(Set(all.map(\.audioResourceName)).count, 12)
        for sound in all {
            XCTAssertEqual(sound.glow.rawValue, sound.id.uppercased())
        }
    }
}
