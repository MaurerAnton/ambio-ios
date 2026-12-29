// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// One slot of a session plan. "Loop from here" and "End it here" are represented
/// as the plan's terminator (`SessionPlan.repeat`).
public enum PlanStep: Equatable, Hashable, Codable, Sendable {
    case focus(minutes: Int)
    case `break`(minutes: Int)

    public static let minMinutes = 1
    public static let maxFocusMinutes = 120
    public static let maxBreakMinutes = 60
    public static let defaultFocusMinutes = 25
    public static let defaultBreakMinutes = 5

    public var minutes: Int {
        switch self {
        case let .focus(minutes): return minutes
        case let .break(minutes): return minutes
        }
    }

    public var maxMinutes: Int {
        switch self {
        case .focus: return Self.maxFocusMinutes
        case .break: return Self.maxBreakMinutes
        }
    }

    public var isFocus: Bool {
        if case .focus = self { return true }
        return false
    }

    public var isBreak: Bool {
        if case .break = self { return true }
        return false
    }
}

/// What the dropdown on an editor row offers.
public enum PlanRowChoice: String, CaseIterable, Equatable, Hashable, Sendable {
    case focus = "FOCUS"
    case `break` = "BREAK"
    case loop = "LOOP"
    case end = "END"

    public var label: String {
        switch self {
        case .focus: return "Focus"
        case .break: return "Break"
        case .loop: return "Loop from here"
        case .end: return "End here"
        }
    }
}

/// An ordered list of steps and how it ends: `repeat` loops back to step 0 forever.
public struct SessionPlan: Equatable, Hashable, Codable, Sendable {
    public static let maxSteps = 12

    public var steps: [PlanStep]
    public var repeatPlan: Bool

    enum CodingKeys: String, CodingKey {
        case steps
        case repeatPlan = "repeat"
    }

    public init(steps: [PlanStep], repeatPlan: Bool) {
        self.steps = steps
        self.repeatPlan = repeatPlan
    }

    public var isValid: Bool {
        guard (1...Self.maxSteps).contains(steps.count) else { return false }
        guard steps.contains(where: \.isFocus) else { return false }
        return steps.allSatisfy { $0.minutes >= PlanStep.minMinutes && $0.minutes <= $0.maxMinutes }
    }

    public var focusCount: Int {
        steps.filter(\.isFocus).count
    }

    public var totalMinutes: Int {
        steps.reduce(0) { $0 + $1.minutes }
    }

    /// 1-based position of the focus step at or before `stepIndex` among the plan's focus steps.
    public func focusOrdinal(stepIndex: Int) -> Int {
        guard stepIndex >= 0 else { return 0 }
        return steps.prefix(stepIndex + 1).filter(\.isFocus).count
    }

    public static let defaultPlan = SessionPlan.quick(
        focusMinutes: PlanStep.defaultFocusMinutes,
        breakMinutes: PlanStep.defaultBreakMinutes
    )

    public static func quick(focusMinutes: Int, breakMinutes: Int) -> SessionPlan {
        SessionPlan(
            steps: [.focus(minutes: focusMinutes), .break(minutes: breakMinutes)],
            repeatPlan: false
        )
    }

    public func withRowChoice(index: Int, choice: PlanRowChoice) -> SessionPlan {
        switch choice {
        case .loop:
            let safeIndex = max(0, min(index, steps.count))
            return SessionPlan(steps: Array(steps.prefix(safeIndex)), repeatPlan: true)
        case .end:
            let safeIndex = max(0, min(index, steps.count))
            return SessionPlan(steps: Array(steps.prefix(safeIndex)), repeatPlan: false)
        case .focus, .break:
            let isFocus = (choice == .focus)
            if index >= 0 && index < steps.count {
                let minutes = steps[index].minutes
                var copy = steps
                copy[index] = Self.stepOf(isFocus: isFocus, minutes: minutes)
                return SessionPlan(steps: copy, repeatPlan: repeatPlan)
            } else if steps.count >= Self.maxSteps {
                return self
            } else {
                let minutes = isFocus ? PlanStep.defaultFocusMinutes : PlanStep.defaultBreakMinutes
                return SessionPlan(
                    steps: steps + [Self.stepOf(isFocus: isFocus, minutes: minutes)],
                    repeatPlan: repeatPlan
                )
            }
        }
    }

    public func withStepMinutes(index: Int, minutes: Int) -> SessionPlan {
        guard index >= 0 && index < steps.count else { return self }
        let step = steps[index]
        var copy = steps
        copy[index] = Self.stepOf(isFocus: step.isFocus, minutes: minutes)
        return SessionPlan(steps: copy, repeatPlan: repeatPlan)
    }

    /// Appends a step of the opposite kind to the last one (or focus if empty).
    public func withAddedStep() -> SessionPlan {
        guard steps.count < Self.maxSteps else { return self }
        let addFocus = !(steps.last?.isFocus ?? false)
        let minutes = addFocus ? PlanStep.defaultFocusMinutes : PlanStep.defaultBreakMinutes
        return SessionPlan(
            steps: steps + [Self.stepOf(isFocus: addFocus, minutes: minutes)],
            repeatPlan: repeatPlan
        )
    }

    private static func stepOf(isFocus: Bool, minutes: Int) -> PlanStep {
        if isFocus {
            return .focus(minutes: max(PlanStep.minMinutes, min(PlanStep.maxFocusMinutes, minutes)))
        } else {
            return .break(minutes: max(PlanStep.minMinutes, min(PlanStep.maxBreakMinutes, minutes)))
        }
    }
}

/// Exact port of upstream `PlanCodec.kt`.
/// Format: `F25,B5,F35,B15;loop` or `F25,B5;end`.
public enum PlanCodec {
    private static let loopToken = "loop"

    public static func encode(_ plan: SessionPlan) -> String {
        let body = plan.steps.map { step -> String in
            switch step {
            case let .focus(minutes): return "F\(minutes)"
            case let .break(minutes): return "B\(minutes)"
            }
        }.joined(separator: ",")
        return "\(body);\(plan.repeatPlan ? loopToken : "end")"
    }

    /// Never returns an invalid plan: anything unusable falls back to `SessionPlan.defaultPlan`.
    public static func decode(_ encoded: String) -> SessionPlan {
        let parts = encoded.split(separator: ";", maxSplits: 1, omittingEmptySubsequences: false)
        let body = parts.first.map(String.init) ?? ""
        let suffix = parts.count > 1 ? parts[1].trimmingCharacters(in: .whitespacesAndNewlines) : ""

        var steps: [PlanStep] = []
        for segment in body.split(separator: ",", omittingEmptySubsequences: false) {
            let trimmed = segment.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.count < 2 { continue }
            let firstChar = trimmed.first!
            let rest = String(trimmed.dropFirst())
            guard let rawMinutes = Int(rest) else { continue }
            switch firstChar.uppercased() {
            case "F":
                let clamped = max(PlanStep.minMinutes, min(PlanStep.maxFocusMinutes, rawMinutes))
                steps.append(.focus(minutes: clamped))
            case "B":
                let clamped = max(PlanStep.minMinutes, min(PlanStep.maxBreakMinutes, rawMinutes))
                steps.append(.break(minutes: clamped))
            default:
                continue
            }
            if steps.count >= SessionPlan.maxSteps { break }
        }

        let plan = SessionPlan(
            steps: steps,
            repeatPlan: suffix.lowercased() == loopToken
        )
        return plan.isValid ? plan : .defaultPlan
    }
}
