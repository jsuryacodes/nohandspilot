// What the tongue shows in each state. docs/design/system.md has the table.
import PilotBrain
import SwiftUI

struct ReadbackView: View {
    @ObservedObject var model: ReadbackModel

    var body: some View {
        ZStack(alignment: .top) {
            Color.clear
            if model.shown {
                TongueBody(model: model)
                    .transition(.move(edge: .top))
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)   // results are announced instead (ReadbackPanel.announce)
    }
}

/// The tongue and what's on it.
struct TongueBody: View {
    @ObservedObject var model: ReadbackModel
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        content
            .foregroundColor(.throat)
            .padding(.top, model.inset)
            .background { TongueGround(color: ground, radius: isSmall ? 22 : 40, outlined: contrast == .increased) }
            .animation(.drop, value: ground)
            .fixedSize(horizontal: true, vertical: true)
    }

    /// One command that worked stays small: you say "scroll down" a lot. So does everything, if you chose Small.
    private var isSmall: Bool {
        switch model.phase {
        case .note: return true
        case .listening(let dictating): return dictating || model.small
        case .writing: return model.small
        case .sentence: return model.small || model.sentence.map(Self.fitsOneLine) == true
        }
    }

    static func fitsOneLine(_ s: Sentence) -> Bool {
        guard s.says.count == 1, !s.asks else { return false }
        if case .failed = s.outcome { return false }
        return s.words.count <= 60
    }

    private var ground: Color {
        switch model.phase {
        case .note(_, let needsYou): return needsYou ? .gold : .mint
        case .sentence: return model.sentence?.isDone == true ? .mint : model.sentence?.needsYou == true ? .gold : .tongue
        default: return .tongue
        }
    }

    @ViewBuilder private var content: some View {
        switch model.phase {
        case .listening(let dictating): Listening(model: model, dictating: dictating, small: isSmall)
        case .writing: Listening(model: model, dictating: false, small: isSmall, writing: true)
        case .note(let text, let needsYou): Note(text: text, needsYou: needsYou, width: min(800, model.maxWidth - 90))
        case .sentence:
            if let s = model.sentence {
                if isSmall { OneLine(sentence: s, width: model.maxWidth - 48) } else { FullSentence(sentence: s, width: model.maxWidth - 48) }
            }
        }
    }
}

/// The hanging shape. It reaches above the screen's edge, so its top is never seen while it moves.
struct TongueGround: View {
    var color: Color
    var radius: CGFloat
    var outlined = false

    var body: some View {
        let shape = tongueShape(0, radius)
        shape.fill(color)
            .overlay { if outlined { shape.strokeBorder(Color.throat, lineWidth: 2) } }
            .padding(.top, -40)
            .shadow(color: .throat.opacity(0.30), radius: 20, y: 8)
            .shadow(color: .throat.opacity(0.18), radius: 2, y: 1)
    }
}

// MARK: listening and writing

private struct Listening: View {
    let model: ReadbackModel
    let dictating: Bool
    let small: Bool
    var writing = false

    var body: some View {
        if small {
            HStack(spacing: 14) {
                Text(label).loud(17)
                line.frame(width: 200, height: 24)
            }
            .padding(.horizontal, 24).padding(.top, 8).padding(.bottom, 14)
        } else {
            VStack(alignment: .leading, spacing: 10) {
                line.frame(width: 600, height: 72)
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(label).loud(24)
                    if !writing, !model.ideas.isEmpty {
                        Text("Try " + model.ideas.map { "“\($0)”" }.joined(separator: ", ")).talk(15, 480).lineLimit(1)
                    }
                }
            }
            .frame(width: 600, alignment: .leading)
            .padding(.horizontal, 40).padding(.top, 14).padding(.bottom, 26)
        }
    }

    private var label: String { dictating ? "Wispr Flow is typing for you" : writing ? "Wispr Flow is writing it down" : "Listening" }

    /// Follows the microphone while you talk, then holds still.
    private var line: some View {
        TimelineView(.animation(minimumInterval: 1 / 60, paused: writing)) { _ in
            ZStack {
                Capsule().frame(height: 3).opacity(0.22)   // where your voice will go
                VoiceLine(levels: small ? model.levels().suffix(84) : model.levels()).fill()
            }
        }
    }
}

// MARK: a sentence

/// The whole sentence: each part a block that fills as Pilot does it, with what its hands do underneath.
struct FullSentence: View {
    let sentence: Sentence
    let width: CGFloat

