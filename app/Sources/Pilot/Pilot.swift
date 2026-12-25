// Pilot: the engine. Text comes in from Wispr's paste, the command bar or the command line; the Brain plans it, Hands do
// it, and the tongue shows it. Main thread only, except the Hands queue.
import AppKit
import Carbon
import PilotBrain

final class Pilot {
    private(set) var brain: Brain?
    private(set) var commandsURL: URL = {
        if let p = Bundle.main.object(forInfoDictionaryKey: "PilotCommandsPath") as? String, FileManager.default.fileExists(atPath: p) {
            return URL(fileURLWithPath: p)   // the repo's commands/commands.json, so edits apply on the next command
        }
        if FileManager.default.fileExists(atPath: Pilot.ownCommands.path) { return Pilot.ownCommands }
        return Bundle.main.url(forResource: "commands", withExtension: "json") ?? URL(fileURLWithPath: "../commands/commands.json")
    }()
    /// Your copy, made the first time you edit the list that came with a downloaded Pilot.
    private static let ownCommands = Log.dir.appendingPathComponent("commands.json")

    /// Opens the list in your editor. Never the one inside the app: changing that breaks its signature, and with it the
    /// Accessibility permission.
    func editCommands() {
        if commandsURL.path.hasPrefix(Bundle.main.bundlePath) {
            do { try FileManager.default.copyItem(at: commandsURL, to: Self.ownCommands) }
            catch { return ReadbackPanel.note("Couldn’t copy commands.json: \(error.localizedDescription)", needsYou: true) }
            commandsURL = Self.ownCommands
        }
        NSWorkspace.shared.open(commandsURL)
    }

    /// Phrases taught by voice, next to commands.json (never inside the signed app bundle).
    lazy var learnedURL: URL = (Log.isolated || commandsURL.path.hasPrefix(Bundle.main.bundlePath) ? Log.dir : commandsURL.deletingLastPathComponent())
        .appendingPathComponent("learned.json")
    private(set) var learned: [String: [String]] = [:]
    private var loadedAt: [Date?] = []
    private var lastMiss: String?   // for "teach that"
    private var wake = WakeWindow()
    /// Called with each newly loaded Brain (the app teaches the wake word its sentences).
    var onLoad: (Brain) -> Void = { _ in }
    static let noWispr = "Wispr Flow didn’t send anything. Say it again"
    static let secureInput = "Secure Keyboard Entry is on in Terminal, so Pilot can’t see Wispr here. Turn it off in Terminal’s menu"

    // MARK: Wispr's pastes

    /// Wake word heard: Wispr is writing the command. Its paste is the command, whatever it starts with.
    func wakeStarted() { wake.started() }

    /// The wake was "No Hands Pilot": whatever Wispr sends now is dropped, nothing shown.
    func wakeCancelled() {
        wake.cancelled()
        ReadbackPanel.hide()
    }

