// Settings: everything Pilot can be told, everything it needs, and what it keeps. Every line does something.
import AppKit
import PilotBrain
import SwiftUI

struct SettingsView: View {
    let app: AppDelegate
    @ObservedObject var health: HealthWatch
    @ObservedObject var readback: ReadbackModel
    @State private var facts = Facts()

    /// Counted when the window opens.
    struct Facts: Equatable {
        var commands = 0, taught = 0, said = 0
        var hotkey = ["⌃", "⌥", "P"]
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text("Settings").loud(44).padding(.bottom, 22)
                section("Starting it") {
                    Toggle("Listen for “Pilot”", isOn: Binding(get: { health.now.listening }, set: { WakeWord.shared.setOn($0); health.look() }))
                    about("Say “Pilot”, wait for the tongue to come down, then say the command. The microphone stays on and your Mac picks out only the name. Wispr Flow writes everything after it.")
                    line("Command bar", "Type or dictate a command from anywhere. Change the keys with “hotkey” in commands.json.") {
                        HStack(spacing: 3) { ForEach(facts.hotkey, id: \.self) { Keycap(key: $0) } }
                    }
                    Toggle("Open at login", isOn: Binding(get: { health.now.login }, set: { Login.set($0); health.look() }))
                }
                section("What you see") {
                    HStack(alignment: .top, spacing: 14) {
                        SizeChoice(small: false, chosen: $readback.small)
                        SizeChoice(small: true, chosen: $readback.small)
                        Spacer(minLength: 0)
                        Button("Show me") { sample() }.buttonStyle(TongueButton(solid: false, size: 14))
                    }
                }
                section("What it needs") {
                    ForEach(Permission.allCases) { p in
                        line(p.title, p.why) { PermissionState(status: health.now.permissions[p] ?? .unknown) { p == .accessibility ? Permission.askForAccessibility() : p.openSettings() } }
                    }
                    line("Wispr Flow", wispr.text) {
                        if health.now.wispr == .running { StateChip(text: "Running", good: true) } else { Button(wispr.button) { Wispr.open() }.buttonStyle(TongueButton(size: 13)) }
                    }
                }
                section("What you can say") {
                    line("\(facts.commands) commands", "In commands.json. Changes work from your next command.") {
                        Button("Edit") { app.pilot.editCommands() }.buttonStyle(TongueButton(solid: false, size: 13))
                        Button("Reload") { reload() }.buttonStyle(TongueButton(solid: false, size: 13))
                    }
                    line(facts.taught == 1 ? "1 phrase you taught it" : "\(facts.taught) phrases you taught it", "Say “when I say focus time, do open Notion, mute” to add one.") {
                        Button("See all phrases") { Windows.phrasebook(app.pilot, place: facts.taught > 0 ? .taught : .anywhere) }.buttonStyle(TongueButton(solid: false, size: 13))
                    }
                }
                section("What it keeps") {
                    line("\(facts.said.formatted()) commands you said", "Their words, what ran and how long it took, in usage.jsonl on this Mac. Your other dictation is never kept, and the file never leaves this Mac.") {
                        Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([Log.usageURL, Log.debugURL]) }.buttonStyle(TongueButton(solid: false, size: 13))
                    }
                    line("A log for fixing problems", "How each paste and command went, in debug.log. It starts over at 1 MB.") { EmptyView() }
                }
                HStack(alignment: .firstTextBaseline) {
                    Text("Pilot \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "2.0"), MIT licence. Set in Commissioner, SIL Open Font License.").talk(13).foregroundColor(.reading)
                    Spacer()
                    Button("Set up again") { app.showOnboarding() }.buttonStyle(TongueButton(solid: false, size: 13))
                }
                .padding(.top, 22)
            }
            .padding(.horizontal, 44).padding(.top, 44).padding(.bottom, 40)
        }
        .background(Color.ground)
        .foregroundColor(.ink)
        .toggleStyle(TongueToggle())
        .ignoresSafeArea()
        .onAppear(perform: count)
    }

    private var wispr: (text: String, button: String) {
        switch health.now.wispr {
        case .running: return ("It writes down what you say. Add “Pilot” to its dictionary, so the name is never spelled another way.", "")
        case .closed: return ("It writes down what you say, but it isn’t running.", "Open Wispr Flow")
        case .missing: return ("It writes down what you say. Without it, use the command bar.", "Get Wispr Flow")
        }
    }

    private func count() {
        guard facts == Facts() else { return }
        facts.commands = app.pilot.brain?.config.commands.count ?? 0
        facts.taught = app.pilot.learned.count
        facts.said = ((try? String(contentsOf: Log.usageURL, encoding: .utf8)) ?? "").split(separator: "\n").count
        facts.hotkey = Step.keycaps(app.hotkey)
    }
    private func reload() {
        let problem = app.pilot.reloadIfChanged(force: true)
        count()
        ReadbackPanel.note(problem ?? "Reloaded \(app.pilot.brain?.config.commands.count ?? 0) commands", needsYou: problem != nil)
    }
    /// The real thing, with a command that isn't run.
    private func sample() {
        guard let brain = app.pilot.brain else { return }
        let text = "can you open Chrome, new tab", plan = brain.plan(text, frontmostApp: "Finder", requireTrigger: false, menus: false)
        guard case .run(let steps) = plan else { return }
        let s = Sentence(brain.readback(text, plan), steps)
        ReadbackPanel.show(s)
        for (i, t) in [(0, 0.5), (1, 1.1)] { DispatchQueue.main.asyncAfter(deadline: .now() + t) { ReadbackPanel.doing(i, s.id) } }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { ReadbackPanel.sampleDone(s.id) }
    }

    // MARK: pieces

    private func section(_ title: String, @ViewBuilder _ content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            Rectangle().frame(height: 2)
            HStack(alignment: .top, spacing: 24) {
                Text(title).loud(21).frame(width: 150, alignment: .leading)
                VStack(alignment: .leading, spacing: 17) { content() }.frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.bottom, 28)
    }

    private func about(_ text: String) -> some View {
        Text(text).talk(14).foregroundColor(.reading).lineSpacing(2).fixedSize(horizontal: false, vertical: true).padding(.top, -12).padding(.trailing, 76)
    }

    private func line(_ title: String, _ text: String, @ViewBuilder _ control: () -> some View) -> some View {
        HStack(alignment: .top, spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).talk(16, 650)
                Text(text).talk(14).foregroundColor(.reading).lineSpacing(2).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 8) { control() }.fixedSize()
        }
    }
}

