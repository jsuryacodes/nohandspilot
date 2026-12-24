// `Pilot --render <folder>`: a picture of every screen in every state, light and dark, at 2x. For the README and for
// reviewing the design. Nothing runs, and your logs and settings aren't touched.
import AppKit
import PilotBrain
import SwiftUI

enum Render {
    static func all(to folder: URL) -> Never {
        let scratch = FileManager.default.temporaryDirectory.appendingPathComponent("pilot-render")
        try? FileManager.default.removeItem(at: scratch)
        setenv("PILOT_DATA_DIR", scratch.path, 1)   // before anything reads Log
        Log.prefs.removePersistentDomain(forName: "dev.jsurya.pilot.isolated")
        try! FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let pilot = Pilot()
        try? JSONEncoder().encode(["focus time": ["full screen", "mute"], "good night": ["pause", "lock screen"]]).write(to: pilot.learnedURL)
        if let problem = pilot.reloadIfChanged() { fatalError(problem) }
        let brain = pilot.brain!

        func sentence(_ text: String, app: String = "Finder", _ outcome: Sentence.Outcome? = nil, notes: [Int: String] = [:], asks: Bool = false) -> Sentence {
            let plan = brain.plan(text, frontmostApp: app, requireTrigger: false, menus: false)
            var steps: [Step] = [], missed: String?
            if case .run(let s) = plan { steps = s }
            if case .unmatched(_, let s) = plan { missed = s }
            var s = Sentence(brain.readback(text, plan), steps)
            s.outcome = outcome ?? .missed(suggestion: missed)
            s.notes = notes
            s.asks = asks
            return s
        }
        let chain = "can you open Chrome, new tab, and search for Docker networking"

        // the tongue
        func tongue(_ name: String, _ phase: ReadbackModel.Phase, _ s: Sentence? = nil, small: Bool = false, width: CGFloat = 1512, levels: [Float] = voice) {
            let model = ReadbackModel()
            model.phase = phase
            model.sentence = s
            model.small = small
            model.shown = true
            model.inset = 32
            model.maxWidth = min(1180, width - 64)
            model.levels = { levels }
            model.ideas = pilot.ideas(for: "Google Chrome")
            shot(folder, "tongue-" + name, NSSize(width: width, height: 330)) { Desk(width: width) { ReadbackView(model: model) } }
        }
        tongue("1-listening", .listening(dictating: false))
        tongue("1-listening-start", .listening(dictating: false), levels: [])
        tongue("2-writing", .writing)
        tongue("3-heard", .sentence, sentence(chain, .doing(step: -1)))
        tongue("4-doing", .sentence, sentence(chain, .doing(step: 2)))
        tongue("5-done", .sentence, sentence(chain, .done(seconds: 1.4)))
        tongue("6-missed", .sentence, sentence("open Chrome, blorp the thing, new tab"))
        tongue("6-missed-one", .sentence, sentence("make me a sandwich"))
        tongue("7-failed", .sentence, sentence("open Chrome, click on the Checkout button", .failed(step: 1, why: "Couldn’t find “checkout button” on screen. Say “show numbers” to pick it")))
        tongue("8-one-doing", .sentence, sentence("scroll down", .doing(step: 0)))
        tongue("8-one-done", .sentence, sentence("scroll down", .done(seconds: 0.1)))
        tongue("8-one-keys", .sentence, sentence("please open a new tab", app: "Google Chrome", .done(seconds: 0.1)))
        tongue("8-one-note", .sentence, sentence("click Sign in", .done(seconds: 0.2), notes: [0: "Clicked “Sign in to GitHub”"]))
        tongue("9-macro", .sentence, sentence("study mode", .doing(step: 2)))
        tongue("9-asks", .sentence, sentence("show numbers", .done(seconds: 0.3), notes: [0: "42 numbers. Say “click” and a number"], asks: true))
        tongue("9-tie", .sentence, sentence("click Sign in", .done(seconds: 0.3), notes: [0: "2 things called “Sign in”. Say “click 1” or “click 2”"], asks: true))
        tongue("10-long", .sentence, sentence("ask Claude to explain Docker bridge networks to me like I am five, with a small drawing in plain text, and then tell me when I would use a host network instead", .doing(step: 0)))
        tongue("10-long-1280", .sentence, sentence("open Chrome, new tab, search for Docker networking, scroll down, scroll down, go back, new tab, search for bridge networks", .doing(step: 4)), width: 1280)
        tongue("11-note-done", .note("Learned “focus time”: open Notion, mute", needsYou: false))
        tongue("11-note-permission", .note(WakeWord.needsPermission, needsYou: true))
        tongue("11-note-secure", .note(Pilot.secureInput, needsYou: true))
        tongue("11-note-nothing", .note(Pilot.noWispr, needsYou: true))
        tongue("12-dictating", .listening(dictating: true))
        tongue("small-listening", .listening(dictating: false), small: true)
        tongue("small-doing", .sentence, sentence(chain, .doing(step: 2)), small: true)
        tongue("small-done", .sentence, sentence(chain, .done(seconds: 1.4)), small: true)
        tongue("small-missed", .sentence, sentence("open Chrome, blorp the thing, new tab"), small: true)

        // the command bar
        for (name, text) in [("1-empty", ""), ("2-typing", "open chrome, new tab, search for docker"), ("3-not-yet", "open chrome, dupl"), ("4-teaching", "when I say focus time, do full screen, mute"),
                             ("5-long", "ask claude to explain docker bridge networks to me like I am five years old")] {
            let model = CommandBar.Model(), field = NSTextField()
            CommandBar.style(field)
            field.stringValue = text
            if Voice.width(text, Voice.loud(CommandBar.type)) >= CommandBar.width - 70 { field.font = Voice.loud(27) }
            model.preview = CommandBar.preview(text, app: "Google Chrome", brain: brain, ideas: pilot.ideas(for: "Google Chrome"))
            model.shown = true
            shot(folder, "bar-" + name, NSSize(width: 1512, height: 330)) { Desk(width: 1512) { BarView(model: model, field: field) { _ in } } }
        }

        // drawn on other apps
        shot(folder, "numbers", NSSize(width: 900, height: 420)) { NumbersSample() }
        shot(folder, "menu-icons", NSSize(width: 620, height: 200)) { Icons() }

        // the menu's header
        let today = Log.Tally(day: "2026-12-25", said: 17, ran: 14, viaWispr: 12)
        for (name, last) in [("1-new", nil), ("2-done", sentence(chain, .done(seconds: 1.4))), ("3-missed", sentence("open Chrome, blorp the thing"))] as [(String, Sentence?)] {
            shot(folder, "menu-" + name, nil) { MenuHeader(last: last, today: name == "1-new" ? Log.Tally(day: "") : today).background(Color(nsColor: .windowBackgroundColor)) }
        }

        // windows
        let book = PhraseList(pilot, front: nil)
        shot(folder, "phrasebook-1", NSSize(width: 920, height: 660)) { Phrasebook(book: book) }
        shot(folder, "phrasebook-2-app", NSSize(width: 920, height: 660)) { Phrasebook(book: book, place: .app("Google Chrome")) }
        shot(folder, "phrasebook-3-taught", NSSize(width: 920, height: 660)) { Phrasebook(book: book, place: .taught) }
        shot(folder, "phrasebook-4-search", NSSize(width: 920, height: 660)) { Phrasebook(book: book, query: "tab") }
        let good = Health(permissions: [.accessibility: .on, .microphone: .on, .speech: .on, .music: .unknown], wispr: .running, login: true, listening: true)
        let bad = Health(permissions: [.accessibility: .off, .microphone: .off, .speech: .notAsked, .music: .unknown], wispr: .closed, login: false, listening: false)
        let delegate = AppDelegate()
        delegate.pilot.reloadIfChanged()
        let model = ReadbackModel()
        model.small = false
        shot(folder, "settings-1", NSSize(width: 780, height: 1240)) { SettingsView(app: delegate, health: HealthWatch(good), readback: model) }
        shot(folder, "settings-2-problems", NSSize(width: 780, height: 680)) { SettingsView(app: delegate, health: HealthWatch(bad), readback: model) }
        var new = good; new.listening = false; new.login = false
        var none = bad; none.wispr = .missing
        for (name, guide) in [("1-accessibility", Guide(at: .accessibility, bad)), ("1-accessibility-on", Guide(at: .accessibility, new)), ("2-dictionary", Guide(at: .dictionary, new)), ("2-no-wispr", Guide(at: .dictionary, none)),
                              ("3-say", Guide(at: .say, new)), ("3-say-done", Guide(at: .say, new, heard: sentence("open Finder", .done(seconds: 0.3)))), ("3-say-missed", Guide(at: .say, new, heard: sentence("open Fender guitar"))),
                              ("4-hands-free", Guide(at: .handsFree, new)), ("4-hands-free-on", Guide(at: .handsFree, good)), ("5-done", Guide(at: .done, new))] {
            shot(folder, "setup-" + name, NSSize(width: 860, height: 580)) { Onboarding(guide: guide) }
        }
        print("Wrote \((try? FileManager.default.contentsOfDirectory(atPath: folder.path).count) ?? 0) pictures to \(folder.path)")
        exit(0)
    }

