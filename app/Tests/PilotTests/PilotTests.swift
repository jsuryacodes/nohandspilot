// The app's rules that need no screen, microphone or permission.
import CoreGraphics
import Foundation
@testable import Pilot
import PilotBrain
import Testing

@Suite struct Keys {
    @Test func shortcuts() throws {
        let (t, flags) = try #require(Hands.parseKeys("cmd+shift+t"))
        #expect(t == 17 && flags == [.maskCommand, .maskShift])
        #expect(Hands.parseKeys("Control + Option + P")?.0 == 35)
        #expect(Hands.parseKeys("cmd+`")?.0 == 50)
    }
    @Test func arrowsCarryTheFlagsARealArrowKeyHas() {
        #expect(Hands.parseKeys("ctrl+right")?.1 == [.maskControl, .maskNumericPad, .maskSecondaryFn])
    }
    @Test func unknownKeysAreRefused() {
        for bad in ["", "cmd", "cmd+blorp"] { #expect(Hands.parseKeys(bad) == nil) }
    }
    @Test func everyShortcutInCommandsExists() throws {
        for c in try brain().config.commands {
            let single = c.action.keys.map { [$0] } ?? [], steps = (c.action.steps ?? []).filter { !$0.contains(":") }
            for k in single + steps where !k.hasPrefix("TODO") { #expect(Hands.parseKeys(k.replacingOccurrences(of: "{n}", with: "3")) != nil, "\(c.id): \(k)") }
        }
    }
}

@Suite struct Clicking {
    func el(_ name: String, _ role: String = "AXButton", x: CGFloat = 0, y: CGFloat = 0, menu: [String]? = nil) -> Screen.Element {
        .init(el: nil, menu: menu, role: role, name: name, frame: menu == nil ? CGRect(x: x, y: y, width: 40, height: 20) : .zero)
    }
    func names(_ target: String, _ all: [Screen.Element]) -> [String] { Screen.matches(target, in: all).map(\.name) }

    @Test func exactThenPrefixThenAllWords() {
        let all = [el("Please send now"), el("Send later", x: 100), el("Send", x: 200)]
        #expect(names("send", all) == ["Send"])
        #expect(names("send", Array(all.prefix(2))) == ["Send later"])
        #expect(names("send", [all[0]]) == ["Please send now"])
    }
    @Test func wholeWordsOnly() { #expect(names("send", [el("Sender")]).isEmpty) }
    @Test func windowBeforeMenuAndControlBeforeText() {
        #expect(Screen.matches("save", in: [el("Save", menu: ["File", "Save"]), el("Save")]).first?.menu == nil)
        #expect(Screen.matches("save", in: [el("Save", "AXStaticText"), el("Save", x: 100)]).map(\.role) == ["AXButton"])
    }
    @Test func aTieKeepsBothButARowAndItsCellAreOne() {
        #expect(names("sign in", [el("Sign in"), el("Sign in", y: 300)]).count == 2)
        #expect(names("inbox", [el("Inbox", "AXRow"), el("Inbox", "AXCell")]).count == 1)
    }
    @Test func theSendButton() { #expect(names("send button", [el("Send")]) == ["Send"]) }

    @Test func badgesGoTopToBottomThenLeftToRight() {
        let all = [el("c", x: 0, y: 100), el("b", x: 90, y: 3), el("a", x: 10, y: 5)]
        #expect(all.sorted(by: Screen.readingOrder).map(\.name) == ["a", "b", "c"])
    }
    @Test func ordinals() {
        #expect(Screen.ordinal("first one", count: 3) == 1)
        #expect(Screen.ordinal("third", count: 3) == 3)
        #expect(Screen.ordinal("last one", count: 7) == 7)
        #expect(Screen.ordinal("last", count: 0) == nil)
        #expect(Screen.ordinal("sign in", count: 3) == nil)
    }
}

@Suite struct WakePastes {
    let t = Date(timeIntervalSince1970: 1000)

    @Test func ordinaryDictationIsLeftAlone() {
        var w = WakeWindow()
        let r1 = w.paste("Dear Sam", t)
        #expect(r1 == .notMine)
    }
    @Test func theFirstPasteIsTheCommandAndTheNextIsDropped() {
        var w = WakeWindow()
        w.started()
        #expect(w.isWaiting(t))
        let r2 = w.paste("Open Chrome.", t)
        #expect(r2 == .command)
        #expect(!w.isWaiting(t))
        let r3 = w.paste("Rome.", t + 0.5)
        #expect(r3 == .again)
        let r4 = w.paste("Dear Sam", t + 1.1)
        #expect(r4 == .notMine)   // dictated right after: typed
    }
    @Test func textThatComesTooLateIsOrdinary() {
        var w = WakeWindow()
        w.started()
        _ = w.stopped(spoke: true, t)
        #expect(w.isWaiting(t + 2.4))
        let r5 = w.paste("Open Chrome", t + 2.6)
        #expect(r5 == .notMine)
    }
    @Test func givingUpStillCatchesLateText() {
        var w = WakeWindow()
        w.started()
        let id = w.stopped(spoke: true, t)
        let r6 = w.gaveUp(on: id, t + 2.5)
        #expect(r6)
        let r7 = w.paste("Open Chrome", t + 4)
        #expect(r7 == .command)
        let r8 = w.gaveUp(on: id, t + 5)
        #expect(!r8)
    }
    @Test func anOldWakeCantEndANewOne() {
        var w = WakeWindow()
        w.started()
        let old = w.stopped(spoke: true, t)
        w.started()
        let r9 = w.gaveUp(on: old, t + 2.5)
        #expect(!r9)
        #expect(w.isWaiting(t + 60))
    }
    @Test func theProjectsNameIsNotACommand() {
        for text in ["No Hands Pilot is live", "NoHandsPilot.", "Hands Pilot"] {
            var w = WakeWindow()
            w.started()
            let r10 = w.paste(text, t)
            #expect(r10 == .projectName)
        }
        var w = WakeWindow()
        w.started()
        w.cancelled(t)
        let r11 = w.paste("open Chrome", t + 1)
        #expect(r11 == .again)
        let r12 = w.paste("Dear Sam", t + 3.1)
        #expect(r12 == .notMine)
    }
}

@Suite struct Logs {
    let dir: URL = {
        let d = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try! FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }()

    @Test func startsOverPastTheLimitAndKeepsOneOldFile() throws {
        let url = dir.appendingPathComponent("debug.log")
        for i in 1...7 { Log.append("line \(i)", to: url, limit: 15) }   // three lines, then a new file
        #expect(try String(contentsOf: url, encoding: .utf8) == "line 7\n")
        #expect(try String(contentsOf: dir.appendingPathComponent("debug.old.log"), encoding: .utf8) == "line 4\nline 5\nline 6\n")
        #expect(try FileManager.default.contentsOfDirectory(atPath: dir.path).count == 2)
    }
    @Test func withoutALimitNothingIsLost() throws {
        let url = dir.appendingPathComponent("usage.jsonl")
        for i in 1...50 { Log.append("\(i)", to: url) }
        #expect(try String(contentsOf: url, encoding: .utf8).split(separator: "\n").count == 50)
    }
    @Test func todaysCount() {
        var t = Log.Tally(day: "2026-10-31")
        t.add(#"{"ok":true,"source":"wispr","time":"2026-10-31T01:00:00+05:30"}"#)
        t.add(#"{"ok":true,"source":"bar","time":"2026-10-31T01:00:00+05:30"}"#)
        t.add(#"{"ok":false,"source":"wispr","time":"2026-10-31T01:00:00+05:30"}"#)
        t.add(#"{"ok":true,"source":"wispr","time":"2026-10-30T23:59:00+05:30"}"#)
        t.add(#"{"ok":true,"time":"2026-10-31"#)   // cut off mid-write
        #expect(t == Log.Tally(day: "2026-10-31", said: 3, ran: 2, viaWispr: 1))
    }
}

@Suite struct OnScreen {
    func sentence(_ text: String) throws -> Sentence {
        let b = try brain(), plan = b.plan(text, frontmostApp: "Finder", requireTrigger: false)
        guard case .run(let steps) = plan else { return Sentence(b.readback(text, plan), []) }
        return Sentence(b.readback(text, plan), steps)
    }
    @Test func partsFollowTheirSteps() throws {
        var s = try sentence("study mode, scroll down")   // four steps, then one
        #expect(s.says.count == 5)
        s.outcome = .doing(step: 2)
        #expect(s.state(of: 0) == .doing(0.5) && s.state(of: 1) == .waiting)
        s.outcome = .failed(step: 4, why: "No window to scroll")
        #expect(s.state(of: 0) == .done && s.state(of: 1) == .failed)
        s.outcome = .failed(step: 1, why: "x")
        #expect(s.state(of: 0) == .failed && s.state(of: 1) == .notRun)
    }
    @Test func onAMissOnlyTheMissedPartIsLoud() throws {
        var s = try sentence("open Chrome, blorp the thing")
        s.outcome = .missed(suggestion: "open {app}")
        #expect(s.state(of: 0) == .notRun && s.state(of: 1) == .missed)
        #expect(!s.isLoud(s.parts[0].words[0], in: 0) && s.isLoud(s.parts[1].words[0], in: 1))
        #expect(s.status.contains("Nothing ran. Try “open …”."))
    }
    @Test func everySuggestedCommandRuns() throws {
        let b = try brain()
        for (app, ideas) in Pilot.ideas { for idea in ideas {
            guard case .run = b.plan(idea, frontmostApp: app, requireTrigger: false, menus: false) else { Issue.record("\(idea) in \(app)"); continue }
        } }
    }
}

private func brain() throws -> Brain {   // tests run in app/
    try Brain(json: Data(contentsOf: URL(fileURLWithPath: "../commands/commands.json")), installedApps: ["Google Chrome", "Claude", "Finder", "Music", "Visual Studio Code", "Terminal", "WhatsApp"],
              slotValues: ["folder": [("downloads", "/Users/me/Downloads")]])
}
