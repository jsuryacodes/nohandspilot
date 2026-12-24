// Readback: a sentence as the screen shows it. Its parts in the order you said them, the words Pilot used, and what
// its hands do for each step. Pure, like the Brain, and the same as web/src/brain/readback.ts.
import Foundation

public struct Readback: Equatable {
    public struct Word: Equatable {
        public let text: String
        public let used: Bool   // false: a word the matcher skipped ("can you", "please")
        public init(_ text: String, used: Bool) { self.text = text; self.used = used }
    }
    public struct Part: Equatable {
        public let words: [Word]
        public let steps: Range<Int>   // the plan's steps this part makes; empty when nothing runs
        public let missed: Bool        // the part Pilot didn't understand
    }
    public let parts: [Part]
}

/// What Pilot's hands do, in the words and keys you'd use yourself.
public enum Hand: Equatable {
    case app(String)                  // comes to the front
    case keys([String], times: Int)   // ["⌘", "T"]
    case types(String)
    case does(String)                 // anything else, as a short phrase: "scrolls down"
}

extension Brain {
    /// How to show `text`, given the plan the Brain made of it.
    public func readback(_ text: String, _ plan: Plan) -> Readback {
        let body = stripTrigger(text) ?? text
        switch plan {
        case .notForPilot: return Readback(parts: [])
        case .run(let steps):
            var parts: [Readback.Part] = []
            for (i, step) in steps.enumerated() where i == 0 || steps[i - 1].part != step.part {
                let end = steps[i...].firstIndex { $0.part != step.part } ?? steps.count
                parts.append(.init(words: words(step.said, free: freeText(step), first: i == 0), steps: i..<end, missed: false))
            }
            return Readback(parts: parts)
        case .unmatched(let miss, _):
            var said = segments(body).filter { !key(canon(tokenize($0))).isEmpty }
            if said.isEmpty, !miss.isEmpty { said = [miss] }   // only small words ("thank you"): still show what was heard
            return Readback(parts: said.enumerated().map { i, seg in
                .init(words: words(seg, free: nil, first: i == 0), steps: 0..<0, missed: seg == miss)
            })
        case .teach, .forget:   // one part: the commas belong to what's being taught
            let whole = body.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: " ").map { Readback.Word(String($0), used: true) }
            return Readback(parts: whole.isEmpty ? [] : [.init(words: whole, steps: 0..<0, missed: false)])
        }
    }

    /// Text that's typed or searched for exactly as spoken: its small words count too ("search for the best pizza").
    private func freeText(_ step: Step) -> String? {
        for case .click in step.actions { return nil }      // matched like a command: "the Send button" is "send button"
        for case .copyLink in step.actions { return nil }
        return step.freeKey.flatMap { step.slots[$0] }
    }

    private func words(_ said: String, free: String?, first: Bool) -> [Readback.Word] {
        let toks = canon(tokenize(said))
        let kept = free.flatMap { span(of: $0, in: toks) }
        return toks.enumerated().compactMap { i, t in
            guard !t.raw.isEmpty else { return nil }   // the second half of a synonym: "look up" → "search for"
            let joint = i == 0 && !first && t.norm == "and"
            return .init(t.raw, used: kept?.contains(i) == true || !(t.filler || joint))
        }
    }

    /// Which tokens spell `text`, ignoring punctuation.
    private func span(of text: String, in toks: [Tok]) -> Range<Int>? {
        let want = compact(text)
        for start in toks.indices {
            var got = ""
            for end in start..<toks.count {
                got += compact(toks[end].raw)
                if got == want { return start..<end + 1 }
                if !want.hasPrefix(got) { break }
            }
        }
        return nil
    }
}

extension Step {
    /// What this step does, in order. Waits aren't shown, and a key pressed several times is one entry.
    public var hands: [Hand] {
        actions.compactMap(Step.hand).reduce(into: []) { out, h in
            if case .keys(let k, let n) = h, case .keys(k, let seen)? = out.last { out[out.count - 1] = .keys(k, times: seen + n) } else { out.append(h) }
        }
    }

    private static func hand(_ a: Action) -> Hand? {
        switch a {
        case .wait: return nil
        case .openApp(let app): return .app(app)
        case .keys(let k): return .keys(keycaps(k), times: 1)
        case .type(let t): return t.contains("{selection}") ? .does("types the selected text") : .types(t)
        case .quitApp(let app): return .does("quits \(app)")
        case .hideApp(let app): return .does("hides \(app)")
        case .previousApp: return .does("goes back to the last app")
        case .openURL(let url):
            if url.contains("{selection}") { return .does("looks up the selected text") }
            if url.hasPrefix("x-apple.systempreferences:") { return .does("opens System Settings there") }
            return .does("opens " + (URL(string: url)?.host.map { $0.hasPrefix("www.") ? String($0.dropFirst(4)) : $0 } ?? url))
        case .chromeProfile: return .does("opens Chrome in that profile")
        case .scroll(let direction, _): return .does("scrolls \(direction)")
        case .media(let key):
            return .does(["play": "plays", "pause": "pauses", "playPause": "plays or pauses", "next": "skips to the next track",
                          "previous": "goes back a track", "volumeUp": "turns the volume up", "volumeDown": "turns the volume down",
                          "mute": "mutes the sound"][key] ?? key)
        case .help: return .does("shows what you can say")
        case .menu(_, let path): return .does("picks " + path.joined(separator: " › "))
        case .click(let target): return .does(Int(target) != nil ? "clicks number \(target)" : "clicks “\(target)”")
        case .numbers(let on): return .does(on ? "numbers what you can click" : "clears the numbers")
        case .playMusic(let query): return .does("plays “\(query)”")
        case .pasteScreenshot: return .does("pastes your latest screenshot")
        case .uploadScreenshot: return .does("picks your latest screenshot")
        case .copyLink(let target): return .does("copies the link “\(target)”")
        case .selectText(let phrase, let op, _): return .does(["delete": "deletes", "cut": "cuts", "copy": "copies"][op, default: "selects"] + " “\(phrase)”")
        case .openFile(let name, _, let reveal):
            let short = name.split(separator: "/").last.map(String.init) ?? name
            return .does(reveal ? "shows “\(short)” in Finder" : name.hasPrefix("/") ? "opens \(short)" : "finds and opens “\(short)”")
        case .listen(let on): return .does(on ? "listens for “Pilot”" : "stops listening")
        case .dictate: return .does("starts Wispr Flow for dictation")
        case .notConfigured: return .does("isn’t set up yet")
        }
    }

    /// "cmd+shift+t" → ["⇧", "⌘", "T"], in the order Mac menus write them.
    public static func keycaps(_ keys: String) -> [String] {
        let order = ["fn", "ctrl", "opt", "shift", "cmd"]
        let glyphs = ["fn": "fn", "ctrl": "⌃", "opt": "⌥", "shift": "⇧", "cmd": "⌘", "enter": "↩", "esc": "esc", "tab": "⇥", "space": "space",
                      "delete": "⌫", "up": "↑", "down": "↓", "left": "←", "right": "→"]
        let names = ["control": "ctrl", "option": "opt", "alt": "opt", "command": "cmd", "return": "enter", "escape": "esc", "backspace": "delete"]
        let parts = keys.lowercased().split(separator: "+").map(String.init).map { names[$0] ?? $0 }
        return (order.filter(parts.contains) + parts.filter { !order.contains($0) }).map { glyphs[$0] ?? $0.uppercased() }
    }
}