    /// In a real window off the screen, so AppKit's own controls draw too.
    private static func shot(_ folder: URL, _ name: String, _ size: NSSize?, @ViewBuilder _ view: () -> some View) {
        for (mode, appearance) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
            let host = NSHostingView(rootView: view().environment(\.drawnStill, true).transaction { $0.animation = nil })
            if size != nil { host.sizingOptions = [] }
            let window = NSWindow(contentRect: NSRect(origin: NSPoint(x: -9000, y: -9000), size: size ?? host.fittingSize), styleMask: [.borderless], backing: .buffered, defer: false)
            window.appearance = NSAppearance(named: appearance)
            window.contentView = host
            window.orderBack(nil)
            RunLoop.main.run(until: Date() + 0.03)
            host.layoutSubtreeIfNeeded()
            let b = host.bounds
            let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(b.width * 2), pixelsHigh: Int(b.height * 2), bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
            rep.size = b.size
            window.appearance!.performAsCurrentDrawingAppearance { host.cacheDisplay(in: b, to: rep) }
            try! rep.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent("\(name)-\(mode).png"))
            window.orderOut(nil)
        }
    }

    /// Loudness of a real sentence (macOS's own voice, from web/src/voice/lines.json), thinned to the app's pace.
    private static let voice: [Float] = [0.24, 0.42, 0.72, 0.92, 0.93, 0.92, 0.91, 0.9, 0.9, 0.87, 0.8, 0.53, 0.14, 0, 0, 0, 0, 0, 0, 0.43, 0.78, 0.97, 0.93, 0.99, 0.99, 0.98, 0.96, 0.93, 0.88, 0.96, 0.94, 0.95, 0.92, 0.89, 0.71, 0.4, 0.13, 0.31, 0.85, 0.95, 0.95, 0.91, 0.63, 0.44, 0.56, 0.61, 0.75, 0.94, 0.94, 0.93, 0.91, 0.88, 0.87, 0.82, 0.54, 0.35, 0, 0, 0, 0, 0, 0, 0.66, 0.95, 1, 0.97, 0.98, 0.96, 0.78, 0.49, 0.21, 0.54, 0.65, 0.7, 0.94, 0.93, 0.9, 0.89, 0.84, 0.81, 0.72, 0.58, 0.34, 0, 0, 0, 0, 0, 0, 0, 0.7, 0.9, 0.94, 0.97, 0.89, 0.66, 0.77, 0.73, 0.95, 0.93, 0.94, 0.83, 0.59, 0.37, 0.62, 0.73, 0.52, 0.29, 0.46, 0.79, 0.94, 0.8, 0.67, 0.43, 0.94, 0.94, 0.92, 0.94, 0.87, 0.74, 0.39, 0.54, 0.84, 0.95, 0.93, 0.98, 0.99, 0.95, 0.92, 0.91, 0.48, 0.18, 0.55, 0.59, 0.95, 0.93, 0.92, 0.65, 0.38, 0.12, 0.48, 0.92, 0.91, 0.85, 0.86, 0.8, 0.55, 0.27, 0, 0]
}

