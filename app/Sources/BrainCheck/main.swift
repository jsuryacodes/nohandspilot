// Checks the Brain on every sentence in commands/cases.json, the list the TypeScript Brain is checked on too, with the
// real commands.json. Needs no Xcode: `swift run BrainCheck` in app/. build.sh won't build an app that fails this.
import Foundation
import PilotBrain

typealias Object = [String: Any]
let commands = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? "../commands/commands.json")
let list = try JSONSerialization.jsonObject(with: Data(contentsOf: commands.deletingLastPathComponent().appendingPathComponent("cases.json"))) as! Object
let fixtures = list["fixtures"] as! Object

func makeBrain(taught: [String: [String]] = [:]) throws -> Brain {
    var config = try JSONDecoder().decode(Config.self, from: Data(contentsOf: commands))
    config.macros.merge(taught) { own, _ in own }
    let slots = (fixtures["slots"] as! [String: [[String]]]).mapValues { $0.map { (key: $0[0], value: $0[1]) } }
    let menus = fixtures["menus"] as! [String: [[String]]]
    let brain = Brain(config: config, installedApps: fixtures["apps"] as! [String], appAliases: fixtures["appAliases"] as! [String: String], slotValues: slots)
    brain.menuItems = { menus[$0] ?? [] }
    return brain
}

/// A readback on one line, as cases.json writes it: used words in capitals, "> " before what the hands do, "?" before a miss.
func shown(_ parts: [Readback.Part], _ steps: [Step]) -> String {
    parts.map { p in
        (p.missed ? "?" : "") + p.words.map { $0.used ? $0.text.uppercased() : $0.text.lowercased() }.joined(separator: " ")
            + p.steps.flatMap { steps[$0].hands }.map { hand -> String in
                switch hand {
                case .app(let name): return " > \(name)"
                case .keys(let keys, let times): return " > " + keys.joined() + (times > 1 ? "x\(times)" : "")
                case .types(let text): return " > '\(text)'"
                case .does(let what): return " > \(what)"
                }
            }.joined()
    }.joined(separator: " | ")
}

var checks = 0, failures = 0
func expect(_ what: String, _ got: Any, _ expected: Any) {
    checks += 1
    if got as! NSObject != expected as! NSObject { failures += 1; print("FAIL \(what)\n  got:      \(got)\n  expected: \(expected)") }
}

let brain = try makeBrain()
var count = 0
for group in list["groups"] as! [Object] {
    for c in group["cases"] as! [Object] {
        count += 1
        var text = c["text"] as! String, trigger = c["trigger"] as? Bool ?? true
        let name = "\"\(text)\" [\(c["app"] ?? "-")], \(group["name"]!)"
        let expected = ["actions", "plan", "readback", "suggestion"].filter { c[$0] != nil }
        if expected.isEmpty || !Set(c.keys).isSubset(of: expected + ["text", "app", "trigger", "wake", "typos", "taught", "why"]) {
            failures += 1
            print("FAIL \(name)\n  a key in this case is misspelt, or it expects nothing: \(c.keys.sorted())")
        }
        let brain = try (c["taught"] as? [String: [String]]).map(makeBrain) ?? brain
        if c["wake"] as? Bool == true { text = brain.wakeCommand(text); trigger = false }
        let plan = brain.plan(text, frontmostApp: c["app"] as? String, requireTrigger: trigger, typos: c["typos"] as? Bool ?? true)
        var steps: [Step] = [], suggestion: String?
        if case .run(let s) = plan { steps = s }
        if case .unmatched(_, let s) = plan { suggestion = s }
        if let actions = c["actions"] { expect(name, steps.isEmpty ? NSNull() : steps.flatMap(\.actions).map(\.json), actions) }
        if let p = c["plan"] { expect(name, plan.json, p) }
        if let readback = c["readback"] { expect("readback of " + name, shown(brain.readback(text, plan).parts, steps), readback) }
        if let some = c["suggestion"] { expect("suggestion for " + name, suggestion != nil, some) }
    }
}

// sentences for the speech recognizer: slots filled, no braces left
let training = brain.trainingPhrases()
expect("training sentences", (list["training"] as! [String]).filter { !training.contains($0) }, [String]())
expect("a training sentence with an empty slot", training.filter { $0.contains("{") }, [String]())

// speed: far under anything you'd notice, for long input too
func ms(_ times: Int, _ work: () -> Void) -> Double {
    let start = Date()
    for _ in 0..<times { work() }
    return Date().timeIntervalSince(start) * 1000 / Double(times)
}
let everyday = ms(100) { _ = brain.plan("Pilot, can you open a new Chrome tab, search for Docker networking.", frontmostApp: "Finder") }
expect("an everyday sentence in under 5 ms (\(everyday))", everyday < 5, true)
let chain = "Pilot, " + Array(repeating: "new tab", count: 200).joined(separator: ", "), words = Array(repeating: "la", count: 1000).joined(separator: " ")
let long = ms(1) {
    if case .run(let steps) = brain.plan(chain, frontmostApp: nil) { expect("a chain of 200", steps.count, 200) } else { expect("a chain of 200 runs", false, true) }
    if case .run(let steps) = brain.plan("Pilot, type " + words, frontmostApp: nil) { expect("1,000 dictated words", steps.flatMap(\.actions).map(\.json), [Action.type(words).json]) }
    else { expect("1,000 dictated words run", false, true) }
}
expect("both long ones in under 500 ms (\(long))", long < 500, true)

print("\(count) sentences, \(checks) checks, \(training.count) training sentences")
print(String(format: "a plan takes %.2f ms; 200 commands and 1,000 words together %.1f ms", everyday, long))
print(failures == 0 ? "All brain checks passed" : "\(failures) failure(s)")
exit(failures == 0 ? 0 : 1)
