// How long the Brain takes to turn a sentence into a plan, on sentences people really said. From app/:
//   swift run -c release Bench ~/Library/Application\ Support/Pilot/usage.jsonl
// Without a log it uses commands/cases.json, so anyone can run it. Prints counts and times, never a sentence.
//
// "replay": every round starts a fresh Brain and plays the whole list in order, because an app name costs more the first
// time it's said than the next. A sentence's time is its median over the rounds.
// "after a pause": the same sentences one at a time, 0.3 s apart. That's closer to real use: by the time you speak, the
// processor has slowed down and its caches are cold.
import Foundation
import PilotBrain

let rounds = 10
let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../..").standardized
let log = CommandLine.arguments.dropFirst().first.map { URL(fileURLWithPath: ($0 as NSString).expandingTildeInPath) }

func json(_ data: Data) -> [String: Any]? { try? JSONSerialization.jsonObject(with: data) as? [String: Any] }

/// The sentences, and whether each one ran: as logged, or as the test case expects.
func load() throws -> [(text: String, ran: Bool)] {
    if let log {
        guard FileManager.default.fileExists(atPath: log.path) else { print("No log at \(log.path)"); exit(1) }
        return try String(contentsOf: log, encoding: .utf8).split(separator: "\n").compactMap { line in
            json(Data(line.utf8)).flatMap { o in (o["text"] as? String).map { ($0, o["ok"] as? Bool == true) } }
        }
    }
    let groups = json(try Data(contentsOf: repo.appendingPathComponent("commands/cases.json")))?["groups"] as? [[String: Any]] ?? []
    return groups.flatMap { $0["cases"] as? [[String: Any]] ?? [] }.compactMap { c in
        c["actions"].map { (c["text"] as? String ?? "", $0 is [Any]) }
    }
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

func freshBrain() throws -> Brain {
    let brain = try Brain(json: commands, installedApps: apps, slotValues: [
        "folder": ["downloads", "documents", "desktop", "home", "applications"].map { ($0, "/" + $0) }, "profile": [("Personal", "Default"), ("Work", "Profile 1")],
    ])
    _ = ms(brain, "open chrome, new tab")
    return brain
}

func ms(_ brain: Brain, _ text: String) -> Double {
    let start = DispatchTime.now().uptimeNanoseconds
    _ = brain.plan(text, frontmostApp: "Google Chrome", requireTrigger: false)
    return Double(DispatchTime.now().uptimeNanoseconds - start) / 1e6
}

/// Nearest rank: every number printed is a time that happened.
func row(_ name: String, _ times: [Double]) {
    guard !times.isEmpty else { return }
    let t = times.sorted()
    let at = [0.5, 0.9, 0.95, 0.99, 1].map { p in String(format: "%9.3f", t[max(0, Int((p * Double(t.count)).rounded(.up)) - 1)]) }
    print(name.padding(toLength: 15, withPad: " ", startingAt: 0) + String(format: "%6d", t.count) + at.joined())
}

print("\(machine()), \(apps.count) apps, \(said.count) sentences from \(log?.lastPathComponent ?? "cases.json")\n")
print("replay (ms)     count   median      p90      p95      p99      max")
var times = said.map { _ in [Double]() }
for round in 0...rounds {   // round 0 warms up and isn't counted
    let brain = try freshBrain()
    for (i, s) in said.enumerated() {
        let t = ms(brain, s.text)
        if round > 0 { times[i].append(t) }
    }
}
let medians = zip(said, times).map { (ran: $0.0.ran, ms: $0.1.sorted()[rounds / 2]) }
row("ran", medians.filter(\.ran).map(\.ms))
row("didn't", medians.filter { !$0.ran }.map(\.ms))
row("all", medians.map(\.ms))

let brain = try freshBrain(), ran = said.filter(\.ran)
said.forEach { _ = ms(brain, $0.text) }   // it has been running for a while
row("after a pause", stride(from: 0, to: ran.count, by: max(1, ran.count / 30)).map { i in
    usleep(300_000)
    return ms(brain, ran[i].text)
})