/// The top of a MacBook's screen, to see the tongue where it hangs.
private struct Desk<Content: View>: View {
    let width: CGFloat
    @ViewBuilder let content: Content
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ZStack(alignment: .top) {
            scheme == .dark ? Color(white: 0.17) : Color(white: 0.86)
            Rectangle().fill(scheme == .dark ? Color(white: 0.11) : Color(white: 0.94)).frame(height: 32)
            HStack(spacing: 20) {
                Text("Google Chrome").font(.system(size: 13, weight: .bold))
                ForEach(["File", "Edit", "View", "History", "Bookmarks", "Window", "Help"], id: \.self) { Text($0).font(.system(size: 13)) }
                Spacer()
                Image(nsImage: StatusMenu.icon(.idle)).renderingMode(.template)
                Text("Fri 25 Dec  09:41").font(.system(size: 13))
            }
            .padding(.horizontal, 18).frame(height: 32)
            content
            UnevenRoundedRectangle(bottomLeadingRadius: 10, bottomTrailingRadius: 10).fill(Color.black).frame(width: 185, height: 32)   // the notch
        }
    }
}

private struct NumbersSample: View {
    var body: some View {
        HStack(spacing: 0) {
            ForEach([Color.white, Color(white: 0.14)], id: \.self) { c in
                ZStack(alignment: .topLeading) {
                    c
                    ForEach(0..<9) { i in
                        RoundedRectangle(cornerRadius: 8).fill(Color.gray.opacity(0.35)).frame(width: 104, height: 44)
                            .offset(x: 30 + CGFloat(i % 3) * 134, y: 34 + CGFloat(i / 3) * 84)
                    }
                }
            }
        }
        .overlay { NativeView { BadgesSample() } }
    }
}

