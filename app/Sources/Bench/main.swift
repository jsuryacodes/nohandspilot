// How long the Brain takes to turn a sentence into a plan, on sentences people really said. From app/:
//   swift run -c release Bench ~/Library/Application\ Support/Pilot/usage.jsonl
// Without a log it uses commands/cases.json, so anyone can run it. Prints counts and times, never a sentence.
//
// Every round starts a fresh Brain and plays the whole list in order, because that's how Pilot is used: an app name costs
// more the first time it's said than the next. A sentence's time is its median over the rounds.
import Foundation
import PilotBrain

let rounds = 10
let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../..").standardized
let log = CommandLine.arguments.dropFirst().first.map { URL(fileURLWithPath: ($0 as NSString).expandingTildeInPath) }

func json(_ data: Data) -> [String: Any]? { try? JSONSerialization.jsonObject(with: data) as? [String: Any] }

/// The sentences, and whether each one ran: as logged, or as the test case expects.
func load() throws -> [(text: String, ran: Bool)] {
    if let log {
        return try String(contentsOf: log, encoding: .utf8).split(separator: "\n").compactMap { line in
            json(Data(line.utf8)).flatMap { o in (o["text"] as? String).map { ($0, o["ok"] as? Bool == true) } }
        }
    }
    let cases = json(try Data(contentsOf: repo.appendingPathComponent("commands/cases.json")))?["cases"] as? [[String: Any]] ?? []
    return cases.compactMap { c in (c["text"] as? String).map { ($0, c["actions"] is [Any]) } }
}

/// This Mac's apps, by file name, from the folders Pilot looks in.
func installedApps() -> [String] {
    ["/Applications", "/Applications/Utilities", "/System/Applications", "/System/Applications/Utilities", "/System/Library/CoreServices", NSHomeDirectory() + "/Applications"]
        .flatMap { (try? FileManager.default.contentsOfDirectory(atPath: $0)) ?? [] }.filter { $0.hasSuffix(".app") }.map { String($0.dropLast(4)) }
}

func machine() -> String {
    var size = 0
    sysctlbyname("machdep.cpu.brand_string", nil, &size, nil, 0)
    var name = [CChar](repeating: 0, count: size)
    sysctlbyname("machdep.cpu.brand_string", &name, &size, nil, 0)
    return String(cString: name) + ", macOS " + ProcessInfo.processInfo.operatingSystemVersionString.replacingOccurrences(of: "Version ", with: "")
}

let said = try load(), apps = installedApps()
let commands = try Data(contentsOf: repo.appendingPathComponent("commands/commands.json"))
var times = said.map { _ in [Double]() }
for round in 0...rounds {   // round 0 warms up and isn't counted
    let brain = try Brain(json: commands, installedApps: apps, slotValues: [
        "folder": ["downloads", "documents", "desktop", "home", "applications"].map { ($0, "/" + $0) }, "profile": [("Personal", "Default"), ("Work", "Profile 1")],
    ])
    _ = brain.plan("open chrome, new tab", frontmostApp: nil, requireTrigger: false)
    for (i, s) in said.enumerated() {
        let start = DispatchTime.now().uptimeNanoseconds
        _ = brain.plan(s.text, frontmostApp: "Google Chrome", requireTrigger: false)
        if round > 0 { times[i].append(Double(DispatchTime.now().uptimeNanoseconds - start) / 1e6) }
    }
}

func row(_ name: String, _ which: (Bool) -> Bool) {
    let t = zip(said, times).filter { which($0.0.ran) }.map { $0.1.sorted()[rounds / 2] }.sorted()
    guard !t.isEmpty else { return }
    let at = [0.5, 0.9, 0.95, 0.99, 1].map { p in String(format: "%9.3f", t[max(0, Int((p * Double(t.count)).rounded(.up)) - 1)]) }   // nearest rank: a time that happened
    print(name.padding(toLength: 10, withPad: " ", startingAt: 0) + String(format: "%7d", t.count) + at.joined())
}
print("\(machine()), \(apps.count) apps, \(said.count) sentences from \(log?.lastPathComponent ?? "cases.json"), \(rounds) rounds\n")
print("ms          count   median      p90      p95      p99      max")
row("ran") { $0 }
row("didn't") { !$0 }
row("all") { _ in true }
