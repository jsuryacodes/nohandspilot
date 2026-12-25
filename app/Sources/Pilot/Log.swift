// Log: what Pilot keeps on this Mac. usage.jsonl has every command it handled (never normal dictation), debug.log has how.
import Foundation

enum Log {
    /// Tests and `--render` set PILOT_DATA_DIR, so they never touch your real logs, taught phrases or settings.
    static let isolated = getenv("PILOT_DATA_DIR") != nil
    static let dir: URL = {
        let d = getenv("PILOT_DATA_DIR").map { URL(fileURLWithPath: String(cString: $0), isDirectory: true) }
            ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Pilot")
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }()
    static let prefs = isolated ? UserDefaults(suiteName: "dev.jsurya.pilot.isolated")! : .standard
    static let usageURL = dir.appendingPathComponent("usage.jsonl")
    static let debugURL = dir.appendingPathComponent("debug.log")
    private static let stamp: ISO8601DateFormatter = { let f = ISO8601DateFormatter(); f.timeZone = .current; return f }()
    private static let lock = NSLock()   // the main thread and the Hands queue both write

    /// Adds a line. Past `limit` bytes the file becomes "<name>.old.<ext>" (one old file is kept) and a new one starts.
    static func append(_ line: String, to url: URL, limit: UInt64 = .max) {
        let data = Data((line + "\n").utf8)
        lock.lock(); defer { lock.unlock() }
        guard let file = try? FileHandle(forWritingTo: url) else { try? data.write(to: url); return }
        let size = file.seekToEndOfFile()
        guard size > limit else { file.write(data); try? file.close(); return }
        try? file.close()
        let old = url.deletingPathExtension().appendingPathExtension("old." + url.pathExtension)
        try? FileManager.default.removeItem(at: old)
        try? FileManager.default.moveItem(at: url, to: old)
        try? data.write(to: url)
    }

    static func debug(_ s: String) {
        print(s)
        append("\(stamp.string(from: Date())) \(s)", to: debugURL, limit: 1_000_000)
    }

    /// Every command Pilot handled. Normal dictation is never logged.
    static func usage(source: String, text: String, matched: [String], ok: Bool, error: String?, matchMs: Double, totalMs: Double) {
        guard source != "cli" else { return }   // terminal tests aren't real usage
        var e: [String: Any] = ["time": stamp.string(from: Date()), "source": source, "text": text, "matched": matched, "ok": ok,
                                "matchMs": Decimal(string: String(format: "%.1f", matchMs))!, "totalMs": Int(totalMs.rounded())]
        if let error { e["error"] = error }
        guard let d = try? JSONSerialization.data(withJSONObject: e, options: [.sortedKeys]), let s = String(data: d, encoding: .utf8) else { return }
        append(s, to: usageURL)
        lock.lock(); tally?.add(s); lock.unlock()
    }

    // MARK: today's counts

    struct Tally: Equatable {
        let day: String   // "2026-10-31"
        var said = 0, ran = 0, viaWispr = 0   // viaWispr: of the ones that ran

        mutating func add(_ line: some StringProtocol) {
            guard line.contains("\"time\":\"\(day)"), let o = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any] else { return }
            said += 1
            guard o["ok"] as? Bool == true else { return }
            ran += 1
            if o["source"] as? String == "wispr" { viaWispr += 1 }
        }
    }
    private static var tally: Tally?

    /// The usage log is read once, and once more when the day changes. In between, `usage` keeps the count.
    static func today() -> Tally {
        let day = String(stamp.string(from: Date()).prefix(10))
        lock.lock(); defer { lock.unlock() }
        if let tally, tally.day == day { return tally }
        var fresh = Tally(day: day)
        for line in ((try? String(contentsOf: usageURL, encoding: .utf8)) ?? "").split(separator: "\n") { fresh.add(line) }
        tally = fresh
        return fresh
    }
}
