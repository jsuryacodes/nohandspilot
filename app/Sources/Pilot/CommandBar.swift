// The command bar (⌃⌥P): the same tongue, in the same place, as a sentence you type or dictate into. It shows what
// Return would do on every keystroke. Pasted or dictated text runs by itself.
import AppKit
import PilotBrain
import SwiftUI

final class CommandBar: NSObject, NSTextFieldDelegate {
    static let shared = CommandBar()
    weak var pilot: Pilot?

    final class Model: ObservableObject {
        enum Preview: Equatable { case empty(ideas: [String]), does([[Hand]]), says(String) }
        @Published var preview = Preview.empty(ideas: [])
        @Published var shown = false
        @Published var inset: CGFloat = 32
    }
    let model = Model()
    static let type: CGFloat = 38, width: CGFloat = 780

    private final class Panel: NSPanel {
        override var canBecomeKey: Bool { true }
        override func cancelOperation(_ sender: Any?) { CommandBar.shared.close() }
    }
    // Non-activating, so it can take the keyboard even when macOS won't let Pilot come forward (it can refuse, and a plain
    // panel then stays hidden). When Pilot does come forward, as it nearly always does, nothing is different.
    private let panel = Panel(contentRect: NSRect(x: 0, y: 0, width: 880, height: 300), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    let field = NSTextField()
    private var previousApp: NSRunningApplication?
    private var lastLength = 0
    private var autoSubmit: DispatchWorkItem?
    private var said: [String] = [], recalled = 0   // earlier commands, newest last, and how far back Up has gone

    override init() {
        super.init()
        panel.level = .statusBar
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.animationBehavior = .none
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        NotificationCenter.default.addObserver(forName: NSWindow.didResignKeyNotification, object: panel, queue: .main) { [weak self] _ in
            if self?.model.shown == true { self?.putAway(handBack: false) }   // you clicked somewhere else: focus is already there
        }
        Self.style(field)
        field.delegate = self
        field.target = self
        field.action = #selector(submit)
        panel.contentView = NSHostingView(rootView: BarView(model: model, field: field) { [weak self] idea in self?.run(idea) })
    }

    static func style(_ field: NSTextField) {
        field.font = Voice.loud(type)
        field.textColor = .throat
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.maximumNumberOfLines = 1   // not usesSingleLineMode: it draws this typeface 25 points too high
        field.lineBreakMode = .byClipping
        field.cell?.isScrollable = true
        field.placeholderAttributedString = NSAttributedString(string: "Say or type a command", attributes: [
            .font: Voice.loud(type), .foregroundColor: NSColor.throat.withAlphaComponent(0.7), .kern: Voice.tracking(type)])
        field.setAccessibilityLabel("Command for Pilot")
    }

    func toggle() { panel.isVisible ? close() : show() }

    func show() {
        let front = NSWorkspace.shared.frontmostApplication
        previousApp = front?.processIdentifier == getpid() ? previousApp : front
        field.stringValue = ""
        lastLength = 0
        recalled = 0
        ReadbackPanel.hide()
        if let screen = NSScreen.main {
            model.inset = ReadbackPanel.inset(screen)
            panel.setFrameOrigin(NSPoint(x: screen.frame.midX - panel.frame.width / 2, y: screen.frame.maxY - panel.frame.height))
        }
        preview()
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        panel.makeFirstResponder(field)
        (field.currentEditor() as? NSTextView)?.insertionPointColor = .throat
        withAnimation(NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? nil : .drop) { model.shown = true }
    }

    func close() { putAway(handBack: true) }

    private func putAway(handBack: Bool) {
        autoSubmit?.cancel()
        model.shown = false
        panel.orderOut(nil)
        if handBack { previousApp?.activate() }
    }

    private func run(_ text: String) {
        field.stringValue = text
        submit()
    }

    @objc private func submit() {
        let text = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        close()
        guard !text.isEmpty else { return }
        if said.last != text { said.append(text) }
        pilot?.handle(text, source: "bar", frontApp: appName(previousApp), waitForFocusFrom: true)
    }

    // Typing adds one character at a time; Wispr pastes the whole phrase at once. Run those automatically.
    func controlTextDidChange(_ obj: Notification) {
        let length = field.stringValue.count
        defer { lastLength = length }
        autoSubmit?.cancel()
        preview()
        guard length - lastLength >= 4 else { return }
        let work = DispatchWorkItem { [weak self] in self?.submit() }
        autoSubmit = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: work)
    }

