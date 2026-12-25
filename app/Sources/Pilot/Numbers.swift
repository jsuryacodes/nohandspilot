// What Pilot draws on other apps: "show numbers" (a badge on everything clickable) and a ring around what it presses.
// Clear, click-through panels above everything, full-screen apps and other Spaces too. Main thread only.
import AppKit

private func overlay(_ frame: NSRect, _ view: NSView) -> NSPanel {
    let panel = NSPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    panel.level = .screenSaver
    panel.isOpaque = false
    panel.backgroundColor = .clear
    panel.hasShadow = false
    panel.ignoresMouseEvents = true
    panel.animationBehavior = .none
    panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
    panel.contentView = view
    panel.orderFrontRegardless()
    return panel
}

/// Accessibility counts from the top left of the primary screen, y down. AppKit from its bottom left, y up.
private var primaryHeight: CGFloat { NSScreen.screens.first?.frame.height ?? 0 }

final class NumberOverlay {
    static let shared = NumberOverlay()
    private(set) var isShown = false
    var count: Int { elements.count }
    private var elements: [Screen.Element] = []
    private var pid: pid_t = 0
    private var panels: [NSPanel] = []
    private var hideWork: DispatchWorkItem?

    private init() {
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] note in
            // another app came forward: the numbers no longer point at anything (Pilot's own command bar is fine)
            guard let pid = (note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?.processIdentifier,
                  pid != getpid(), pid != self?.pid else { return }
            self?.hide()
        }
    }

    /// Elements in global top-left coordinates, already in badge order (1 = first).
    func show(_ els: [Screen.Element], pid: pid_t) {
        hide()
        elements = els
        self.pid = pid
        isShown = true
        for screen in NSScreen.screens {
            let view = BadgeView(frame: NSRect(origin: .zero, size: screen.frame.size))
            for (i, e) in els.enumerated() {
                let p = NSPoint(x: e.frame.minX - screen.frame.minX, y: primaryHeight - e.frame.minY - screen.frame.minY)
                if view.bounds.insetBy(dx: -1, dy: -1).contains(p) { view.badges.append((String(i + 1), p)) }
            }
            if !view.badges.isEmpty { panels.append(overlay(screen.frame, view)) }
        }
        let work = DispatchWorkItem { [weak self] in self?.hide() }
        hideWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 20, execute: work)
    }

    func hide() {
        hideWork?.cancel()
        panels.forEach { $0.orderOut(nil) }
        panels = []
        elements = []
        isShown = false
    }

    /// The element behind badge `n`, clearing the badges; nil (badges stay) if there's no such number.
    func take(_ n: Int) -> Screen.Element? {
        guard elements.indices.contains(n - 1) else { return nil }
        defer { hide() }
        return elements[n - 1]
    }
}

/// Little tongues, each hanging from the top-left corner of its element. A white edge around the dark one keeps them
/// readable on any background.
final class BadgeView: NSView {
    var badges: [(label: String, topLeft: NSPoint)] = []

    override func draw(_ dirtyRect: NSRect) {
        let attrs: [NSAttributedString.Key: Any] = [.font: Voice.loud(13), .foregroundColor: NSColor.throat]
        for (label, p) in badges {
            let size = (label as NSString).size(withAttributes: attrs)
            let w = max(19, ceil(size.width) + 11), h: CGFloat = 20
            let box = NSRect(x: min(max(p.x, 1), bounds.width - w - 1), y: min(max(p.y - h, 1), bounds.height - h - 1), width: w, height: h)
            let path = Self.tongue(box, top: 4, bottom: min(10, w / 2))
            NSColor.white.setStroke()
            path.lineWidth = 4.5
            path.stroke()
            NSColor.throat.setStroke()
            path.lineWidth = 2.5
            path.stroke()
            NSColor.tongue.setFill()
            path.fill()
            (label as NSString).draw(at: NSPoint(x: box.midX - size.width / 2, y: box.midY - size.height / 2 + 1), withAttributes: attrs)
        }
    }

    static func tongue(_ r: NSRect, top: CGFloat, bottom: CGFloat) -> NSBezierPath {
        let p = NSBezierPath()
        p.move(to: NSPoint(x: r.minX + top, y: r.maxY))
        for (corner, next, radius) in [(NSPoint(x: r.maxX, y: r.maxY), NSPoint(x: r.maxX, y: r.minY), top), (NSPoint(x: r.maxX, y: r.minY), NSPoint(x: r.minX, y: r.minY), bottom),
                                       (NSPoint(x: r.minX, y: r.minY), NSPoint(x: r.minX, y: r.maxY), bottom), (NSPoint(x: r.minX, y: r.maxY), NSPoint(x: r.maxX, y: r.maxY), top)] {
            p.appendArc(from: corner, to: next, radius: radius)
        }
        p.close()
        return p
    }
}

/// Shows what "click" is pressing, while it's pressed.
enum Ring {
    private static var panel: NSPanel?

    /// `frame` in global top-left coordinates. From any thread; returns at once.
    static func flash(_ frame: CGRect) {
        DispatchQueue.main.async {
            panel?.orderOut(nil)
            let around = NSRect(x: frame.minX, y: primaryHeight - frame.maxY, width: frame.width, height: frame.height).insetBy(dx: -9, dy: -9)
            let p = overlay(around, RingView(frame: NSRect(origin: .zero, size: around.size)))
            panel = p
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
                NSAnimationContext.runAnimationGroup({ $0.duration = 0.22; p.animator().alphaValue = 0 }) { p.orderOut(nil) }
            }
        }
    }
}

final class RingView: NSView {
    override func draw(_ dirtyRect: NSRect) {
        let path = NSBezierPath(roundedRect: bounds.insetBy(dx: 4.5, dy: 4.5), xRadius: 9, yRadius: 9)
        for (width, color) in [(9, NSColor.white), (7, NSColor.throat), (4, NSColor(srgbRed: 0x5F / 255, green: 0xE3 / 255, blue: 0xB1 / 255, alpha: 1))] as [(CGFloat, NSColor)] {
            path.lineWidth = width
            color.setStroke()
            path.stroke()
        }
    }
}
