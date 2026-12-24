// Measures how loud each example command is as it's spoken, for the voice line on the website:
//   swift web/scripts/voice-lines.swift > web/src/voice/lines.json
// The voice is macOS's own speech synthesiser, so no recording of a person ships with the site.
import AVFoundation

let sentences = [
    "Pilot, can you open Chrome, new tab, and search for Docker networking.",
    "Pilot, play lofi beats on YouTube.",
    "Pilot, show numbers.",
    "Pilot, click 3.",
    "Pilot, pause the video.",
    "Pilot, could you please open the terminal in VS Code.",
    "Pilot, study mode.",
    "Pilot, click on the send button.",
]
let step = 0.02   // seconds per sample

/// Says when each word starts. The compact voices send no word markers, so this is the only source of timing.
final class Words: NSObject, AVSpeechSynthesizerDelegate {
    var onWord: (NSRange) -> Void = { _ in }
    func speechSynthesizer(_ s: AVSpeechSynthesizer, willSpeakRangeOfSpeechString range: NSRange, utterance: AVSpeechUtterance) { onWord(range) }
}
let words = Words()

/// Loudness every 20 ms from 0 (silence) to 1, and when each word starts and ends (seconds).
struct Line: Encodable { let text: String; let seconds: Double; let level: [Double]; let words: [Word] }
struct Word: Encodable { let text: String; let from: Double; let to: Double }

func measure(_ text: String, _ synth: AVSpeechSynthesizer, _ done: @escaping (Line) -> Void) {
    let utterance = AVSpeechUtterance(string: text)
    utterance.voice = AVSpeechSynthesisVoice(language: "en-US")
    var samples: [Float] = [], rate = 22_050.0, marks: [(at: Int, range: NSRange)] = [], finished = false
    words.onWord = { marks.append((samples.count, $0)) }
    synth.write(utterance, toBufferCallback: { buffer in
        guard let b = buffer as? AVAudioPCMBuffer else { return }
        rate = b.format.sampleRate
        let n = Int(b.frameLength)
        if n == 0 {   // the end (sometimes sent twice)
            guard !finished else { return }
            finished = true
            let size = Int(rate * step)
            let db = stride(from: 0, to: samples.count, by: size).map { i -> Double in
                let s = samples[i..<min(i + size, samples.count)]
                return 10 * log10(Double(s.reduce(0) { $0 + $1 * $1 }) / Double(s.count) + 1e-9)
            }
            let top = db.max() ?? 0
            let level = db.map { (max(0, 1 + ($0 - top) / 38) * 100).rounded() / 100 }   // 38 dB below the loudest is silence
            // the delegate speaks up a little late: after a silence, a word starts where its sound does
            let at = marks.indices.map { n -> Double in
                let i = min(marks[n].at / size, level.count - 1)
                let before = n == 0 ? 0 : marks[n - 1].at / size + 3   // never back into the word before
                let quiet = (min(i, max(before, i - 8))...i).last { level[$0] < 0.02 }
                return Double(quiet ?? i) * step
            }
            let end = Double(samples.count) / rate
            let words = marks.enumerated().map { i, m in
                Word(text: (text as NSString).substring(with: m.range), from: (at[i] * 100).rounded() / 100,
                     to: ((i + 1 < at.count ? at[i + 1] : end) * 100).rounded() / 100)
            }
            DispatchQueue.main.async { done(Line(text: text, seconds: (end * 100).rounded() / 100, level: level, words: words)) }
            return
        }
        if let f = b.floatChannelData?[0] { samples += UnsafeBufferPointer(start: f, count: n) }
        else if let i = b.int16ChannelData?[0] { samples += UnsafeBufferPointer(start: i, count: n).map { Float($0) / 32768 } }
    })
}

let synth = AVSpeechSynthesizer()
synth.delegate = words
var lines: [Line] = []
func next() {
    guard lines.count < sentences.count else {
        let e = JSONEncoder()
        e.outputFormatting = [.withoutEscapingSlashes]
        print("[\n  " + lines.map { String(data: try! e.encode($0), encoding: .utf8)! }.joined(separator: ",\n  ") + "\n]")
        exit(0)
    }
    measure(sentences[lines.count], synth) { lines.append($0); next() }
}
next()
RunLoop.main.run(until: Date() + 30)
exit(1)