private final class BadgesSample: NSView {
    override init(frame: NSRect) {
        super.init(frame: frame)
        let badges = BadgeView(frame: NSRect(x: 0, y: 0, width: 900, height: 420))
        for half in 0..<2 {
            for i in 0..<9 { badges.badges.append((String([1, 2, 3, 14, 27, 58, 104, 7, 12][i]), NSPoint(x: CGFloat(half * 450 + 30 + i % 3 * 134), y: CGFloat(420 - 34 - i / 3 * 84)))) }
            let ring = RingView(frame: NSRect(x: half * 450 + 160, y: 74, width: 170, height: 66))
            addSubview(ring)
        }
        addSubview(badges)
    }
    required init?(coder: NSCoder) { nil }
}

private struct Icons: View {
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        HStack(spacing: 40) {
            ForEach(StatusMenu.Look.allCases, id: \.self) { look in
                VStack(spacing: 10) {
                    Image(nsImage: StatusMenu.icon(look)).renderingMode(.template).scaleEffect(5).frame(width: 90, height: 90)
                    HStack { Image(nsImage: StatusMenu.icon(look)).renderingMode(.template); Text(look.rawValue).font(.system(size: 13)) }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(scheme == .dark ? Color(white: 0.11) : Color(white: 0.94))
    }
}

private struct NativeView: NSViewRepresentable {
    let make: () -> NSView
    func makeNSView(context: Context) -> NSView { make() }
    func updateNSView(_ view: NSView, context: Context) {}
}