/// On or off, in words and colour, with the button that changes it.
struct PermissionState: View {
    let status: Permission.Status
    let fix: () -> Void

    var body: some View {
        switch status {
        case .on: StateChip(text: "On", good: true)
        case .off: StateChip(text: "Off", good: false); Button("Turn on") { fix() }.buttonStyle(TongueButton(size: 13))
        case .notAsked: Text("Asks when it’s needed").talk(14, 520)
        case .unknown: Text("Asks the first time").talk(14, 520)
        }
    }
}

struct StateChip: View {
    let text: String
    let good: Bool

    var body: some View {
        HStack(spacing: 6) {
            if good { Tick.mark(11) }
            Text(text).talk(14, 680)
        }
        .foregroundColor(.throat)
        .padding(.horizontal, 12).padding(.top, 4).padding(.bottom, 6)
        .background(tongueShape(5, 13).fill(good ? Color.mint : .gold))
    }
}

/// A switch with the site's shapes: mint and a tick when it's on.
struct TongueToggle: ToggleStyle {
    var ink = Color.ink   // .throat on tongue, mint and gold

    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            HStack(spacing: 16) {
                configuration.label.font(Font(Voice.font(16, 650) as CTFont)).frame(maxWidth: .infinity, alignment: .leading)
                let on = configuration.isOn
                Capsule().fill(on ? Color.mint : .clear)
                    .overlay(RoundedRectangle(cornerRadius: 12.9).stroke(on ? Color.throat : ink, lineWidth: 2).padding(1))   // a stroked capsule grows stubs at its ends
                    .frame(width: 50, height: 28)
                    .modifier(FocusRing(shape: RoundedRectangle(cornerRadius: 17), ink: ink))
                    .overlay(alignment: on ? .trailing : .leading) {
                        Circle().fill(on ? Color.throat : ink).frame(width: 18, height: 18)
                            .overlay { if on { Tick.mark(8).foregroundColor(.mint) } }
                            .padding(.horizontal, 5)
                    }
                    .animation(.drop, value: on)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation { Toggle(isOn: configuration.$isOn) { configuration.label } }
    }
}

/// Big or small, shown as what you'd get.
private struct SizeChoice: View {
    let small: Bool
    @Binding var chosen: Bool

    var body: some View {
        Button { chosen = small } label: {
            VStack(spacing: 8) {
                ZStack(alignment: .top) {
                    RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.paper)
                    if small {
                        tongueShape(0, 8).fill(Color.tongue).frame(width: 74, height: 17).overlay { Capsule().fill(Color.throat).frame(width: 46, height: 4) }
                    } else {
                        tongueShape(0, 14).fill(Color.tongue).frame(width: 128, height: 46)
                            .overlay { HStack(spacing: 4) { tongueShape(3, 8).fill(Color.mint).frame(width: 50, height: 28); tongueShape(3, 8).fill(Color.tongueLight).frame(width: 54, height: 28) } }
                    }
                }
                .frame(width: 156, height: 84)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Color.ink, lineWidth: chosen == small ? 4 : 2))
                .modifier(FocusRing(shape: RoundedRectangle(cornerRadius: 14, style: .continuous)))
                HStack(spacing: 6) {
                    if chosen == small { Tick.mark(11) }
                    Text(small ? "Small" : "Big").talk(15, chosen == small ? 700 : 500)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel((small ? "Small" : "Big") + " readback")
        .accessibilityAddTraits(chosen == small ? .isSelected : [])
    }
}
