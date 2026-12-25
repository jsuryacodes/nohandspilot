// Brain: text in, plan out. Foundation only, no macOS APIs, so a Windows "Hands" can reuse it.
//
// Matching rules (keep the web version identical):
//  1. Trigger: text must start with a trigger word ("pilot", "hey pilot", ...), ignoring case and
//     punctuation. The command bar passes requireTrigger=false.
// 1b. Teaching, checked before splitting so its commas stay inside: "when I say X, do A, B" makes X run
//     A then B; "teach that: A" / "that means A" makes the last missed segment run A; "forget X".
//     The app refuses a phrase that already does something (typo-tolerant app names don't count:
//     "focus time" may reach Time Machine by prefix, yet a taught phrase wins over that anyway) and
//     commands that don't plan right now.
//     Taught phrases are stored in learned.json (same shape as macros) and match like macros (6a).
//  2. Chain split on , ; . ! ? and the words "then" / "and then". A segment that doesn't match is retried
//     without a leading "and" ("open Chrome, new tab, and search for cats": Wispr writes that comma), then,
//     if it contains "and", as two commands split on it.
//  3. Words are lowercased, punctuation dropped, synonyms replaced (longest first) and filler words
//     skipped. Phrases go through the same steps, so "Can you open the new tab?" == "open new tab".
//  4. Command words must match exactly. Slots:
//       {app}  app name: alias or exact installed name (typos allowed only in step 6e)
//       {site} a key of "sites"            {url}  something like docker.com
//       {n}    1–9, "three", "third", "last"
//       a slot with runtime values (e.g. {profile} = Chrome profiles, {folder} = Downloads, Documents,
//              Desktop, home, Applications): exact, then unique prefix
//       anything else ({query}, {text}) = free text kept as spoken; it needs one non-filler word, so
//              "search this" isn't a search for "this" (it's the selected-text command)
//       {selection} in an action template is no slot: Hands fills in the selected text when the run
//              starts (URL-encoded in URLs)
//       click's {target} is free text normalised as in rule 3. Hands then picks the visible element
//       whose normalised name equals it, else starts with it, else contains all its words (window
//       before menu items, controls before plain text). A tie is refused, never guessed.
//  5. Commands scoped to the current app are tried first, then global ones; more literal words wins,
//     then JSON order. The current app follows the chain: after "open chrome", Chrome commands apply.
//     Once the chain itself has switched app ("open music and search florida"), later commands
//     prefer ones that stay in that app (Music search, not a Chrome web search).
//  6. Per segment, first hit wins:
//       a. macro name
//       b. exact match (free text may not end in "in/on <app or site>")
//       c. "<command> in/on <app>"               → switch to the app, run its command there
//       d. app named anywhere ("new Chrome tab") → drop the name, run the rest in that app
//          (c and d only accept commands that stay in that app: "search X in WhatsApp" never opens Chrome)
//       e. exact match again, now allowing typos in app names
//  7. A segment that doesn't match right after a free-text command is appended to its text
//     ("type hello, how are you" types "hello, how are you").
//  8. Otherwise it may name a menu item of the current app ("duplicate tab", "export as PDF"): the
//     item's title, normalised as in rule 3 ("…" and "&" too), must equal the segment exactly. Only
//     enabled items count, never the Apple menu. Menus are read only on this miss path.
//  9. If any segment still doesn't match, nothing runs.
import Foundation

public struct Config: Codable {
    public var triggerWords: [String]
    public var fillerWords: [String]
    public var synonyms: [String: String]
    public var apps: [String: String]
    public var browser: String?
    public var sites: [String: Site]?
    public var hotkey: String?
    public var commands: [Command]
    public var macros: [String: [String]]
}

public struct Site: Codable { public var url: String; public var search: String? }

public struct Command: Codable {
    public var id: String
    public var app: String?
    public var phrases: [String]
    public var action: ActionSpec
    public var say: String?
}

public struct ActionSpec: Codable {
    public var type: String   // openApp quitApp hideApp previousApp openURL chromeProfile keys type sequence scroll media help click playMusic pasteScreenshot uploadScreenshot
    public var keys: String?
    public var text: String?
    public var url: String?
    public var key: String?
    public var steps: [String]?
    public var direction: String?
    public var amount: Int?
    public var note: String?
    public var folder: Bool?   // openFile: folders only
    public var reveal: Bool?   // openFile: show in Finder instead of opening
    public var `repeat`: Bool?  // keys: press them {n} times
    public var op: String?     // selectText: select, delete, cut or copy
}

