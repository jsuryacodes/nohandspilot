// The rules for which of Wispr's pastes belong to a wake word ("Pilot" … "open Chrome"). Pure, so they're tested.
import Foundation

struct WakeWindow {
    /// What to do with text Wispr just pasted.
    enum Paste: Equatable {
        case notMine         // no wake word: ordinary dictation, or "Pilot, …" with Wispr's own key
        case command         // it's the command, whatever it starts with
        case again           // a second paste right after the command: dropped
        case projectName     // "No Hands Pilot …": you were talking about it, not to it. Dropped
    }
    private var until = Date.distantPast, taken = false, wakes = 0

    /// Wispr's next paste is a command that hasn't come yet.
    func isWaiting(_ now: Date = Date()) -> Bool { now < until && !taken }

    /// The name was heard and Wispr is writing the command.
    mutating func started() {
        wakes += 1
        until = .distantFuture
        taken = false
    }

    /// It was "No Hands Pilot" after all: whatever Wispr sends now is dropped.
    mutating func cancelled(_ now: Date = Date()) {
        until = now + 3
        taken = true
    }

    /// You went quiet and Pilot stopped Wispr. Its text comes 0.4 s later (median of 2,598 in its history), within 1.1 s
    /// for 95%. If the microphone heard nothing, a late scrap still counts as the command and never lands in a text box.
    /// Returns this wake's number, to ask `gaveUp` about later.
    mutating func stopped(spoke: Bool, _ now: Date = Date()) -> Int {
        until = now + (spoke ? 2.5 : 1.5)
        return wakes
    }

    /// True if wake `id` never got its text. Late text is still never typed.
    mutating func gaveUp(on id: Int, _ now: Date = Date()) -> Bool {
        guard wakes == id, !taken else { return false }
        until = now + 2
        return true
    }

    mutating func paste(_ text: String, _ now: Date = Date()) -> Paste {
        guard now < until else { return .notMine }
        if taken { return .again }
        taken = true
        until = now + 1   // a scrap right after is dropped; "Pilot, dictate"'s own text comes later and types
        let letters = text.lowercased().filter(\.isLetter)
        return letters.hasPrefix("nohandspilot") || letters.hasPrefix("handspilot") ? .projectName : .command
    }
}
