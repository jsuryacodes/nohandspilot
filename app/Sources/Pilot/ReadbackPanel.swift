// The readback on screen: hangs from the top edge of the screen you're working on, out of the notch where there is one.
// It never takes focus or clicks. The static calls can come from any thread and return at once, so showing what Pilot
// does never holds up doing it. They're also the only way in, so the panel is only ever made and touched on the main thread.
import AppKit
import SwiftUI

final class ReadbackModel: ObservableObject {
    enum Phase: Equatable {
        case listening(dictating: Bool)   // Wispr's microphone is on: talk
        case writing                      // you went quiet; Wispr Flow is transcribing
        case sentence
        case note(String, needsYou: Bool)
    }
    @Published var phase = Phase.writing
    @Published var shown = false
    @Published var sentence: Sentence?
    /// The last command that finished, for the menu and the first-run window.
    @Published var last: Sentence?
    /// Three things to say in the app that's in front, while listening.
    @Published var ideas: [String] = []
    /// Settings: everything on one line.
    @Published var small = Log.prefs.bool(forKey: "smallReadback") { didSet { Log.prefs.set(small, forKey: "smallReadback") } }
    /// Where the voice line's levels come from (the microphone; fixed ones when rendering).
    var levels: () -> [Float] = { WakeWord.shared.levels }
    /// The menu bar's height: what you read starts below it, and below the notch.
    @Published var inset: CGFloat = 32
    @Published var maxWidth: CGFloat = 1180
}

final class ReadbackPanel {
    private static let shared = ReadbackPanel()
    static var model: ReadbackModel { shared.state }   // main thread
    private let state = ReadbackModel()
    private let panel: NSPanel
    private var hideWork: DispatchWorkItem?
    static let height: CGFloat = 560   // room to grow; the empty part is clear and lets clicks through

    private init() {
        panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 1280, height: Self.height), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.level = .statusBar
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false   // drawn by the view, so it follows the shape while it moves
        panel.ignoresMouseEvents = true
        panel.animationBehavior = .none   // it rolls out by itself; without this macOS also zooms it
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.contentView = NSHostingView(rootView: ReadbackView(model: state))
    }

    /// Draws once off screen at launch, so the first command doesn't pay for loading the typeface and the views.
    static func warmUp() { shared.place(); shared.panel.contentView?.layoutSubtreeIfNeeded() }

    // MARK: what it shows

    /// Wispr's microphone is on: say it now.
    static func listening(dictating: Bool, ideas: [String]) {
        onMain {
            model.ideas = ideas
            shared.present(.listening(dictating: dictating), for: dictating ? 125 : 20)   // it ends long before; this is only a stop
        }
    }

    /// You went quiet: Wispr Flow is writing down what you said.
    static func writing() { onMain { if model.shown { shared.present(.writing, for: 3.5) } } }

    /// `inPlace`: the command bar just showed the same words in the same spot, so nothing rolls out.
    static func show(_ s: Sentence, inPlace: Bool = false) {
        onMain {
            model.sentence = s
            if s.needsYou { shared.ended(s) }
            shared.present(.sentence, for: s.needsYou ? 5 : 30, inPlace: inPlace)   // `finish` sets the real time
        }
    }

    /// How far sentence `id` is. Ignored once another one is on screen.
    static func doing(_ step: Int, _ id: UUID) { change(id) { $0.outcome = .doing(step: step) } }
    static func did(_ step: Int, note: String, _ id: UUID) { change(id) { $0.notes[step] = note } }
    private static func change(_ id: UUID, _ edit: @escaping (inout Sentence) -> Void) {
        onMain { if model.sentence?.id == id { edit(&model.sentence!) } }
    }

    static func finish(_ outcome: Sentence.Outcome, _ id: UUID) {
        onMain {
            guard var s = model.sentence, s.id == id else { return }
            s.outcome = outcome
            s.asks = NumberOverlay.shared.isShown && s.notes[s.says.count - 1] != nil
            model.sentence = s
            shared.ended(s)
            shared.hide(after: s.needsYou ? 4.5 : s.asks ? 4 : s.says.count > 1 ? 2.2 : 1.4)
        }
    }

    /// Settings' "Show me": looks like a result, but nothing ran, so it isn't the last command.
    static func sampleDone(_ id: UUID) { change(id) { $0.outcome = .done(seconds: 0.6) }; onMain { shared.hide(after: 1.8) } }

    /// Anything that isn't a command's own result. Gold when it needs you, mint when it worked.
    static func note(_ text: String, needsYou: Bool, seconds: Double = 2.5) {
        onMain {
            announce(text)
            shared.present(.note(text, needsYou: needsYou), for: seconds)
        }
    }

    static func hide() { onMain { shared.hide(after: 0) } }

    // MARK: showing and hiding (main thread)

    private func present(_ phase: ReadbackModel.Phase, for seconds: Double, inPlace: Bool = false) {
        place()
        panel.orderFrontRegardless()
        withAnimation(inPlace || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? nil : .drop) {
            state.phase = phase
            state.shown = true
        }
        hide(after: seconds)
    }

    /// The screen with keyboard focus, along its top edge.
    private func place() {
        guard let screen = NSScreen.main else { return }
        let f = screen.frame
        let frame = NSRect(x: f.minX, y: f.maxY - Self.height, width: f.width, height: Self.height)
        if panel.frame != frame { panel.setFrame(frame, display: false) }
        let inset = Self.inset(screen)
        if state.inset != inset { state.inset = inset }
        let width = Self.width(screen)
        if state.maxWidth != width { state.maxWidth = width }
    }

    static func inset(_ screen: NSScreen) -> CGFloat { max(screen.safeAreaInsets.top, NSStatusBar.system.thickness) }
    static func width(_ screen: NSScreen) -> CGFloat { min(1180, screen.frame.width - 64) }

    private func hide(after seconds: Double) {
        hideWork?.cancel()
        let work = DispatchWorkItem { [self] in
            withAnimation(NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? nil : .easeIn(duration: 0.2)) { state.shown = false }
            let gone = DispatchWorkItem { [self] in if !state.shown { panel.orderOut(nil) } }
            hideWork = gone
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: gone)
        }
        hideWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: work)
    }

    private func ended(_ s: Sentence) {
        state.last = s
        Self.announce(s.spoken)
    }

    /// VoiceOver reads results out; the picture itself is hidden from it.
    private static func announce(_ text: String) {
        NSAccessibility.post(element: NSApp as Any, notification: .announcementRequested,
                             userInfo: [.announcement: text, .priority: NSAccessibilityPriorityLevel.high.rawValue])
    }
}

/// At once on the main thread, else as soon as it's free.
func onMain(_ work: @escaping () -> Void) { Thread.isMainThread ? work() : DispatchQueue.main.async(execute: work) }

extension Animation {
    /// The tongue rolling out: cubic-bezier(0.2, 0.8, 0.2, 1).
    static let drop = Animation.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.26)
}
