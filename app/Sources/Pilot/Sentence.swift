// Sentence: one thing you said, and how far Pilot is with it. A value, so every state can be drawn and tested without
// running anything. The tongue, the menu and the command bar all draw it.
import Foundation
import PilotBrain

struct Sentence: Equatable {
    enum Outcome: Equatable {
        case doing(step: Int)                    // -1: heard, nothing started yet
        case done(seconds: Double)
        case missed(suggestion: String?)         // a part wasn't understood, so nothing ran
        case failed(step: Int, why: String)
    }
    enum PartState: Equatable { case waiting, doing(Double), done, missed, failed, notRun }   // doing: how much of it is done

    let id = UUID()                // a queued command may still be running when the next is shown
    let parts: [Readback.Part]
    let hands: [[Hand]]            // by step
    let says: [String]             // by step: "Opened Google Chrome"
    var notes: [Int: String] = [:] // by step: what it reports instead ("Clicked "Sign in"")
    var outcome = Outcome.doing(step: -1)
    /// Numbers are on screen and it's your turn: the last note says what to say.
    var asks = false

    init(_ readback: Readback, _ steps: [Step]) {
        parts = readback.parts
        hands = steps.map(\.hands)
        says = steps.map(\.say)
    }

    var words: String { parts.map { $0.words.map(\.text).joined(separator: " ") }.joined(separator: ", ") }
    /// The step being done now, if any.
    var current: Int? { if case .doing(let s) = outcome, s >= 0 { return s } else { return nil } }
    var isDone: Bool { if case .done = outcome { return true } else { return false } }
    /// Missed or failed: over to you.
    var needsYou: Bool { switch outcome { case .missed, .failed: return true; default: return false } }
    /// Was word `w` of `part` of any use? Not if the matcher skipped it, and not if nothing ran because of another part.
    func isLoud(_ w: Readback.Word, in part: Int) -> Bool {
        if case .missed = outcome, !parts[part].missed { return false }
        return w.used
    }

    func state(of part: Int) -> PartState {
        let p = parts[part]
        switch outcome {
        case .done: return .done
        case .missed: return p.missed ? .missed : .notRun
        case .doing(let s):
            if s >= p.steps.upperBound { return .done }
            return p.steps.contains(s) ? .doing(Double(s - p.steps.lowerBound) / Double(p.steps.count)) : .waiting
        case .failed(let s, _):
            if s >= p.steps.upperBound { return .done }
            return p.steps.contains(s) ? .failed : .notRun
        }
    }

    /// The line of text under the sentence.
    var status: String {
        switch outcome {
        case .doing(let s): return says.count > 1 ? "\(max(1, s + 1)) of \(says.count)" : ""
        case .done(let t): return asks ? ask.say : String(format: "Done in %.1f s", max(0.1, t))
        case .missed(let suggestion):
            let phrase = suggestion.map { "Try “\($0.replacingOccurrences(of: "\\{\\w+\\}", with: "…", options: .regularExpression))”. " } ?? ""
            return "Nothing ran. \(phrase)To teach it, say “teach that” and a command it knows."
        case .failed(_, let why): return why
        }
    }

    /// Numbers are up: "42 numbers. Say “click” and a number" is what it found, and what you say next.
    var ask: (found: String, say: String) {
        let halves = (notes[says.count - 1] ?? "").components(separatedBy: ". ")
        return halves.count < 2 ? ("", halves[0]) : (halves[0], halves.dropFirst().joined(separator: ". "))
    }

    /// What VoiceOver says, and what a reader without the picture needs.
    var spoken: String {
        let did = says.indices.map { notes[$0] ?? says[$0] }
        switch outcome {
        case .doing: return words
        case .done: return did.joined(separator: ", ")
        case .missed: return "Didn’t catch “\(parts.first(where: \.missed)?.words.map(\.text).joined(separator: " ") ?? words)”. " + status
        case .failed(let s, let why): return (did.prefix(max(0, s)) + [why]).joined(separator: ", ")
        }
    }
}