public enum Action: Equatable {
    case openApp(String), quitApp(String), hideApp(String), previousApp, openURL(String), chromeProfile(String)
    case keys(String), type(String), scroll(String, Int), media(String), wait(Int), help
    case menu(String, [String])   // app, title path: ("Google Chrome", ["Tab", "Duplicate Tab"])
    case click(String)            // a visible element by name, normalised as in rule 3, or a badge number ("12")
    case numbers(Bool)            // show / hide numbered badges on everything clickable
    case playMusic(String)        // a song: from your Music library, else the first song Apple Music finds
    case pasteScreenshot          // your latest screenshot, pasted; the clipboard is put back after
    case uploadScreenshot         // your latest screenshot, chosen in the open file picker
    case copyLink(String)         // a visible link's address to the clipboard, found like click (normalised, or a badge number)
    /// Text in the focused text field, as spoken: select it (nearest before the caret), then "delete", "cut", "copy" or
    /// just "select". Not in a text field: "select" clicks `click` instead ("select Downloads").
    case selectText(String, op: String, click: String)
    case openFile(String, folder: Bool, reveal: Bool)   // a name to search for, or a known folder's path
    case listen(Bool)             // wake word on / off: hearing "Pilot" starts the dictation app hands-free
    case dictate                  // start hands-free dictation; the text is typed, not run
    case notConfigured(String)
}

public struct Step: Equatable {
    public var id: String
    public var say: String
    public var actions: [Action]
    /// Which part of the sentence made this step, counting from 0, and that part as you said it (Readback.swift).
    /// A macro's steps share one part.
    public var part = 0
    public var said = ""
    var slots: [String: String] = [:]
    var freeKey: String? = nil       // slot holding free text, for rule 7
}

public enum Plan: Equatable {
    case notForPilot                         // no trigger word: leave the text alone
    case run([Step])
    case unmatched(String, suggestion: String?)
    case teach(phrase: String?, commands: [String])   // rule 1b; phrase nil = "teach that" (the last miss)
    case forget(String)
}

public final class Brain {
    public let config: Config
    let installedApps: [String]
    /// Runtime slot values, e.g. ["profile": [("Alex Kim", "Profile 2"), ...]]. Earlier entries win ties.
    let slotValues: [String: [(key: String, value: String)]]
    /// Title paths of a running app's enabled menu items, e.g. [["File", "Export as PDF…"]] (rule 8).
    public var menuItems: ((_ app: String) -> [[String]])?
    private var allowTypos = true, readMenus = true   // plan()'s options, for the length of one call
    private var typoCache: [String: String?] = [:]

    /// One way to say a command, ready to match. A class, so that going through all of them copies nothing.
    private final class Phrase {
        let cmd: Command, pattern: [Tok]
        let words: [String]   // its command words: the more there are, the more specific it is (rule 5)
        init(_ cmd: Command, _ pattern: [Tok]) { self.cmd = cmd; self.pattern = pattern; words = pattern.filter { $0.slot == nil }.map(\.norm) }
    }

    // Everything a plan looks up is worked out once, in init, so a plan only reads it.
    private var phrases: [Phrase] = []             // most command words first (rule 5)
    private var scoped: [String: [Phrase]] = [:]   // the same, for one app's own commands
    private var global: [Phrase] = []              // and for the ones that work anywhere
    private var macros: [String: [String]] = [:]   // by normalised name
    private let synonyms: [String: [(from: [String], to: [String])]]   // by first word, longest first
    private let fillers: [String: [[String]]]                          // by first word, longest first
    private var apps: [String: String] = [:]       // compact name → app
    private var appNames: [(name: String, app: String)] = [], appAliasNames: [(name: String, app: String)] = []   // compact, for typos
    private var sites: [String: String] = [:]      // compact name → its key in config.sites
    private var named: [String: [(name: String, value: String)]] = [:]   // slotValues with compact names
    private let trigger: NSRegularExpression

