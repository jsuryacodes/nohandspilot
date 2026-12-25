// The first run. Each step is something to do or to say, and the window turns mint when it has really happened.
import AppKit
import Combine
import SwiftUI

/// Where you are in it, and what has happened so far. Watches the real thing: nothing is ticked by hand if Pilot can see it.
final class Guide: ObservableObject {
    enum Step: Int, CaseIterable { case accessibility, dictionary, say, handsFree, done }

    @Published var step: Step { didSet { if step == .done { Log.prefs.set(true, forKey: "onboarded") } } }
    @Published var heard: Sentence?   // the command you said on the third step
    let health: HealthWatch
    weak var app: AppDelegate?
    private var watching: Set<AnyCancellable> = []

    init(_ app: AppDelegate) {
        self.app = app
        health = HealthWatch()
        step = AXIsProcessTrusted() ? .dictionary : .accessibility
        ReadbackPanel.model.$last.dropFirst().compactMap { $0 }.sink { [weak self] s in if self?.step == .say { self?.heard = s } }.store(in: &watching)
        health.$now.sink { [weak self] now in
            self?.objectWillChange.send()
            guard self?.step == .accessibility, now.permissions[.accessibility] == .on else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) { if self?.step == .accessibility { self?.next() } }   // long enough to see it turn mint
        }.store(in: &watching)
    }
    /// For `--render`.
    init(at step: Step, _ health: Health, heard: Sentence? = nil) {
        self.step = step
        self.health = HealthWatch(health)
        self.heard = heard
    }

    var isDone: Bool {
        switch step {
        case .accessibility: return health.now.permissions[.accessibility] == .on
        case .dictionary: return false   // only you can see Wispr's dictionary
        case .say: return heard?.isDone == true
        case .handsFree: return health.now.listening
        case .done: return true
        }
    }
    func next() { if let n = Step(rawValue: step.rawValue + 1) { withAnimation(.drop) { step = n } } }
}