    /// Up and Down go through what you ran before.
    func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        let step = selector == #selector(NSResponder.moveUp(_:)) ? 1 : selector == #selector(NSResponder.moveDown(_:)) ? -1 : 0
        guard step != 0, !said.isEmpty else { return false }
        recalled = min(said.count, max(0, recalled + step))
        field.stringValue = recalled == 0 ? "" : said[said.count - recalled]
        lastLength = field.stringValue.count
        textView.setSelectedRange(NSRange(location: (field.stringValue as NSString).length, length: 0))
        preview()
        return true
    }

    /// What Return would do. Never reads other apps' menus: that waits for Return.
    private func preview() {
        let text = field.stringValue, app = appName(previousApp)
        let size = Self.size(for: text)
        if field.font?.pointSize != size { field.font = Voice.loud(size) }
        guard let pilot, let brain = pilot.brain else { return }
        model.preview = Self.preview(text, app: app, brain: brain, ideas: pilot.ideas(for: app))
    }

    /// Smaller once the sentence is wider than the field. (Typed text has no tracking, so this measures without it.)
    static func size(for text: String) -> CGFloat {
        (text as NSString).size(withAttributes: [.font: Voice.loud(type)]).width < width - 80 ? type : 27
    }

    static func preview(_ text: String, app: String?, brain: Brain, ideas: [String]) -> Model.Preview {
        guard text.contains(where: { $0.isLetter || $0.isNumber }) else { return .empty(ideas: ideas) }
        switch brain.plan(text, frontmostApp: app, requireTrigger: false, menus: false) {
        case .run(let steps): return .does(steps.map(\.hands))
        case .teach(let phrase, let commands): return .says("Teaches “\(phrase ?? "what you said last")”: " + commands.joined(separator: ", "))
        case .forget(let phrase): return .says("Forgets “\(phrase)”")
        case .unmatched(let segment, _): return .says("“\(segment)” isn’t a command yet. Return also looks in " + (app.map { "\($0)’s menus" } ?? "the menus"))
        case .notForPilot: return .empty(ideas: ideas)
        }
    }
}

struct BarView: View {
    @ObservedObject var model: CommandBar.Model
    let field: NSTextField
    let run: (String) -> Void
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        ZStack(alignment: .top) {
            Color.clear
            VStack(alignment: .leading, spacing: 8) {
                FieldHost(field: field).frame(height: 50)
                HStack(spacing: 8) { below }.frame(height: 32)
            }
            .foregroundColor(.throat)
            .frame(width: CommandBar.width - 72, alignment: .leading)
            .padding(.horizontal, 36).padding(.top, model.inset + 6).padding(.bottom, 24)
            .background { TongueGround(color: .tongue, radius: 40, outlined: contrast == .increased) }
            .offset(y: model.shown ? 0 : -260)   // moved, never removed: the field has to be there to take the keyboard
        }
        .ignoresSafeArea()
    }

    @ViewBuilder private var below: some View {
        switch model.preview {
        case .empty(let ideas):
            Text("Try").talk(16, 560)
            ForEach(ideas, id: \.self) { idea in
                Button(idea) { run(idea) }.buttonStyle(TongueButton(solid: false, ink: .throat, size: 14))
            }
        case .does(let steps):
            ForEach(steps.indices, id: \.self) { i in
                if i > 0 { Rectangle().fill(Color.throat.opacity(0.35)).frame(width: 1.5, height: 18).padding(.horizontal, 3) }
                HandsView(hands: steps[i], height: 25)
            }
            Spacer(minLength: 12)
            Text("Return runs it").talk(15, 560).fixedSize()
        case .says(let text): Text(text).talk(16, 560).lineLimit(1).truncationMode(.middle)
        }
    }
}

/// The real text field, so typing, dictation and input methods behave as they do everywhere.
private struct FieldHost: NSViewRepresentable {
    let field: NSTextField
    func makeNSView(context: Context) -> NSTextField { field }
    func updateNSView(_ view: NSTextField, context: Context) {}
}