    /// `appAliases`: other names apps go by, e.g. ["OBS Studio": "OBS"] (display name → .app file name).
    public init(config: Config, installedApps: [String] = [], appAliases: [String: String] = [:], slotValues: [String: [(key: String, value: String)]] = [:]) {
        self.config = config
        self.installedApps = installedApps
        self.slotValues = slotValues
        func words(_ s: String) -> [String] {
            s.split(whereSeparator: { $0.isWhitespace }).map { String($0).lowercased().filter { $0.isLetter || $0.isNumber || $0 == "`" } }.filter { !$0.isEmpty }
        }
        let pairs = config.synonyms.map { (from: words($0.key), to: words($0.value)) }.filter { !$0.from.isEmpty }
        synonyms = Dictionary(grouping: pairs.sorted { $0.from.count > $1.from.count }) { $0.from[0] }
        let small = config.fillerWords.map(words).filter { !$0.isEmpty }
        fillers = Dictionary(grouping: small.sorted { $0.count > $1.count }) { $0[0] }
        let triggers = config.triggerWords.sorted { $0.count > $1.count }
            .map { $0.split(separator: " ").map { NSRegularExpression.escapedPattern(for: String($0)) }.joined(separator: "[\\s,.!:]+") }
        trigger = Self.regex("^[\\s\"'“]*(?:\(triggers.joined(separator: "|")))\\b[\\s,.!:;-]*")

        phrases = config.commands.flatMap { cmd in cmd.phrases.map { Phrase(cmd, canon(tokenize($0)).filter { !$0.filler }) } }
        phrases.sort { $0.words.count > $1.words.count }   // stable: JSON order breaks ties
        global = phrases.filter { $0.cmd.app == nil }
        scoped = Dictionary(grouping: phrases.filter { $0.cmd.app != nil }) { $0.cmd.app! }

        // Where two names come out the same, the first one keeps it. A name with no letters can't be said.
        func index<T>(_ names: [(String, T)], by key: (String) -> String) -> [String: T] {
            Dictionary(names.map { (key($0.0), $0.1) }.filter { !$0.0.isEmpty }, uniquingKeysWith: { first, _ in first })
        }
        let aliases = config.apps.sorted { $0.key < $1.key }.map { ($0.key, $0.value) }
        let displayNames = appAliases.sorted { $0.key < $1.key }.map { ($0.key, $0.value) }
        let shown = installedApps.map { ($0, $0) } + displayNames
        apps = index(aliases + shown + aliases.map { ($0.1, $0.1) }, by: compact)
        appNames = shown.map { (name: compact($0.0), app: $0.1) }
        appAliasNames = aliases.map { (name: compact($0.0), app: $0.1) }
        sites = index((config.sites ?? [:]).keys.sorted().map { ($0, $0) }, by: compact)
        macros = index(config.macros.sorted { $0.key < $1.key }.map { ($0.key, $0.value) }, by: { key(canon(tokenize($0))) })
        named = slotValues.mapValues { $0.map { (name: compact($0.key), value: $0.value) } }
    }

    public convenience init(json: Data, installedApps: [String] = [], appAliases: [String: String] = [:], slotValues: [String: [(key: String, value: String)]] = [:]) throws {
        self.init(config: try JSONDecoder().decode(Config.self, from: json), installedApps: installedApps, appAliases: appAliases, slotValues: slotValues)
    }