    var body: some View {
        let size = Self.fit(sentence, width)
        VStack(alignment: .leading, spacing: 10) {
            UpTo(width: width) {
                Flow(gap: 8, rowGap: 8) {
                    ForEach(sentence.parts.indices, id: \.self) { i in
                        PartBlock(sentence: sentence, index: i, size: size)
                    }
                }
            }
            UpTo(width: min(760, width - 36)) {
                if sentence.asks { Text(sentence.ask.say).loud(22) } else { Text(sentence.status.isEmpty ? " " : sentence.status).talk(17, 580) }
            }
            .padding(.horizontal, PartBlock.sides)
        }
        .padding(.horizontal, 24).padding(.top, 10).padding(.bottom, 24)
    }

    /// The biggest type that keeps the sentence on one row; failing that, on two, then as many as it takes.
    static func fit(_ s: Sentence, _ width: CGFloat) -> CGFloat {
        for (size, most) in [(46, 1), (42, 1), (38, 1), (34, 1), (38, 2), (34, 2), (28, 2), (24, 3), (20, 5)] as [(CGFloat, Int)] where rows(s, size, width) <= most { return size }
        return 17
    }

    /// How many rows of text the sentence takes at a size.
    static func rows(_ s: Sentence, _ size: CGFloat, _ width: CGFloat) -> Int {
        var rows = 1, x: CGFloat = 0
        for (i, part) in s.parts.enumerated() {
            let inner = width - PartBlock.sides * 2
            var w: CGFloat = 0, lines = 1
            for word in part.words {
                let ww = Voice.width(word.text, s.isLoud(word, in: i) ? Voice.loud(size) : Voice.quiet(size))
                if w > 0, w + size * PartBlock.space + ww > inner { lines += 1; w = ww } else { w += (w > 0 ? size * PartBlock.space : 0) + ww }
            }
            let block = (lines > 1 ? inner : w) + PartBlock.sides * 2
            if x > 0, x + 8 + block > width { rows += 1; x = block } else { x += (x > 0 ? 8 : 0) + block }
            rows += lines - 1
        }
        return rows
    }
}

/// One part of the sentence.
struct PartBlock: View {
    static let sides: CGFloat = 18, space: CGFloat = 0.23   // the padding, and a word space in ems
    let sentence: Sentence
    let index: Int
    let size: CGFloat
    @Environment(\.accessibilityReduceMotion) private var still

    private var part: Readback.Part { sentence.parts[index] }

    var body: some View {
        let state = sentence.state(of: index)
        let shape = tongueShape(size * 0.3, size * 0.72)
        VStack(alignment: .leading, spacing: 8) {
            Flow(gap: size * Self.space, rowGap: 0) {
                ForEach(part.words.indices, id: \.self) { i in
                    RisingWord(text: part.words[i].text, loud: sentence.isLoud(part.words[i], in: index), size: size, order: i + index * 2, wavy: state == .missed)
                }
            }
            tier(state)
        }
        .foregroundColor(state.isInsideOut ? .gold : .throat)
        .padding(.horizontal, Self.sides).padding(.top, 6).padding(.bottom, 12)
        .frame(maxHeight: .infinity, alignment: .top)
        .background {
            ZStack(alignment: .leading) {
                Rectangle().fill(state.isInsideOut ? Color.throat : state == .notRun ? .clear : .tongueLight)
                GeometryReader { g in
                    Rectangle().fill(Color.mint).frame(width: g.size.width * Self.fill(state))
                        .animation(still ? nil : fillAnimation(state), value: Self.fill(state))
                }
            }
            .clipShape(shape)
            .animation(still ? nil : .drop, value: state)
        }
    }

    /// Doing fills most of the block; the rest comes when it's really done.
    static func fill(_ state: Sentence.PartState) -> CGFloat {
        switch state {
        case .done: return 1
        case .doing(let had): return max(0.12, CGFloat(had)) + (1 - max(0.12, CGFloat(had))) * 0.55
        default: return 0
        }
    }
    private func fillAnimation(_ state: Sentence.PartState) -> Animation {
        if case .doing = state { return .easeOut(duration: 0.9) }
        return .timingCurve(0.2, 0.8, 0.2, 1, duration: 0.28)
    }

