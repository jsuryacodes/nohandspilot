// Wake word: Pilot hears its name, "Pilot", with Apple's offline speech recognizer and at once starts Wispr Flow's
// hands-free mode through Wispr's own link. The name is the only word Pilot ever takes from Apple's recognizer: one
// second after it the transcript is cancelled (that second is read only to see it wasn't "No Hands Pilot"), and
// nothing after the name is run, typed or logged. Wispr writes
// every command. When the microphone goes quiet (its loudness, not words) Pilot stops Wispr, and Wispr's paste is the
// command. Wispr's mic needs ~0.37 s to open, so the screen says "Listening" only then. "Pilot, dictate" starts
// Wispr for free text and stops it when you go quiet. Off unless you switch it on (Pilot menu, or "start listening").
// Main thread only, except the audio tap.
import AppKit
import AVFoundation
import Carbon
import Speech

final class WakeWord {
    static let shared = WakeWord()
    /// "Pilot" was heard: Wispr is starting.
    var onWake: () -> Void = {}
    /// It wasn't you calling Pilot after all: Wispr was stopped, drop whatever it sends.
    var onCancel: () -> Void = {}
    /// Wispr's mic is on: say the command now (or, dictating, whatever you want typed).
    var onListening: (_ dictating: Bool) -> Void = { _ in }
    /// You went quiet and Pilot stopped Wispr: whether you spoke while its mic was on (only then can its text follow).
    var onCommand: (_ spoke: Bool) -> Void = { _ in }
    /// You went quiet and the dictation is over.
    var onDictated: () -> Void = {}
    var isOn: Bool { Log.prefs.bool(forKey: "wakeWord") }
    /// How loud you've been since Wispr's mic came on, 0 to 1, about 47 a second: the voice line on screen.
    var levels: [Float] { lock.lock(); defer { lock.unlock() }; return heardLevels }

    // Seconds of quiet (the mic's loudness) that end a command and a dictation, how long to wait for you to start once
    // Wispr's mic is on, and the longest a command may run. Tune here: a shorter pause runs sooner but cuts off anyone
    // who stops mid-command (a beat at a comma is ~0.5 s).
    private let quietAfterCommand = 1.0, quietAfterDictation = 2.0, waitForFirstWord = 6.0, longestCommand = 15.0
    // Measured on this Mac (29 Oct): Wispr's mic is on 0.35–0.38 s after its link or its fn key.
    private let wisprMicDelay = 0.37
    /// How Apple's recognizer writes "Pilot". "Violet" came up twice on 70 of your recordings; "Pilots" / "Pilot's" too.
    static let names: Set<String> = ["pilot", "pilots", "pilate", "pilates", "violet"]

    static let needsPermission = "Turn on the Microphone and Speech Recognition for Pilot in Settings"

    private enum Mode { case listening, command, dictation }
    private var mode = Mode.listening
    private let engine = AVAudioEngine()
    private let recognizer: SFSpeechRecognizer? = {
        let r = SFSpeechRecognizer()   // your language, if it works offline
        return r?.supportsOnDeviceRecognition == true ? r : SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    }()
    private let lock = NSLock()   // guards the six below: the audio thread writes them
    private var heardLevels: [Float] = [], hearing = false   // hearing: from Wispr's mic coming on until you go quiet
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var lastBuffer = Date(), lastLoud = Date.distantPast, noiseFloor: Float = -50
    private var task: SFSpeechRecognitionTask?
    private var generation = 0, words: [String] = []   // the transcript while listening for the name, lowercased letters
    private var taskStarted = Date(), lastChange = Date(), sessionStarted = Date(), lastRestart = Date.distantPast
    private var wisprStarted = Date(), checkUntil = Date.distantPast
    private(set) var wisprStopped = Date.distantPast
    private var timer: Timer?
    private var languageModel: Any?, trained: [String] = []   // an SFSpeechLanguageModel.Configuration (macOS 14+)