struct Onboarding: View {
    @ObservedObject var guide: Guide
    private var wispr: Wispr.Status { guide.health.now.wispr }
    private var ground: Color { guide.isDone ? .mint : guide.step == .say && guide.heard != nil ? .gold : .tongue }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Spacer(minLength: 0)
            page
                .id(guide.step)
                .transition(.opacity)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 60).padding(.top, 40).padding(.bottom, 44)
        .overlay(alignment: .topTrailing) { progress.padding(.trailing, 54) }
        .background(ground.animation(.drop, value: ground))
        .foregroundColor(.throat)
        .ignoresSafeArea()
    }

    /// Five little tongues: long for done, longer for now, short for later.
    private var progress: some View {
        HStack(alignment: .top, spacing: 7) {
            ForEach(Guide.Step.allCases, id: \.self) { s in
                tongueShape(0, 9).fill(Color.throat.opacity(s.rawValue <= guide.step.rawValue ? 1 : 0.28))
                    .frame(width: 18, height: s == guide.step ? 46 : s.rawValue < guide.step.rawValue ? 26 : 16)
            }
        }
        .animation(.drop, value: guide.step)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Step \(guide.step.rawValue + 1) of \(Guide.Step.allCases.count)")
    }

    @ViewBuilder private var page: some View {
        switch guide.step {
        case .accessibility:
            if guide.isDone { layout("That’s on.\nPilot has hands.", "Next, its name.") { EmptyView() } } else {
                layout("Let Pilot press the keys.", "Turn on Pilot under Accessibility in System Settings. It’s how it sees what Wispr Flow writes, and how it presses keys and buttons for you. This window notices when it’s on.") {
                    button("Allow Accessibility") { Permission.askForAccessibility() }
                }
            }
        case .dictionary:
            if wispr == .missing {
                layout("Get Wispr Flow, so you can talk to it.", "Wispr Flow writes down what you say, and Pilot does it. Without it, you can still type commands into Pilot’s command bar.") {
                    button("Get Wispr Flow") { Wispr.open() }
                    button("Go on without it", solid: false) { guide.next() }
                }
            } else {
                layout("Teach Wispr Flow the word “Pilot”.", "In Wispr Flow, open Dictionary and add Pilot. Then it’s never written “Pilate”, and every command gets through.") {
                    button("Open Wispr Flow") { Wispr.open() }
                    button("I’ve added it", solid: false) { guide.next() }
                }
            }
        case .say: say
        case .handsFree:
            if guide.isDone { layout("Now it hears its name.", "Say “Pilot”, wait for the tongue to come down, then say what you want. Turn this off any time from the menu bar.") { button("Go on") { guide.next() } } } else {
                layout("Want to let go of the key too?", "Pilot can listen for its name, so you don’t touch anything. Your Mac picks out only the word “Pilot”. Wispr Flow writes everything after it. It needs the microphone and speech recognition.") {
                    button("Listen for “Pilot”") { WakeWord.shared.setOn(true) }
                    button("Not now", solid: false) { guide.next() }
                }
            }
        case .done:
            layout("You’re set.\nHands off.", "Pilot lives in the menu bar. A few things to try, starting with “Pilot”:") {
                button("Done") { Windows.close("onboarding") }
                button("What can I say?", solid: false) { guide.app?.showPhrasebook() }
            } extra: {
                VStack(alignment: .leading, spacing: 7) {
                    ForEach(["open Chrome, new tab, search for tomorrow’s weather", "show numbers", "when I say focus time, do full screen, mute"], id: \.self) { Text($0).loud(23).fixedSize(horizontal: false, vertical: true) }
                }
                Toggle("Open Pilot when I log in", isOn: Binding(get: { guide.health.now.login }, set: { Login.set($0); guide.health.look() }))
                    .toggleStyle(TongueToggle(ink: .throat)).frame(width: 330).padding(.top, 6)
            }
        }
    }

    @ViewBuilder private var say: some View {
        if let s = guide.heard {
            if s.isDone {
                layout("That’s it.\nYou said it, it’s done.", "“\(s.words)” took \(String(format: "%.1f", { if case .done(let t) = s.outcome { return max(0.1, t) } else { return 0 } }())) s. Say as many as you like in one breath, with a pause between them.") { button("Go on") { guide.next() } }
            } else {
                layout("~Pilot ~heard “\(s.words)”.", s.status + " Then try “Pilot, open Finder” again.") { button("Go on anyway", solid: false) { guide.next() } }
            }
        } else if wispr == .missing {
            layout("~Type “open Finder”.", "Press Control, Option and P anywhere for the command bar. Type it and press Return.") {
                button("Open the command bar") { guide.app?.showBar() }
                button("Skip this", solid: false) { guide.next() }
            }
        } else {
            layout("~Say “Pilot,\nopen Finder”.", "Hold your Wispr key while you say it, like any dictation. The words won’t be typed: Pilot takes them and opens Finder.") {
                button("Type it instead", solid: false) { guide.app?.showBar() }
                button("Skip this", solid: false) { guide.next() }
            }
        }
    }

    private func button(_ title: String, solid: Bool = true, _ action: @escaping () -> Void) -> some View {
        Button(title, action: action).buttonStyle(TongueButton(solid: solid, ink: .throat, on: ground, size: 18))
    }

    private func layout(_ title: String, _ text: String, @ViewBuilder buttons: () -> some View, @ViewBuilder extra: () -> some View = { EmptyView() }) -> some View {
        VStack(alignment: .leading, spacing: 20) {
            Headline(title, 68).frame(maxWidth: 720, alignment: .leading)
            Text(text).talk(19, 480).lineSpacing(4).fixedSize(horizontal: false, vertical: true).frame(maxWidth: 580, alignment: .leading)
            extra()
            HStack(spacing: 12) { buttons() }.padding(.top, 6)
        }
    }
}