    /// Wake word, once you went quiet and Pilot stopped Wispr. Only Wispr's text ever runs: if none comes, nothing does.
    func wakeCommand(spoke: Bool) {
        let id = wake.stopped(spoke: spoke)
        guard spoke else { return ReadbackPanel.note(Self.noWispr, needsYou: true, seconds: 3) }
        ReadbackPanel.writing()
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [self] in
            guard wake.gaveUp(on: id) else { return }
            Log.debug("Wake word: no text from Wispr in 2.5 s, ran nothing")
            ReadbackPanel.note(IsSecureEventInputEnabled() ? Self.secureInput : Self.noWispr, needsYou: true, seconds: 4)
        }
    }

    /// Every paste from Wispr. Returns true to swallow it.
    func wisprPaste(_ text: String) -> Bool {
        switch wake.paste(text) {
        case .notMine: return handle(text, source: "wispr", frontApp: appName(NSWorkspace.shared.frontmostApplication))
        case .again: Log.debug("Wake word: a second paste from Wispr, dropped")
        case .projectName:
            Log.debug("Wake word: Wispr's text began with the project's name, dropped")
            ReadbackPanel.hide()
        case .command:
            reloadIfChanged()
            let command = brain?.wakeCommand(text) ?? text
            Log.debug("Wake word: Wispr typed \"\(text)\"")
            handle("Pilot, " + command, source: "wispr", frontApp: appName(NSWorkspace.shared.frontmostApplication))
        }
        return true
    }

    /// Wispr's text already landed (secure input hid its paste): if it's a command, erase exactly it (never Ctrl+U, which
    /// takes what you typed before) and run it.
    func landedPaste(_ text: String) {
        guard reloadIfChanged() == nil, wake.isWaiting() || brain?.stripTrigger(text) != nil else { return }
        Hands.queue.async { Hands.backspace(text.count) }
        _ = wisprPaste(text)
    }

    // MARK: commands.json and taught phrases

    /// Reloads commands.json and learned.json if either changed since last time. Returns an error message if one is broken.
    @discardableResult func reloadIfChanged(force: Bool = false) -> String? {
        let stamps = [commandsURL, learnedURL].map { (try? FileManager.default.attributesOfItem(atPath: $0.path)[.modificationDate]) as? Date }
        guard force || brain == nil || stamps != loadedAt else { return nil }
        var file = "commands.json"
        do {
            if Hands.installed.isEmpty { Hands.scanApps() }
            var config = try JSONDecoder().decode(Config.self, from: Data(contentsOf: commandsURL))
            file = "learned.json"
            learned = try FileManager.default.fileExists(atPath: learnedURL.path)
                ? JSONDecoder().decode([String: [String]].self, from: Data(contentsOf: learnedURL)) : [:]
            config.macros.merge(learned) { builtIn, _ in builtIn }
            let brain = Brain(config: config, installedApps: Array(Hands.installed.keys), appAliases: Hands.aliases,
                              slotValues: ["profile": Hands.chromeProfiles(), "folder": Hands.knownFolders()])
            Hands.browser = brain.config.browser ?? Hands.browser
            brain.menuItems = { Screen.menus(of: $0) }
            self.brain = brain
            loadedAt = stamps
            onLoad(brain)
            Log.debug("Loaded \(brain.config.commands.count) commands and \(learned.count) taught phrases from \(commandsURL.deletingLastPathComponent().path)")
            return nil
        } catch {
            Log.debug("\(file) error: \(error)")
            return "\(file) has an error: \(error.localizedDescription)"
        }
    }

    /// "when I say X, do …" and "teach that: …". Returns what to show, and whether it was learned.
    func teach(_ phrase: String?, _ commands: [String], brain: Brain, frontApp: String?) -> (ok: Bool, text: String) {
        guard let p = phrase ?? lastMiss else { return (false, "Nothing to teach yet. Say the command first, then “teach that” and what it means") }
        guard !brain.normalize(p).isEmpty, !commands.isEmpty else { return (false, "Say it like this: “when I say focus time, do mute”") }
        switch brain.plan(p, frontmostApp: frontApp, requireTrigger: false, typos: false) {
        case .unmatched: break
        case .run(let steps):
            return (false, "“\(p)” already means " + steps.map(\.say).joined(separator: ", ") + (learned[p.lowercased()] != nil ? ". Say “forget \(p)” first" : ""))
        default: return (false, "“\(p)” can’t be taught")
        }
        for c in commands {
            guard case .run = brain.plan(c, frontmostApp: frontApp, requireTrigger: false) else { return (false, "Didn’t catch “\(c)”, so nothing was taught") }
        }
        let said = p.lowercased()
        learned[said] = commands
        lastMiss = nil
        if let problem = saveLearned() { return (false, problem) }
        return (true, "Learned “\(said)”: " + commands.joined(separator: ", "))
    }

    func forget(_ phrase: String) -> (ok: Bool, text: String) {
        guard let brain, let key = learned.keys.first(where: { brain.normalize($0) == brain.normalize(phrase) }) else { return (false, "“\(phrase)” isn’t a phrase you taught") }
        learned[key] = nil
        if let problem = saveLearned() { return (false, problem) }
        return (true, "Forgot “\(key)”")
    }

    private func saveLearned() -> String? {
        do {
            let enc = JSONEncoder()
            enc.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
            try enc.encode(learned).write(to: learnedURL, options: .atomic)
        } catch { return "Couldn’t save learned.json: \(error.localizedDescription)" }
        return reloadIfChanged(force: true)
    }

    // MARK: running a command

    /// Returns true if Pilot acts on the text or a Wispr paste was meant for Pilot (so the paste should be swallowed).
    @discardableResult func handle(_ text: String, source: String, frontApp: String?, waitForFocusFrom pilotApp: Bool = false) -> Bool {
        let start = Date()
        if let err = reloadIfChanged() { ReadbackPanel.note(err, needsYou: true); return false }
        guard let brain else { return false }
        let plan = brain.plan(text, frontmostApp: frontApp, requireTrigger: source == "wispr")
        let matchMs = Date().timeIntervalSince(start) * 1000
        func taught(_ result: (ok: Bool, text: String), _ id: String) -> Bool {
            ReadbackPanel.note(result.text, needsYou: !result.ok, seconds: 3)
            Log.debug("Teach: \(result.text)")
            Log.usage(source: source, text: text, matched: [id], ok: result.ok, error: result.ok ? nil : result.text,
                      matchMs: matchMs, totalMs: Date().timeIntervalSince(start) * 1000)
            return true
        }
        switch plan {
        case .notForPilot:
            return false
        case .unmatched(let segment, let suggestion):
            lastMiss = segment.isEmpty ? nil : segment
            var sentence = Sentence(brain.readback(text, plan), [])
            sentence.outcome = .missed(suggestion: suggestion)
            if sentence.parts.isEmpty { ReadbackPanel.note("Heard “Pilot” and nothing after it", needsYou: true) } else { ReadbackPanel.show(sentence, inPlace: pilotApp) }
            Log.usage(source: source, text: text, matched: [], ok: false, error: "unmatched: \(segment)", matchMs: matchMs, totalMs: matchMs)
            return source == "wispr"   // it began with "Pilot": drop it, never type it into a text field
        case .teach(let phrase, let commands):
            return taught(teach(phrase, commands, brain: brain, frontApp: frontApp), "teach")
        case .forget(let phrase):
            return taught(forget(phrase), "forget")
        case .run(let steps):
            lastMiss = nil
            let clip = NSPasteboard.general.changeCount   // a Wispr paste's, for selectedText
            let quiet = steps.contains { $0.actions == [.help] }   // its window is the answer
            let sentence = Sentence(brain.readback(text, plan), steps)
            if quiet {} else if pilotApp { ReadbackPanel.show(sentence, inPlace: true) }
            else { DispatchQueue.main.async { ReadbackPanel.show(sentence) } }   // after this returns: Wispr's paste is waiting on it
            Hands.queue.async { self.run(steps, text, source, brain, start: start, matchMs: matchMs, clip: clip, focusFromPilot: pilotApp, shown: quiet ? nil : sentence.id) }
            return true
        }
    }

    /// Does the steps, on the Hands queue. The tongue is told as it goes and never waited for.
    private func run(_ planned: [Step], _ text: String, _ source: String, _ brain: Brain, start: Date, matchMs: Double, clip: Int, focusFromPilot: Bool, shown: UUID?) {
        var steps = planned
        if focusFromPilot {   // command bar: wait until focus is back on the previous app
            let began = Date()
            while NSWorkspace.shared.frontmostApplication?.processIdentifier == getpid(), Date().timeIntervalSince(began) < 1 { usleep(20_000) }
            if Date().timeIntervalSince(began) < 0.02 { usleep(40_000) }   // it never came forward (CommandBar): let the keyboard go back
        }
        Screen.normalize = brain.normalize   // set here so only the Hands queue touches it
        var failure: (step: Int, why: String)?
        if let i = steps.firstIndex(where: { $0.actions.contains(where: Hands.needsSelection) }) {   // read it before anything switches apps
            if let selected = Screen.selectedText(wisprClip: source == "wispr" ? clip : nil) {
                steps = steps.map { var s = $0; s.actions = s.actions.map { Hands.withSelection($0, selected) }; return s }
            } else { failure = (i, "Select some text first, then say it again") }
        }
        // Wispr puts your clipboard back ~0.5 s after its paste. Until then a paste would paste what you just said,
        // and anything Pilot copies would be lost.
        if source == "wispr", steps.contains(where: { $0.actions.contains(where: Hands.usesClipboard) }) {
            let until = Date() + 1
            while NSPasteboard.general.changeCount == clip, Date() < until { usleep(20_000) }
            if NSPasteboard.general.changeCount == clip, let i = steps.firstIndex(where: { $0.actions.contains(.keys("cmd+v")) }) {
                failure = (i, "Wispr hasn’t put your clipboard back yet, so pasting would type what you said. Say it again")
            }
        }
        if failure == nil {
            steps: for (i, step) in steps.enumerated() {
                if let shown { ReadbackPanel.doing(i, shown) }
                var note: String?
                for action in step.actions { if let why = Hands.perform(action, note: &note) { failure = (i, why); break steps } }
                if let note, let shown { ReadbackPanel.did(i, note: note, shown) }
            }
        }
        let seconds = Date().timeIntervalSince(start)
        if let shown { ReadbackPanel.finish(failure.map { .failed(step: $0.step, why: $0.why) } ?? .done(seconds: seconds), shown) }
        Log.usage(source: source, text: text, matched: steps.map(\.id), ok: failure == nil, error: failure?.why, matchMs: matchMs, totalMs: seconds * 1000)
        Log.debug(String(format: "Ran %@ in %.0f ms (match %.1f ms)%@", steps.map(\.id).joined(separator: ","), seconds * 1000, matchMs, failure.map { " error: \($0.why)" } ?? ""))
    }

    /// Three things worth saying in the app that's in front, if commands.json still knows them.
    func ideas(for app: String?) -> [String] {
        let some = Self.ideas[app ?? ""] ?? ["open Chrome, new tab", "show numbers", "scroll down"]
        return some.filter { if case .run? = brain?.plan($0, frontmostApp: app, requireTrigger: false, menus: false) { return true } else { return false } }
    }
    static let ideas = [
        "Google Chrome": ["new tab", "search for lofi beats", "show numbers"], "Finder": ["open downloads", "new folder", "go up"],
        "Claude": ["new chat", "ask what a mutex is", "toggle sidebar"], "Visual Studio Code": ["toggle terminal", "find file readme", "split editor"],
        "Music": ["play Florida", "pause", "next track"], "WhatsApp": ["find chat Mum", "show numbers", "switch back"],
        "Terminal": ["new tab", "switch back", "open Chrome"],
    ]
}