    private init() {
        NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main) { [weak self] _ in
            guard let self, isOn || mode != .listening else { return }   // the microphone changed (AirPods connected)
            stopEngine()
            prepare { if self.mode == .listening { self.newTask() } }
        }
    }

    /// Listening for "Pilot" on or off, remembered across restarts.
    func setOn(_ on: Bool) {
        Log.prefs.set(on, forKey: "wakeWord")
        if on {
            prepare { [self] in
                newTask()
                Log.debug("Wake word: listening (\(recognizer?.locale.identifier ?? "?"), offline)")
            }
        } else if mode == .listening {
            stopEngine()
            Log.debug("Wake word: off")
        }
    }

    /// "Pilot, dictate": Wispr types whatever you say next, until you pause. Works with listening off too.
    func dictate() { prepare { [self] in begin(.dictation) } }

    /// Teaches Apple's recognizer the sentences the name comes in ("Pilot open chrome", …), so it hears "Pilot" reliably:
    /// a custom language model, built on this Mac in ~2 s and used from the next transcript on. It heard "Pilot" in all
    /// 70 of your recordings from Wispr's history. Only the name is ever used. Rebuilt only when the phrases change.
    func train(_ phrases: [String]) {
        guard #available(macOS 14, *), let locale = recognizer?.locale else { return }
        let sentences = ["Pilot"] + phrases.map { "Pilot " + $0 }
        guard sentences != trained else { return }
        trained = sentences
        let dir = Log.dir.appendingPathComponent("speech")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let asset = dir.appendingPathComponent("pilot.bin")
        let config = SFSpeechLanguageModel.Configuration(languageModel: dir.appendingPathComponent("pilot.lm"), vocabulary: dir.appendingPathComponent("pilot.vocab"))
        let start = Date()
        Task {
            let data = SFCustomLanguageModelData(locale: locale, identifier: "dev.jsurya.pilot", version: "1")
            data.insert(phraseCount: .init(phrase: "Pilot", count: 50))
            for name in ["No Hands Pilot", "nohandspilot", "nohandspilot dot vercel dot app"] { data.insert(phraseCount: .init(phrase: name, count: 50)) }   // so "No…" isn't heard as "Pilot"
            for s in sentences.dropFirst() { data.insert(phraseCount: .init(phrase: s, count: 10)) }
            do {
                try await data.export(to: asset)
                if #available(macOS 26, *) { try await SFSpeechLanguageModel.prepareCustomLanguageModel(for: asset, configuration: config) }
                else { try await SFSpeechLanguageModel.prepareCustomLanguageModel(for: asset, clientIdentifier: "dev.jsurya.pilot", configuration: config) }
                let count = sentences.count
                DispatchQueue.main.async {
                    let w = WakeWord.shared
                    w.languageModel = config
                    Log.debug(String(format: "Wake word: taught the recognizer %d sentences in %.1f s", count, Date().timeIntervalSince(start)))
                    if w.mode == .listening, w.task != nil { w.newTask() }   // use it now
                }
            } catch {
                Log.debug("Wake word: couldn't build the language model, using the plain one: \(error.localizedDescription)")
            }
        }
    }

    /// Permissions, then the microphone, then `then`.
    private func prepare(_ then: @escaping () -> Void) {
        SFSpeechRecognizer.requestAuthorization { speech in
            AVCaptureDevice.requestAccess(for: .audio) { mic in
                DispatchQueue.main.async { [self] in
                    guard speech == .authorized, mic else {
                        Log.prefs.set(false, forKey: "wakeWord")
                        ReadbackPanel.note(Self.needsPermission, needsYou: true, seconds: 5)
                        return
                    }
                    guard recognizer?.supportsOnDeviceRecognition == true else { ReadbackPanel.note("This Mac has no offline speech recognition, so Pilot can’t listen for its name", needsYou: true, seconds: 4); return }
                    if !engine.isRunning {
                        do { try startEngine() } catch { ReadbackPanel.note("Couldn’t open the microphone: \(error.localizedDescription)", needsYou: true, seconds: 4); return }
                    }
                    then()
                }
            }
        }
    }

    private func startEngine() throws {
        let input = engine.inputNode
        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: 1024, format: input.outputFormat(forBus: 0)) { [weak self] buffer, _ in
            guard let self else { return }
            let db = Self.level(buffer), now = Date()
            lock.lock()
            request?.append(buffer)
            lastBuffer = now
            noiseFloor = db < noiseFloor ? db : noiseFloor + (db - noiseFloor) * 0.002   // drops at once, rises slowly
            if db > max(noiseFloor + 15, -60) { lastLoud = now }   // speech, not the room
            if hearing { heardLevels.append(min(1, max(0, (db - max(noiseFloor, -60) - 6) / 32))) }
            lock.unlock()
        }
        engine.prepare()
        try engine.start()
        lock.lock(); lastBuffer = Date(); lock.unlock()
        if timer == nil { timer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in self?.tick() } }
    }

    /// Loudness of a buffer, in dB below full scale.
    private static func level(_ b: AVAudioPCMBuffer) -> Float {
        guard let d = b.floatChannelData?[0], b.frameLength > 0 else { return -100 }
        var sum: Float = 0
        for i in 0..<Int(b.frameLength) { sum += d[i] * d[i] }
        return 10 * log10(sum / Float(b.frameLength) + 1e-10)
    }

    private func stopEngine() {
        engine.stop()
        engine.inputNode.removeTap(onBus: 0)
        task?.cancel()
        task = nil
        lock.lock(); request?.endAudio(); request = nil; lock.unlock()
    }

    /// A fresh transcript, so one "Pilot" can't fire twice and a task never grows all day.
    private func newTask() {
        guard let recognizer else { return }
        task?.cancel()
        let r = SFSpeechAudioBufferRecognitionRequest()
        r.requiresOnDeviceRecognition = true   // never leaves the Mac
        r.shouldReportPartialResults = true
        r.contextualStrings = ["Pilot"]
        if #available(macOS 14, *), let lm = languageModel as? SFSpeechLanguageModel.Configuration { r.customizedLanguageModel = lm }
        lock.lock(); request?.endAudio(); request = r; lock.unlock()
        generation += 1
        let gen = generation
        words = []; taskStarted = Date()
        task = recognizer.recognitionTask(with: r) { [weak self] result, error in
            guard let self, gen == generation else { return }   // a task already replaced
            if let result { heard(result.bestTranscription.segments.map(\.substring)) }
            if (error != nil || result?.isFinal == true), engine.isRunning {   // e.g. a long silence ended it, even mid-command
                let failing = Date().timeIntervalSince(taskStarted) < 1   // at once: don't spin; otherwise no deaf gap
                if failing, let error { Log.debug("Wake word: the recognizer failed (\(error.localizedDescription)), retrying") }
                DispatchQueue.main.asyncAfter(deadline: .now() + (failing ? 0.5 : 0)) { [weak self] in if self?.generation == gen { self?.newTask() } }
            }
        }
    }

    /// The name, said to Pilot: not the "pilot" in the project's name, "No Hands Pilot", however the recognizer writes
    /// "no hands" ("hand", "hans", "hens", "and", "nohands"; checked on 31 Oct with Indian English voices). Looks at
    /// the two words on each side of it.
    static func calls(_ words: [String], at i: Int) -> Bool {
        guard names.contains(words[i]) else { return false }
        return !(words[max(0, i - 2)..<i] + words[(i + 1)..<min(words.count, i + 3)]).contains { w in
            ["no", "know", "and", "ands", "ends"].contains(w) || w.hasPrefix("han") || w.hasPrefix("hen") || w.hasSuffix("hands")
        }
    }

    /// After waking: the recognizer has corrected "Pilot" to the project's name. Stricter than `calls`, because a command may
    /// follow the name by now: "Pilot, mute and pause" has an "and" next to it and must go on.
    static func isProjectName(_ words: [String]) -> Bool {
        words.contains(where: names.contains) && !words.indices.contains { calls(words, at: $0) }
            && words.contains { $0.hasPrefix("han") || $0.hasPrefix("hen") || $0.hasSuffix("hands") }
    }

    /// Only ever looks for the name. Nothing else in the transcript is kept past this function.
    private func heard(_ segments: [String]) {
        guard mode != .dictation else { return }
        let split = segments.flatMap { $0.split(separator: " ") }.map { $0.lowercased().filter(\.isLetter) }   // a final result can hold "Pilot scroll" in one segment
        guard split != words else { return }
        words = split
        lastChange = Date()
        if mode == .command {   // the first second after waking: was it "No Hands Pilot" after all? Nothing else is read
            if Date() < checkUntil, Self.isProjectName(words) { cancelWake() }
            return
        }
        guard words.indices.contains(where: { Self.calls(words, at: $0) }) else { return }
        wake()
    }

    /// The recognizer corrected itself ("Pilot" was the "No" of "No Hands Pilot"): stop Wispr, drop its text.
    private func cancelWake() {
        openWispr("stop-hands-free")
        wisprStopped = Date()
        mode = .listening
        lock.lock(); hearing = false; lock.unlock()
        Log.debug("Wake word: it was \"No Hands Pilot\", stopped Wispr")
        onCancel()
        newTask()
    }

    /// The name was heard: start Wispr at once.
    private func wake() {
        // Holding Wispr's fn key: already dictating. The key itself (63), not the fn flag, which a shortcut any app sends
        // can leave on until you next touch the keyboard.
        if CGEventSource.keyState(.hidSystemState, key: 63) {
            Log.debug("Wake word: heard the name with fn held (Wispr's key), so it's Wispr's")
            newTask()
            return
        }
        begin(.command)   // starts Wispr first: every millisecond here is speech it misses
        Log.debug("Wake word: heard the name, starting Wispr" + (IsSecureEventInputEnabled() ? " (secure input is on: its paste is read from the clipboard)" : ""))
        onWake()
    }

    /// Stops transcribing (the name was the last word Apple's recognizer gets) and starts Wispr.
    private func begin(_ m: Mode) {
        mode = m
        if m == .command { checkUntil = Date() + 1 } else { stopTranscript() }   // a command keeps it 1 s, to check the name
        sessionStarted = Date()
        let wait = max(0, wisprStopped.timeIntervalSinceNow + 0.5)   // Wispr ignores a start while it finishes the last session
        wisprStarted = Date() + wait
        DispatchQueue.main.asyncAfter(deadline: .now() + wait) { self.openWispr("start-hands-free") }
        DispatchQueue.main.asyncAfter(deadline: .now() + wait + wisprMicDelay) { [self] in
            guard mode == m else { return }
            lock.lock(); heardLevels = []; hearing = true; lock.unlock()
            onListening(m == .dictation)
        }
    }

    /// No more transcript: nothing after the name is heard by Apple's recognizer.
    private func stopTranscript() {
        generation += 1   // any late result of the old transcript is ignored
        task?.cancel()
        task = nil
        lock.lock(); request?.endAudio(); request = nil; lock.unlock()
        words = []
    }

    private func tick() {
        lock.lock(); let audio = Date().timeIntervalSince(lastBuffer) < 2, loud = lastLoud; lock.unlock()
        guard engine.isRunning, audio else {   // the mic stopped by itself (sleep, a device gone): start it again
            if isOn || mode != .listening, Date().timeIntervalSince(lastRestart) > 3 {
                lastRestart = Date()
                Log.debug("Wake word: the microphone stopped, restarting it")
                stopEngine()
                prepare { if self.mode == .listening { self.newTask() } }
            }
            return
        }
        if mode == .listening {
            if Date().timeIntervalSince(taskStarted) > 60, Date().timeIntervalSince(lastChange) > 1 { newTask() }   // never mid-word
            return
        }
        if task != nil, Date() > checkUntil { stopTranscript() }
        let spoke = loud > wisprStarted + wisprMicDelay   // only what Wispr's mic could hear counts
        let quiet = Date().timeIntervalSince(loud), elapsed = Date().timeIntervalSince(sessionStarted)
        let pause = mode == .command ? quietAfterCommand : quietAfterDictation
        if spoke ? quiet > pause : elapsed > waitForFirstWord + wisprMicDelay { finish(spoke: spoke) }
        else if elapsed > (mode == .command ? longestCommand : 120) { finish(spoke: spoke) }
    }

    private func finish(spoke: Bool) {
        let took = String(format: "%.1f s", Date().timeIntervalSince(sessionStarted))
        openWispr("stop-hands-free")
        wisprStopped = Date()
        let was = mode
        mode = .listening
        lock.lock(); hearing = false; lock.unlock()
        Log.debug("Wake word: stopped Wispr after \(took) (\(spoke ? "you spoke" : "nothing said"))")
        if was == .command { onCommand(spoke) } else { onDictated() }
        if isOn { newTask() } else { stopEngine() }   // a dictation can run with listening off
    }

    private func openWispr(_ route: String) {
        let config = NSWorkspace.OpenConfiguration()
        config.activates = false   // your app stays in front, so Wispr's text lands there
        NSWorkspace.shared.open(URL(string: "wispr-flow://" + route)!, configuration: config)
    }
}
