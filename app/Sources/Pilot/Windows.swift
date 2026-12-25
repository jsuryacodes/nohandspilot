// Pilot's three windows. An accessory app has no menu bar of its own, but the hidden one still gives them ⌘W, ⌘C, ⌘V.
import AppKit
import SwiftUI

enum Windows {
    private static var open: [String: NSWindow] = [:]

    static func phrasebook(_ pilot: Pilot, place: Phrasebook.Place = .anywhere) {
        let front = appName(NSWorkspace.shared.frontmostApplication)
        close("phrasebook")   // read again: taught phrases and the front app may have changed
        show("phrasebook", "What can I say?", NSSize(width: 920, height: 660), Phrasebook(book: PhraseList(pilot, front: front), place: place))
    }
    static func settings(_ app: AppDelegate) {
        show("settings", "Settings", NSSize(width: 780, height: 680), SettingsView(app: app, health: HealthWatch(), readback: ReadbackPanel.model))
    }
    static func onboarding(_ app: AppDelegate) {
        show("onboarding", "Set up Pilot", NSSize(width: 860, height: 580), Onboarding(guide: Guide(app)), resizable: false)?.level = .floating   // Finder comes forward in the middle of it
    }
    static func close(_ id: String) { open.removeValue(forKey: id)?.close() }

    @discardableResult private static func show(_ id: String, _ title: String, _ size: NSSize, _ view: some View, resizable: Bool = true) -> NSWindow? {
        if open[id] == nil {
            let w = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView], backing: .buffered, defer: false)
            if resizable { w.styleMask.insert(.resizable) }
            w.title = title
            w.titleVisibility = .hidden
            w.titlebarAppearsTransparent = true
            w.isMovableByWindowBackground = true
            w.isReleasedWhenClosed = false
            w.contentMinSize = resizable ? NSSize(width: 700, height: 460) : size
            let host = NSHostingView(rootView: view)
            host.sizingOptions = []   // the window decides its size, not the longest line in it
            w.contentView = host
            w.setContentSize(size)
            w.center()
            open[id] = w
            NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: w, queue: .main) { _ in if open[id] === w { open[id] = nil } }
        }
        NSApp.activate(ignoringOtherApps: true)
        open[id]?.makeKeyAndOrderFront(nil)
        open[id]?.orderFrontRegardless()   // even when macOS won't let Pilot come forward
        return open[id]
    }

    static func installMenu() {
        let main = NSMenu()
        func add(_ title: String, _ items: [(String, Selector, String)]) {
            let menu = NSMenu(title: title)
            for (t, s, k) in items { menu.addItem(withTitle: t, action: s, keyEquivalent: k) }
            let holder = NSMenuItem()
            holder.submenu = menu
            main.addItem(holder)
        }
        add("Pilot", [("Settings…", #selector(AppDelegate.showSettings), ","), ("Quit Pilot", #selector(NSApplication.terminate(_:)), "q")])
        add("Edit", [("Undo", Selector(("undo:")), "z"), ("Redo", Selector(("redo:")), "Z"), ("Cut", #selector(NSText.cut(_:)), "x"), ("Copy", #selector(NSText.copy(_:)), "c"),
                     ("Paste", #selector(NSText.paste(_:)), "v"), ("Select All", #selector(NSText.selectAll(_:)), "a")])
        add("Window", [("Close", #selector(NSWindow.performClose(_:)), "w"), ("Minimize", #selector(NSWindow.performMiniaturize(_:)), "m")])
        NSApp.mainMenu = main
    }
}