    /// Under the words: what the hands do, or did, or why they didn't.
    @ViewBuilder private func tier(_ state: Sentence.PartState) -> some View {
        HStack(spacing: 7) {
            switch state {
            case .missed: Text("Didn’t catch this").talk(16, 620)
            case .failed: Text("Couldn’t do this").talk(16, 620)
            case .notRun: EmptyView()
            default:
                if state == .done { Tick.mark(15).padding(.trailing, 1) }
                if state == .done, let step = part.steps.last(where: { sentence.notes[$0] != nil }), let note = sentence.notes[step] {
                    Text(sentence.asks && step == sentence.says.count - 1 ? sentence.ask.found : note).talk(16, 580).lineLimit(1).truncationMode(.middle)
                } else {
                    ForEach(part.steps, id: \.self) { step in HandsView(hands: sentence.hands[step], pressed: sentence.current == step) }
                }
            }
        }
        .frame(height: 28)
        .fixedSize(horizontal: true, vertical: false)
    }
}

extension Sentence.PartState {
    /// The part it stopped at: gold words on the ink, instead of ink on gold.
    var isInsideOut: Bool { self == .missed || self == .failed }
}

/// A word, rising out of the voice line. Loud if Pilot used it; if not, it arrives loud too and goes thin.
struct RisingWord: View {
    let text: String
    let loud: Bool
    let size: CGFloat
    var order = 0
    var wavy = false
    @State private var risen = false
    @State private var settled = false
    @Environment(\.accessibilityReduceMotion) private var still
    @Environment(\.drawnStill) private var drawn

    var body: some View {
        let done = still || drawn
        let width = Voice.width(text, loud ? Voice.loud(size) : Voice.quiet(size))
        let thin = !loud && (settled || done)
        Text(text)
            .modifier(WordWeight(size: size, weight: thin ? (size < 40 ? 350 : 200) : 900, open: thin ? 0 : 100))
            .fixedSize()
            .frame(width: ceil(width), height: size * 1.12)
            .scaleEffect(x: 1, y: risen || done ? 1 : 0.06, anchor: .bottom)
            .opacity(risen || done ? 1 : 0.6)
            .overlay(alignment: .bottom) { if wavy { Wave().stroke(style: StrokeStyle(lineWidth: max(2, size * 0.065), lineCap: .round)).frame(height: size * 0.09).offset(y: size * 0.08) } }
            .onAppear {
                withAnimation(.drop.delay(Double(order) * 0.03)) { risen = true }
                withAnimation(.easeOut(duration: 0.26).delay(Double(order) * 0.03 + 0.2)) { settled = true }
            }
    }
}

/// A big line of type, set as tight as the sentences on screen. A word starting with ~ is quiet: it isn't said to Pilot.
struct Headline: View {
    let text: String
    let size: CGFloat
    init(_ text: String, _ size: CGFloat) { (self.text, self.size) = (text, size) }

    var body: some View {
        VStack(alignment: .leading, spacing: -size * 0.24) {
            ForEach(Array(text.split(separator: "\n").enumerated()), id: \.offset) { _, line in
                Flow(gap: size * 0.22, rowGap: -size * 0.24) {
                    ForEach(Array(line.split(separator: " ").enumerated()), id: \.offset) { _, word in
                        word.hasPrefix("~") ? Text(word.dropFirst()).quiet(size) : Text(word).loud(size)
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text.replacingOccurrences(of: "~", with: "").replacingOccurrences(of: "\n", with: " "))
        .accessibilityAddTraits(.isHeader)
    }
}

extension Sentence {
    /// The sentence as running text, in the same two weights.
    func text(_ size: CGFloat) -> Text {
        parts.enumerated().reduce(Text("")) { out, p in
            p.element.words.enumerated().reduce(p.offset == 0 ? out : out + Text(", ").loud(size)) { line, w in
                line + Text(w.offset == 0 ? "" : " ").loud(size) + (w.element.used ? Text(w.element.text).loud(size) : Text(w.element.text).quiet(size))
            }
        }
    }
}

/// Commissioner's weight and opening, animated.
private struct WordWeight: ViewModifier, Animatable {
    let size: CGFloat
    var weight: CGFloat
    var open: CGFloat
    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(weight, open) }
        set { (weight, open) = (newValue.first, newValue.second) }
    }
    func body(content: Content) -> some View {
        content.font(Font(Voice.font(size, weight.rounded(), open: open.rounded()) as CTFont)).tracking(Voice.tracking(size))
    }
}

/// The wavy underline of a missed part.
struct Wave: Shape {
    func path(in r: CGRect) -> Path {
        let half = r.height * 1.5, n = max(1, Int((r.width / half).rounded()))
        let step = r.width / CGFloat(n)
        return Path { p in
            p.move(to: CGPoint(x: r.minX, y: r.midY))
            for i in 0..<n {
                let x = r.minX + CGFloat(i) * step
                p.addQuadCurve(to: CGPoint(x: x + step, y: r.midY), control: CGPoint(x: x + step / 2, y: r.midY + (i % 2 == 0 ? r.height : -r.height)))
            }
        }
    }
}

/// What a step does: keys to press, an app coming forward, text being typed.
struct HandsView: View {
    let hands: [Hand]
    var pressed = false
    var height: CGFloat = 26