    /// Text after the trigger word, or nil if the text isn't addressed to Pilot.
    public func stripTrigger(_ text: String) -> String? {
        trigger.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)).map { (text as NSString).substring(from: $0.range.upperBound) }
    }

    /// `typos: false` skips typo-tolerant app names (step 6e), e.g. to ask whether a phrase is already taken.
    /// `menus: false` skips menu items (rule 8), so nothing reads the screen.
    public func plan(_ text: String, frontmostApp: String?, requireTrigger: Bool = true, typos: Bool = true, menus: Bool = true) -> Plan {
        allowTypos = typos
        readMenus = menus
        defer { allowTypos = true; readMenus = true }
        var body = text
        if let rest = stripTrigger(text) { body = rest } else if requireTrigger { return .notForPilot }
        if let teaching = teaching(body) { return teaching }
        switch planChain(body, app: frontmostApp, explicit: false, depth: 0) {
        case .success(let steps):
            return steps.isEmpty ? .unmatched(body.trimmingCharacters(in: .whitespaces), suggestion: nil) : .run(steps)
        case .failure(let miss):
            return .unmatched(miss.segment, suggestion: suggest(miss.segment, app: miss.app))
        }
    }

    /// Wake word: Wispr's text is the whole command (Pilot never runs its own recognizer's words). Wispr may have
    /// caught the name too ("Pilot, open Chrome"): that's dropped.
    public func wakeCommand(_ wispr: String) -> String { stripTrigger(wispr) ?? wispr }

    /// Every phrase with its slots filled in by example values, plus macro names: sentences that teach the speech
    /// recognizer the contexts the name "Pilot" comes in, so it hears the name reliably.
    public func trainingPhrases() -> [String] {
        var examples: [String: [String]] = [
            "app": Array(Set(config.apps.keys).union(installedApps)), "site": Array((config.sites ?? [:]).keys),
            "n": ["1", "2", "3", "one", "two", "three", "last"], "url": ["docker.com", "github.com"],
            "query": ["docker networking", "lofi beats", "the weather"], "text": ["hello how are you"],
            "target": ["sign in", "send", "downloads", "settings"] + (1...30).map(String.init),
        ]
        for (slot, values) in slotValues { examples[slot] = values.map(\.key) }
        var out = Set(config.macros.keys)
        for phrase in config.commands.flatMap(\.phrases) {
            var filled = [phrase]
            for (slot, values) in examples where phrase.contains("{\(slot)}") {
                filled = filled.flatMap { p in values.map { p.replacingOccurrences(of: "{\(slot)}", with: $0) } }
            }
            out.formUnion(filled.filter { !$0.contains("{") })
        }
        return out.sorted()
    }

    /// Rule 1b, on the raw text so commas stay inside: "when I say X, do A, B", "teach that: A", "that means A", "forget X".
    private func teaching(_ body: String) -> Plan? {
        let s = body.trimmingCharacters(in: .whitespacesAndNewlines)
        func clean(_ t: String) -> String { t.trimmingCharacters(in: CharacterSet(charactersIn: "\"“”'‘’.,:;!?").union(.whitespaces)) }
        func commands(_ t: String) -> [String] { segments(t).filter { !key(canon(tokenize($0))).isEmpty } }
        if let g = Self.groups(Self.whenISay, s) { return .teach(phrase: clean(g[0]), commands: commands(g[1])) }
        if let g = Self.groups(Self.teachThat, s) { return .teach(phrase: nil, commands: commands(g[0])) }
        if let g = Self.groups(Self.forget, s) { return .forget(clean(g[0])) }
        return nil
    }

    // MARK: patterns, compiled once

    private static let whenISay = regex(#"^when i say\s+(.+?)[\s,]*\b(?:do|run)\b[\s:,]*(.+)$"#)
    private static let teachThat = regex(#"^(?:teach that|that means)\b[\s:,-]*(.+)$"#)
    private static let forget = regex(#"^forget\s+(.+)$"#)
    private static let separator = regex(#"[,;!?]+|\.(?=\s|$)|\band then\b|\bthen\b"#)   // rule 2
    private static let leadingAnd = regex(#"^and\s+([\s\S]+)$"#)
    private static let anyAnd = regex(#"\band\b"#)
    private static let inOrOn = regex(#"\s(?:in|on)\s+(.+)$"#)                                // rule 6b
    private static let address = regex(#"^[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+(/\S*)?$"#)

    /// The patterns are ours, so one that doesn't compile is a bug: stop at once.
    private static func regex(_ pattern: String) -> NSRegularExpression {
        try! NSRegularExpression(pattern: pattern, options: .caseInsensitive)
    }

    /// What the pattern's groups matched (the first match in `s`), or nil.
    private static func groups(_ regex: NSRegularExpression, _ s: String) -> [String]? {
        regex.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)).map { m in
            (1..<m.numberOfRanges).map { Range(m.range(at: $0), in: s).map { String(s[$0]) } ?? "" }
        }
    }

    // MARK: chain

    struct Miss: Error { var segment: String; var app: String? }

    /// Rule 2's split, without the "and" retry.
    func segments(_ text: String) -> [String] {
        Self.separator.stringByReplacingMatches(in: text, range: NSRange(text.startIndex..., in: text), withTemplate: "\u{1}")
            .split(separator: "\u{1}").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
    }

    /// `explicit`: the current app was chosen by this chain (not just whatever happened to be in front).
    private func planChain(_ text: String, app: String?, explicit: Bool, depth: Int) -> Result<[Step], Miss> {
        var steps: [Step] = []
        var app = app, explicit = explicit
        func lastFree() -> Int? { steps.last?.freeKey != nil ? steps.count - 1 : nil }
        var freeIndex: Int?
        var part = 0
        func add(_ made: [Step], said: String) {   // one part of the sentence and the steps it makes
            steps += made.map { var s = $0; s.part = part; s.said = said; return s }
            part += 1
        }
        for seg in segments(text) {
            let said = key(canon(tokenize(seg)))
            if said.isEmpty { continue }   // "um,"
            if let s = planSegment(seg, app: &app, explicit: &explicit, depth: depth)
                ?? Self.groups(Self.leadingAnd, seg).flatMap({ planSegment($0[0], app: &app, explicit: &explicit, depth: depth) }) {
                add(s, said: seg)
                freeIndex = lastFree()
                continue
            }
            if Self.groups(Self.anyAnd, seg) != nil {
                let parts = seg.components(separatedBy: " and ").map { $0.trimmingCharacters(in: .whitespaces) }
                var tmpApp = app, tmpExplicit = explicit, sub: [[Step]] = [], ok = !parts.contains("")
                for p in parts where ok { if let s = planSegment(p, app: &tmpApp, explicit: &tmpExplicit, depth: depth) { sub.append(s) } else { ok = false } }
                if ok {
                    for (i, s) in sub.enumerated() { add(s, said: (i > 0 ? "and " : "") + parts[i]) }
                    app = tmpApp; explicit = tmpExplicit; freeIndex = lastFree()
                    continue
                }
            }
            if let i = freeIndex, let freeKey = steps[i].freeKey, let cmd = config.commands.first(where: { $0.id == steps[i].id }) {   // rule 7
                var slots = steps[i].slots
                slots[freeKey, default: ""] += ", " + seg
                let lead = Array(steps[i].actions.prefix { if case .openApp = $0 { return true } else { return false } })
                var merged = makeStep(cmd, slots: slots)
                if case .openApp? = merged.actions.first {} else { merged.actions.insert(contentsOf: lead, at: 0) }
                merged.part = steps[i].part
                merged.said = steps[i].said + ", " + seg
                steps[i] = merged
                continue
            }
            if readMenus, let a = app, let path = menuItems?(a).first(where: { normalize($0.last ?? "") == said }) {   // rule 8
                add([Step(id: "menu", say: path.joined(separator: " › "), actions: [.menu(a, path)])], said: seg)
                freeIndex = nil
                continue
            }
            return .failure(Miss(segment: seg, app: app))
        }
        return .success(steps)
    }

    private func planSegment(_ seg: String, app: inout String?, explicit: inout Bool, depth: Int) -> [Step]? {
        let toks = canon(tokenize(seg))
        // a. macro
        if depth < 3, let lines = macros[key(toks)] {
            var out: [Step] = []
            for line in lines {
                guard case .success(let s) = planChain(line, app: app, explicit: explicit, depth: depth + 1) else { return nil }
                for step in s { if let a = contextApp(after: step) { app = a; explicit = true } }
                out += s
            }
            return out
        }
        var current = app, currentExplicit = explicit
        defer { app = current; explicit = currentExplicit }
        func done(_ step: Step) -> [Step] {
            if let a = contextApp(after: step) { current = a; currentExplicit = true }
            return [step]
        }
        // b. exact; inside an app the chain switched to, prefer commands that stay there (rule 5)
        if explicit, let a = app, let step = match(toks, app: a, fuzzy: false, accept: { self.stays($0, in: a) }) { return done(step) }
        if let step = match(toks, app: app, fuzzy: false) { return done(step) }
        // c. "... in chrome"
        let words = seg.split(separator: " ").map(String.init)
        if let i = words.lastIndex(where: { ["in", "on"].contains($0.lowercased()) }), i > 0, i < words.count - 1,
           let target = resolveApp(words[(i + 1)...].joined(separator: " "), fuzzy: allowTypos),
           let step = match(canon(tokenize(words[..<i].joined(separator: " "))), app: target, fuzzy: false, accept: { self.stays($0, in: target) }) {
            return done(inApp(step, target))
        }
        // d. app named anywhere: "open a new chrome tab", "close the claude sidebar"
        if words.count > 1 {
            for len in stride(from: min(3, words.count - 1), through: 1, by: -1) {
                for start in 0...(words.count - len) {
                    guard let target = resolveApp(words[start..<start + len].joined(separator: " "), fuzzy: false) else { continue }
                    var rest = words
                    rest.removeSubrange(start..<start + len)
                    if start > 0, ["in", "on", "using", "with", "from", "of", "inside"].contains(rest[start - 1].lowercased()) { rest.remove(at: start - 1) }
                    if let step = match(canon(tokenize(rest.joined(separator: " "))), app: target, fuzzy: false, accept: { self.stays($0, in: target) }) {
                        return done(inApp(step, target))
                    }
                }
            }
        }
        // e. exact, allowing typos in app names
        if allowTypos, let step = match(toks, app: app, fuzzy: true) { return done(step) }
        return nil
    }

    /// A command aimed at an app ("search X in WhatsApp") must not switch to a different app (Chrome).
    private func stays(_ step: Step, in target: String) -> Bool {
        let browser = config.browser ?? "Google Chrome"
        for a in step.actions {
            switch a {
            case .openApp(let name) where name != target: return false
            case .openURL, .chromeProfile: if target != browser { return false }
            default: break
            }
        }
        return true
    }

    /// Make sure the step runs in `target`: switch to it first unless the step already does.
    private func inApp(_ step: Step, _ target: String) -> Step {
        var step = step
        switch step.actions.first {
        case .openApp?, .quitApp?, .hideApp?, .openURL?, .chromeProfile?: break
        default: step.actions.insert(.openApp(target), at: 0)
        }
        return step
    }

    /// Which app is in front after this step, for scoping the next command in a chain.
    private func contextApp(after step: Step) -> String? {
        var app: String?
        for a in step.actions {
            switch a {
            case .openApp(let name): app = name
            case .openURL(let url): if url.hasPrefix("http") { app = config.browser ?? "Google Chrome" }   // not Settings or dict: links
            case .chromeProfile: app = config.browser ?? "Google Chrome"
            default: break
            }
        }
        return app
    }

    // MARK: matching

    private func match(_ toks: [Tok], app: String?, fuzzy: Bool, accept: (Step) -> Bool = { _ in true }) -> Step? {
        for list in [app.flatMap { scoped[$0] } ?? [], global] {
            for p in list {
                guard let slots = bind(p.pattern, toks, fuzzy: fuzzy && p.cmd.action.type != "quitApp") else { continue }
                let step = makeStep(p.cmd, slots: slots)
                if accept(step) { return step }
            }
        }
        return nil
    }

    private static let builtinSlots: Set<String> = ["app", "site", "n", "url"]
    private func isFree(_ slot: String) -> Bool { !Self.builtinSlots.contains(slot) && slotValues[slot] == nil }

    /// Slot values if the pattern matches the whole token list, else nil.
    private func bind(_ pattern: [Tok], _ toks: [Tok], fuzzy: Bool) -> [String: String]? {
        func skipFillers(_ ti: Int) -> Int { toks[ti...].firstIndex { !$0.filler } ?? toks.count }
        /// Can the pattern go on from token `ti`? A command word has to be right there; at the pattern's end, nothing may be left.
        /// Asked before anything is worked out for a slot, which is what keeps a plan fast.
        func fits(_ pi: Int, _ ti: Int) -> Bool {
            if pi == pattern.count { return skipFillers(ti) == toks.count }
            if pattern[pi].slot != nil { return true }
            let next = skipFillers(ti)
            return next < toks.count && toks[next].norm == pattern[pi].norm
        }
        func go(_ pi: Int, _ ti: Int, _ acc: [String: String]) -> [String: String]? {
            guard fits(pi, ti) else { return nil }
            if pi == pattern.count { return acc }
            guard let name = pattern[pi].slot else { return go(pi + 1, skipFillers(ti) + 1, acc) }
            let free = isFree(name)
            let from = free ? ti : skipFillers(ti)   // "open the youtube"
            for end in stride(from: toks.count, to: from, by: -1) where fits(pi + 1, end) {   // longest span first
                if free, toks[from..<end].allSatisfy(\.filler) { continue }   // "search this": no text, only a filler
                let raw = toks[from..<end].map(\.raw).filter { !$0.isEmpty }.joined(separator: " ").trimmingCharacters(in: .whitespaces)
                guard !raw.isEmpty, let value = resolveSlot(name, raw, fuzzy: fuzzy) else { continue }
                var next = acc; next[name] = value
                if let r = go(pi + 1, end, next) { return r }
            }
            return nil
        }
        return go(0, 0, [:])
    }

    private func resolveSlot(_ name: String, _ raw: String, fuzzy: Bool) -> String? {
        switch name {
        case "app": return resolveApp(raw, fuzzy: fuzzy)
        case "site": return sites[compact(raw)]
        case "n": return number(raw)
        case "url":
            let r = raw.trimmingCharacters(in: CharacterSet(charactersIn: ".,"))
            return Self.groups(Self.address, r) != nil ? r : nil
        default:
            if let values = named[name] { return resolveNamed(raw, values, fuzzy: fuzzy) }
            // free text mustn't swallow a trailing "in chrome" / "on youtube" (rule 6b)
            if !fuzzy, let tail = Self.groups(Self.inOrOn, raw)?[0],
               resolveApp(tail, fuzzy: false) != nil || sites[compact(tail)] != nil { return nil }
            return raw
        }
    }

    private static let numbers = ["one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8, "nine": 9,
                                  "first": 1, "second": 2, "third": 3, "fourth": 4, "fifth": 5, "sixth": 6, "seventh": 7, "eighth": 8, "ninth": 9,
                                  "1st": 1, "2nd": 2, "3rd": 3, "4th": 4, "5th": 5, "6th": 6, "7th": 7, "8th": 8, "9th": 9, "last": 9]
    private func number(_ raw: String) -> String? {
        let w = raw.lowercased().trimmingCharacters(in: .punctuationCharacters)
        if let n = Int(w), (1...9).contains(n) { return String(n) }
        return Self.numbers[w].map(String.init)
    }

    /// Badge numbers for click: "12", "twelve", "twenty one", "a hundred and five" (normalised text).
    private func spokenNumber(_ t: String) -> Int? {
        let units = ["zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve",
                     "thirteen", "fourteen", "fifteen", "sixteen", "seventeen", "eighteen", "nineteen"]
        let tens = ["twenty", "thirty", "forty", "fifty", "sixty", "seventy", "eighty", "ninety"]
        let words = t.split(separator: " ").map(String.init).filter { $0 != "and" }
        if words.count == 1, let n = Int(words[0]) { return n }
        var n = 0
        for w in words {
            if let u = units.firstIndex(of: w) { n += u }
            else if let d = tens.firstIndex(of: w) { n += (d + 2) * 10 }
            else if w == "hundred" { n = max(n, 1) * 100 }
            else { return nil }
        }
        return words.isEmpty ? nil : n
    }

    /// Exact (earlier entries win), then unique prefix, then (fuzzy pass) 1–2 typos.
    private func resolveNamed(_ raw: String, _ values: [(name: String, value: String)], fuzzy: Bool) -> String? {
        let s = compact(raw)
        guard !s.isEmpty else { return nil }
        if let hit = values.first(where: { $0.name == s }) { return hit.value }
        let prefixed = Set(values.filter { $0.name.hasPrefix(s) }.map(\.value))
        if prefixed.count == 1, s.count >= 3 { return prefixed.first }
        guard fuzzy else { return nil }
        let close = values.filter { typos($0.name, s) != nil }
        return Set(close.map(\.value)).count == 1 ? close[0].value : nil
    }

    private func makeStep(_ cmd: Command, slots: [String: String]) -> Step {
        func fill(_ s: String, encode: Bool = false) -> String {
            var s = s
            for (k, v) in slots {
                let value = encode ? (v.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? v) : v
                s = s.replacingOccurrences(of: "{\(k)}", with: value)
            }
            return s
        }
        let a = cmd.action
        var actions: [Action] = []
        switch a.type {
        case "openApp": actions = [.openApp(slots["app"] ?? cmd.app ?? "")]
        case "quitApp": actions = [.quitApp(slots["app"] ?? "")]
        case "hideApp": actions = [.hideApp(slots["app"] ?? cmd.app ?? "")]
        case "previousApp": actions = [.previousApp]
        case "chromeProfile": actions = [.chromeProfile(slots["profile"] ?? "")]
        case "help": actions = [.help]
        case "click": actions = [.click(target(slots["target"] ?? ""))]
        case "copyLink": actions = [.copyLink(target(slots["target"] ?? ""))]
        case "selectText":
            let raw = slots["phrase"] ?? ""
            actions = [.selectText(raw, op: a.op ?? "select", click: target(raw))]
        case "showNumbers", "hideNumbers": actions = [.numbers(a.type == "showNumbers")]
        case "playMusic": actions = [.playMusic(slots["query"] ?? "")]
        case "pasteScreenshot": actions = [.pasteScreenshot]
        case "uploadScreenshot": actions = [.uploadScreenshot]
        case "startListening", "stopListening": actions = [.listen(a.type == "startListening")]
        case "dictate": actions = [.dictate]
        case "openFile":
            var name = canon(tokenize(slots["query"] ?? ""))   // "my resume" → "resume"
            while name.first?.filler == true { name.removeFirst() }
            while name.last?.filler == true { name.removeLast() }
            actions = [.openFile(slots["folder"] ?? name.map(\.raw).filter { !$0.isEmpty }.joined(separator: " "),
                                 folder: a.folder ?? (slots["folder"] != nil), reveal: a.reveal ?? false)]
        case "media": actions = [.media(a.key ?? "play")]
        case "scroll": actions = [.scroll(a.direction ?? "down", a.amount ?? 6)]
        case "type": actions = [.type(fill(a.text ?? ""))]
        case "openURL":
            let site = slots["site"].flatMap { config.sites?[$0] }
            if let template = a.url { actions = [.openURL(fill(template, encode: true))] }
            else if let site, slots["query"] != nil, let search = site.search { actions = [.openURL(fill(search, encode: true))] }
            else if let site { actions = [.openURL(site.url)] }
            else if let url = slots["url"] { actions = [.openURL(url.contains("://") ? url : "https://" + url)] }
            else { actions = [.notConfigured("no URL for \(cmd.id)")] }
        case "keys":
            let k = fill(a.keys ?? "TODO")
            actions = Array(repeating: k.uppercased().hasPrefix("TODO") ? .notConfigured(a.note ?? cmd.id) : .keys(k),
                            count: a.repeat == true ? Int(slots["n"] ?? "") ?? 1 : 1)
        case "sequence":
            actions = (a.steps ?? []).map { s in
                if s.hasPrefix("type:") { return .type(fill(String(s.dropFirst(5)))) }
                if s.hasPrefix("wait:") { return .wait(Int(s.dropFirst(5)) ?? 100) }
                if s.hasPrefix("open:") { return .openApp(String(s.dropFirst(5))) }
                if s.hasPrefix("url:") { return .openURL(fill(String(s.dropFirst(4)), encode: true)) }
                return s.uppercased().hasPrefix("TODO") ? .notConfigured(a.note ?? cmd.id) : .keys(fill(s))
            }
        default: actions = [.notConfigured("unknown action type \(a.type)")]
        }
        var say = cmd.say ?? cmd.id
        for (k, v) in slots { say = say.replacingOccurrences(of: "{\(k)}", with: slotValues[k]?.first { $0.value == v }?.key ?? v) }   // spoken name, not a path
        return Step(id: cmd.id, say: say, actions: actions, slots: slots, freeKey: slots.keys.first(where: isFree))
    }

    /// click's target: a badge number ("twenty-one" → "21") or the name, normalised as in rule 3.
    private func target(_ raw: String) -> String {
        spokenNumber(normalize(raw.replacingOccurrences(of: "-", with: " "))).map(String.init) ?? normalize(raw)
    }

    /// For "Didn't catch": the phrase sharing the most words with what was said.
    private func suggest(_ segment: String, app: String?) -> String? {
        let said = Set(canon(tokenize(segment)).filter { !$0.filler }.map(\.norm))
        var best: (phrase: String, score: Int, extra: Int)?   // of equals, the one that needs the fewest words (or a number) you didn't say
        for p in phrases where p.cmd.app == nil || p.cmd.app == app {
            let score = p.words.reduce(0) { said.contains($1) ? $0 + 1 : $0 }, extra = p.words.count - score + (p.pattern.contains { $0.norm == "{n}" } ? 1 : 0)
            if score > 0, (score, -extra) > (best?.score ?? 0, -(best?.extra ?? 0)) { best = (p.cmd.phrases.first ?? "", score, extra) }
        }
        return best?.phrase
    }

    // MARK: apps

    /// Alias → exact installed name → (fuzzy only) unique prefix → closest name within 1–2 typos.
    public func resolveApp(_ spoken: String, fuzzy: Bool) -> String? {
        let s = compact(spoken)
        if let exact = apps[s] { return exact }
        guard fuzzy, s.count >= 3 else { return nil }
        if let known = typoCache[s] { return known }
        let prefixed = Set(appNames.filter { $0.name.hasPrefix(s) }.map(\.app))
        var result = prefixed.count == 1 ? prefixed.first : nil
        if result == nil {
            let near = (appNames + appAliasNames).compactMap { n in typos(n.name, s).map { (app: n.app, typos: $0) } }
            let fewest = near.map(\.typos).min()
            let closest = Set(near.filter { $0.typos == fewest }.map(\.app))
            if closest.count == 1 { result = closest.first }
        }
        typoCache[s] = result
        return result
    }

    // MARK: text

    /// A word: as matched, and as spoken. `slot`: the name in "{name}", nil for a real word.
    struct Tok { var norm: String; var raw: String; var filler = false; var slot: String? = nil }

    private static let edges = CharacterSet(charactersIn: ".,;:!?\"“”'()")

    func tokenize(_ s: String) -> [Tok] {
        s.split(whereSeparator: { $0.isWhitespace }).compactMap { word -> Tok? in
            let raw = word.trimmingCharacters(in: Self.edges)
            if raw.hasPrefix("{") { return Tok(norm: raw.lowercased(), raw: raw, slot: String(raw.lowercased().dropFirst().dropLast())) }
            let norm = raw.lowercased().filter { $0.isLetter || $0.isNumber || $0 == "`" }
            return norm.isEmpty ? nil : Tok(norm: norm, raw: raw)
        }
    }

    /// Replace synonyms (longest first) and mark filler words. Raw text is kept for slots.
    func canon(_ toks: [Tok]) -> [Tok] {
        var out: [Tok] = []
        var i = 0
        func next(are words: [String]) -> Bool { i + words.count <= toks.count && words.indices.allSatisfy { toks[i + $0].norm == words[$0] } }
        while i < toks.count {
            let t = toks[i]
            if t.slot == nil, let synonym = synonyms[t.norm]?.first(where: { next(are: $0.from) }) {
                let raw = toks[i..<i + synonym.from.count].map(\.raw).joined(separator: " ")
                out += synonym.to.enumerated().map { Tok(norm: $0.element, raw: $0.offset == 0 ? raw : "") }
                i += synonym.from.count
            } else if t.slot == nil, let filler = fillers[t.norm]?.first(where: next(are:)) {
                out += toks[i..<i + filler.count].map { var t = $0; t.filler = true; return t }
                i += filler.count
            } else {
                out.append(t)
                i += 1
            }
        }
        return out
    }

    func key(_ toks: [Tok]) -> String { toks.filter { !$0.filler }.map(\.norm).joined(separator: " ") }
    /// Rule 3 for any text: "Export as PDF…" → "export as pdf".
    public func normalize(_ s: String) -> String { key(canon(tokenize(s.replacingOccurrences(of: "&", with: " and ")))) }
    func compact(_ s: String) -> String { s.lowercased().filter { $0.isLetter || $0.isNumber } }
}

/// How many typos `said` is away from `name`: nil if more than allowed (1, or 2 from 8 letters on).
private func typos(_ name: String, _ said: String) -> Int? {
    let most = said.count >= 8 ? 2 : 1
    guard abs(name.count - said.count) <= most else { return nil }   // most names stop here
    let n = levenshtein(name, said)
    return n <= most ? n : nil
}

func levenshtein(_ a: String, _ b: String) -> Int {
    let a = Array(a), b = Array(b)
    guard !a.isEmpty, !b.isEmpty else { return max(a.count, b.count) }
    var row = Array(0...b.count)
    for i in 1...a.count {
        var prev = row[0]; row[0] = i
        for j in 1...b.count {
            let cur = row[j]
            row[j] = min(row[j] + 1, row[j - 1] + 1, prev + (a[i - 1] == b[j - 1] ? 0 : 1))
            prev = cur
        }
    }
    return row[b.count]
}
