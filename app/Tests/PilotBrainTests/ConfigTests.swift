// What a hand-edited commands.json can do to the Brain. The sentences themselves are in commands/cases.json (BrainCheck).
import Foundation
import PilotBrain
import Testing

/// A small commands.json, with `extra` replacing or adding top-level keys.
private func brain(_ extra: [String: Any] = [:], apps: [String] = ["Finder"]) throws -> Brain {
    let base: [String: Any] = [
        "triggerWords": ["pilot"], "fillerWords": ["please"], "synonyms": ["launch": "open"], "apps": [:], "macros": [:],
        "commands": [["id": "open", "phrases": ["open {app}"], "action": ["type": "openApp"], "say": "Opened {app}"],
                     ["id": "tab", "phrases": ["new tab"], "action": ["type": "keys", "keys": "cmd+t"]]],
    ]
    return try Brain(json: JSONSerialization.data(withJSONObject: base.merging(extra) { _, new in new }), installedApps: apps)
}

private func actions(_ plan: Plan) -> [Action]? {
    if case .run(let steps) = plan { return steps.flatMap(\.actions) }
    return nil
}

@Test func aMinimalFileWorks() throws {
    #expect(try actions(brain().plan("Pilot, launch Finder, new tab", frontmostApp: nil)) == [.openApp("Finder"), .keys("cmd+t")])
}

@Test(.timeLimit(.minutes(1))) func aSynonymWithoutLettersDoesntHang() throws {
    #expect(try actions(brain(["synonyms": ["-": "open", "…": ""]]).plan("Pilot, new tab", frontmostApp: nil)) == [.keys("cmd+t")])
}

@Test func anEmptyNameNeverMatches() throws {
    let brain = try brain(["apps": ["?!": "Ghost"], "macros": ["please": ["new tab"]]], apps: ["Finder", "—"])
    #expect(brain.resolveApp("...", fuzzy: true) == nil)
    #expect(actions(brain.plan("Pilot, please", frontmostApp: nil)) == nil)
}

@Test func aMacroThatCallsItselfStops() throws {
    let brain = try brain(["macros": ["loop": ["loop"], "ping": ["pong"], "pong": ["ping"], "twice": ["new tab", "new tab"]]])
    #expect(actions(brain.plan("Pilot, loop", frontmostApp: nil)) == nil)
    #expect(actions(brain.plan("Pilot, ping", frontmostApp: nil)) == nil)
    #expect(actions(brain.plan("Pilot, twice", frontmostApp: nil)) == [.keys("cmd+t"), .keys("cmd+t")])
}

@Test func aMistakeIsReportedNotGuessed() throws {
    let commands: [[String: Any]] = [["id": "a", "phrases": ["fly away"], "action": ["type": "teleport"]],
                                     ["id": "b", "phrases": ["side bar"], "action": ["type": "keys", "keys": "TODO", "note": "no shortcut yet"]]]
    let brain = try brain(["commands": commands])
    #expect(actions(brain.plan("Pilot, fly away", frontmostApp: nil)) == [.notConfigured("unknown action type teleport")])
    #expect(actions(brain.plan("Pilot, side bar", frontmostApp: nil)) == [.notConfigured("no shortcut yet")])
    #expect(throws: DecodingError.self) { try Brain(json: Data(#"{"triggerWords": []}"#.utf8)) }
}

@Test func triggerWordsAreTextNotPatterns() throws {
    let brain = try brain(["triggerWords": ["c++ (pilot)", "hey pilot"]])
    #expect(brain.stripTrigger("Hey, pilot: new tab") == "new tab")
    #expect(brain.stripTrigger("ccc pilot new tab") == nil)
}

@Test func theFirstOfTwoAppsWithOneNameWins() throws {
    let brain = try brain(["apps": ["music": "Music"]], apps: ["mu-sic", "MUSIC", "Finder"])
    #expect(brain.resolveApp("Music", fuzzy: false) == "Music")   // your own name for it, before installed ones
}

@Test func typosHaveALimit() throws {
    let brain = try brain(apps: ["Telegram", "Notes", "Notion"])
    #expect(brain.resolveApp("telegrm", fuzzy: true) == "Telegram")
    #expect(brain.resolveApp("telegrm", fuzzy: false) == nil)
    #expect(brain.resolveApp("tlgrm", fuzzy: true) == nil)      // too far
    #expect(brain.resolveApp("not", fuzzy: true) == nil)        // Notes or Notion?
    #expect(brain.resolveApp("no", fuzzy: true) == nil)         // too short to guess
}
