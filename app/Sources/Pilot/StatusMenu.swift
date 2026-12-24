// The menu-bar icon and its menu. The icon is a screen with its tongue out; the menu starts with the last thing you said.
import AppKit
import Carbon
import Combine
import SwiftUI

final class StatusMenu: NSObject, NSMenuDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private unowned let app: AppDelegate
    private var watching: AnyCancellable?

    init(_ app: AppDelegate) {
        self.app = app
        super.init()
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        let model = ReadbackPanel.shared.model
        watching = model.$phase.combineLatest(model.$shown).receive(on: RunLoop.main).sink { [weak self] _ in self?.refreshIcon() }
        refreshIcon()
    }

    // MARK: icon

    enum Look: String, CaseIterable { case idle, listening, needsYou = "needs you" }

    func refreshIcon() {
        let model = ReadbackPanel.shared.model
        var look = AXIsProcessTrusted() && app.interceptor.isRunning ? Look.idle : .needsYou
        if model.shown, case .listening = model.phase { look = .listening }
        item.button?.image = Self.icon(look)
        item.button?.setAccessibilityLabel("Pilot" + (look == .idle ? "" : ", \(look.rawValue)"))
    }

    /// A template image, so macOS tints it for light and dark menu bars.
    static func icon(_ look: Look) -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            NSColor.black.set()
            let screen = NSBezierPath(roundedRect: NSRect(x: 2, y: 3.5, width: 14, height: 11), xRadius: 2.6, yRadius: 2.6)   // 15.5 × 12.5 with its line
            screen.lineWidth = 1.5
            screen.stroke()
            let top: CGFloat = 15.25
            switch look {
            case .idle: BadgeView.tongue(NSRect(x: 5.75, y: top - 6, width: 6.5, height: 6), top: 0.1, bottom: 3.2).fill()
            case .listening: BadgeView.tongue(NSRect(x: 5.25, y: top - 9.6, width: 7.5, height: 9.6), top: 0.1, bottom: 3.7).fill()
            case .needsYou:   // the tongue becomes an exclamation mark
                BadgeView.tongue(NSRect(x: 7.6, y: top - 6.4, width: 2.8, height: 6.4), top: 0.1, bottom: 1.4).fill()
                NSBezierPath(ovalIn: NSRect(x: 7.55, y: 5.3, width: 2.9, height: 2.9)).fill()
            }
            return true
        }
        image.isTemplate = true
        return image
    }

    // MARK: menu

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let header = NSMenuItem()
        let last = ReadbackPanel.shared.model.last, today = Log.today()
        let view = NSHostingView(rootView: MenuHeader(last: last, today: today))
        view.frame.size = view.fittingSize
        header.view = view
        header.title = last?.spoken ?? "Say “Pilot, open Finder”"
        menu.addItem(header)

        for (title, action) in problems() { menu.addItem(entry(title, action, "exclamationmark.triangle.fill")) }
        menu.addItem(.separator())
        let listen = entry("Listen for “Pilot”", #selector(AppDelegate.toggleListening), "ear", app)
        listen.state = WakeWord.shared.isOn ? .on : .off
        menu.addItem(listen)
        let bar = entry("Command Bar", #selector(AppDelegate.showBar), "text.cursor", app)
        if let (key, flags) = Self.shortcut(app.hotkey) { bar.keyEquivalent = key; bar.keyEquivalentModifierMask = flags }
        menu.addItem(bar)
        menu.addItem(entry("What Can I Say?", #selector(AppDelegate.showPhrasebook), "text.book.closed", app))
        menu.addItem(.separator())
        let settings = entry("Settings…", #selector(AppDelegate.showSettings), "gearshape", app)
        settings.keyEquivalent = ","
        menu.addItem(settings)
        let quit = entry("Quit Pilot", #selector(NSApplication.terminate(_:)), "power", NSApp)
        quit.keyEquivalent = "q"
        menu.addItem(quit)
    }

    /// What stops Pilot from working, each with the click that fixes it. Nothing here when all is well.
    private func problems() -> [(String, Selector?)] {
        var out: [(String, Selector?)] = []
        if !AXIsProcessTrusted() { out.append(("Allow Accessibility, so Pilot Can Press Keys…", #selector(fixAccessibility))) }
        else if !app.interceptor.isRunning { out.append(("Allow Input Monitoring, so Pilot Sees Wispr…", #selector(fixInputMonitoring))) }
        switch Wispr.status {
        case .missing: out.append(("Get Wispr Flow, so You Can Talk to Pilot…", #selector(openWispr)))
        case .closed: out.append(("Open Wispr Flow. It Isn’t Running", #selector(openWispr)))
        case .running: break
        }
        if IsSecureEventInputEnabled() { out.append(("Secure Input Is On: Reading Wispr from the Clipboard", nil)) }
        return out
    }

    private func entry(_ title: String, _ action: Selector?, _ symbol: String, _ target: AnyObject? = nil) -> NSMenuItem {
        let i = NSMenuItem(title: title, action: action, keyEquivalent: "")
        i.target = action == nil ? nil : target ?? self
        i.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        return i
    }

    /// "ctrl+opt+p" as a menu item's key.
    static func shortcut(_ keys: String) -> (String, NSEvent.ModifierFlags)? {
        guard let (_, flags) = Hands.parseKeys(keys), let key = keys.split(separator: "+").last, key.count == 1 else { return nil }
        var mask: NSEvent.ModifierFlags = []
        if flags.contains(.maskCommand) { mask.insert(.command) }
        if flags.contains(.maskShift) { mask.insert(.shift) }
        if flags.contains(.maskAlternate) { mask.insert(.option) }
        if flags.contains(.maskControl) { mask.insert(.control) }
        return (String(key), mask)
    }

    @objc private func fixAccessibility() { Permission.askForAccessibility() }
    @objc private func fixInputMonitoring() { NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent")!) }
    @objc private func openWispr() { Wispr.open() }
}

/// The last thing Pilot heard, on the colour of how it went, and today's counts.
struct MenuHeader: View {
    let last: Sentence?
    let today: Log.Tally

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            VStack(alignment: .leading, spacing: 5) {
                if let last {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        if last.isDone { Tick.mark(13) }
                        last.text(17).lineLimit(3).fixedSize(horizontal: false, vertical: true)
                    }
                    Text(line(last)).talk(13, 520).lineLimit(4).fixedSize(horizontal: false, vertical: true)
                } else {
                    Text("Say “Pilot, open Finder”").loud(17)
                    Text("Hold your Wispr key while you say it.").talk(13, 520)
                }
            }
            .foregroundColor(.throat)
            .padding(.horizontal, 14).padding(.top, 9).padding(.bottom, 13)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(tongueShape(7, 18).fill(last.map { $0.isDone ? Color.mint : .gold } ?? .tongue))
            Text(counts).talk(13, 480).foregroundColor(.secondary).padding(.horizontal, 14)
        }
        .padding(.horizontal, 8).padding(.top, 6).padding(.bottom, 7)
        .frame(width: 316)
        .accessibilityElement(children: .combine)
    }

    private func line(_ s: Sentence) -> String {
        guard s.isDone else { return s.spoken }
        return (s.notes[s.says.count - 1] ?? s.says.last ?? "") + ". " + (s.asks ? "" : s.status)
    }
    private var counts: String {
        guard today.said > 0 else { return "Nothing said today yet" }
        let missed = today.said - today.ran
        return "Today \(today.ran) worked" + (missed > 0 ? " and \(missed) didn’t." : ".") + (today.viaWispr > 0 ? " \(today.viaWispr) came through Wispr Flow." : "")
    }
}