    var body: some View {
        HStack(spacing: 5) {
            ForEach(hands.indices, id: \.self) { i in
                switch hands[i] {
                case .app(let name):
                    text(name).tinted(pressed ? .mint : nil)
                        .padding(.horizontal, pressed ? 7 : 0).frame(height: height)
                        .background { if pressed { tongueShape(height * 0.24, height * 0.32).fill(Color.throat) } }
                case .types(let t): text("types “\(t.count > 34 ? t.prefix(32) + "…" : t[...])”")
                case .does(let d): text(d.count > 60 ? d.prefix(58) + "…" : d)
                case .keys(let keys, let times):
                    HStack(spacing: 3) { ForEach(keys.indices, id: \.self) { Keycap(key: keys[$0], pressed: pressed, height: height) } }
                    if times > 1 { text("× \(times)") }
                }
            }
        }
        .animation(.easeOut(duration: 0.09), value: pressed)
    }
    private func text(_ s: some StringProtocol) -> some View { Text(s).talk(height * 0.62, 580).lineLimit(1).fixedSize() }
}

/// One line: a single command that worked, or everything when Settings says Small.
struct OneLine: View {
    let sentence: Sentence
    let width: CGFloat
    private let size: CGFloat = 21

    var body: some View {
        let bad = !(sentence.isDone || sentence.current != nil || sentence.outcome == .doing(step: -1))
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                if sentence.isDone { Tick.mark(17) }
                HStack(spacing: 6) {
                    ForEach(sentence.parts.indices, id: \.self) { i in words(i) }
                }
                if sentence.parts.count == 1, !bad { detail }
            }
            if bad { UpTo(width: min(620, width)) { Text(sentence.status).talk(15, 580) } }
        }
        .padding(.horizontal, 24).padding(.top, 7).padding(.bottom, 13)
    }

    private func words(_ i: Int) -> some View {
        let state = sentence.state(of: i), several = state != .notRun && (sentence.parts.count > 1 || state.isInsideOut)
        return HStack(spacing: size * PartBlock.space) {
            ForEach(sentence.parts[i].words.indices, id: \.self) { w in
                let word = sentence.parts[i].words[w]
                (sentence.isLoud(word, in: i) ? Text(word.text).loud(size) : Text(word.text).quiet(size)).lineLimit(1).fixedSize()
                    .overlay(alignment: .bottom) { if state == .missed { Wave().stroke(style: StrokeStyle(lineWidth: 1.75, lineCap: .round)).frame(height: 2).offset(y: 1) } }
            }
        }
        .foregroundColor(state.isInsideOut ? .gold : .throat)
        .padding(.horizontal, several ? 10 : 2).padding(.top, several ? 1 : 0).padding(.bottom, several ? 4 : 0)
        .background { if several { tongueShape(6, 14).fill(state.isInsideOut ? Color.throat : state == .waiting ? .tongueLight : .mint) } }
    }

    @ViewBuilder private var detail: some View {
        if let note = sentence.notes[0], sentence.isDone { UpTo(width: 420) { Text(note).talk(15, 580).lineLimit(1).truncationMode(.middle) } } else if let hands = sentence.hands.first {
            HandsView(hands: hands.filter(addsSomething), pressed: sentence.current == 0, height: 24)
        }
    }
    /// Not "scroll down: scrolls down".
    private func addsSomething(_ h: Hand) -> Bool {
        switch h {
        case .keys, .types: return true
        case .app(let name): return !sentence.words.lowercased().contains(name.lowercased())
        case .does(let what): return what.hasPrefix("opens ")
        }
    }
}

/// A message that isn't a command's own result.
private struct Note: View {
    let text: String
    let needsYou: Bool
    let width: CGFloat

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            if needsYou { Text("!").loud(24) } else { Tick.mark(17) }
            UpTo(width: width) { Text(text).talk(17, 600).multilineTextAlignment(.leading) }
        }
        .padding(.horizontal, 26).padding(.top, 9).padding(.bottom, 15)
    }
}

// MARK: drawing without motion

private struct DrawnStill: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    /// `--render` draws every state as it ends up.
    var drawnStill: Bool {
        get { self[DrawnStill.self] }
        set { self[DrawnStill.self] = newValue }
    }
}
