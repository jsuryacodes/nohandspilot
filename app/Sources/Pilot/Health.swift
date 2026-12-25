// What Pilot needs from this Mac: permissions, Wispr Flow, opening at login. The windows and the menu show it live.
import AppKit
import AVFoundation
import Carbon
import ServiceManagement
import Speech

enum Permission: CaseIterable, Identifiable {
    case accessibility, microphone, speech, music
    enum Status { case on, off, notAsked, unknown }
    var id: Self { self }

    var title: String {
        switch self {
        case .accessibility: return "Accessibility"
        case .microphone: return "Microphone"
        case .speech: return "Speech Recognition"
        case .music: return "Music"
        }
    }
    var why: String {
        switch self {
        case .accessibility: return "Needed. It’s how Pilot sees Wispr Flow’s text and presses keys and buttons for you."
        case .microphone: return "Only to listen for “Pilot”, when you turn that on."
        case .speech: return "Picks its name out of what the microphone hears, on this Mac."
        case .music: return "Plays songs from your library: “play Florida on Apple Music”."
        }
    }
    var status: Status {
        func grant(_ raw: Int) -> Status { raw == 3 ? .on : raw == 0 ? .notAsked : .off }   // both frameworks: 0 not asked, 3 allowed
        switch self {
        case .accessibility: return AXIsProcessTrusted() ? .on : .off
        case .microphone: return grant(AVCaptureDevice.authorizationStatus(for: .audio).rawValue)
        case .speech: return grant(SFSpeechRecognizer.authorizationStatus().rawValue)
        case .music:
            var target = AEAddressDesc()
            let id = "com.apple.Music"
            _ = id.withCString { AECreateDesc(typeApplicationBundleID, $0, id.utf8.count, &target) }
            defer { AEDisposeDesc(&target) }
            switch AEDeterminePermissionToAutomateTarget(&target, typeWildCard, typeWildCard, false) {
            case noErr: return .on
            case OSStatus(errAEEventNotPermitted): return .off
            case OSStatus(errAEEventWouldRequireUserConsent): return .notAsked
            default: return .unknown   // macOS only says while Music is open
            }
        }
    }
    func openSettings() {
        let pane = ["Accessibility", "Microphone", "SpeechRecognition", "Automation"][Self.allCases.firstIndex(of: self)!]
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_\(pane)")!)
    }
    /// Adds Pilot to the list in System Settings (macOS shows its own prompt the first time), and opens that list.
    static func askForAccessibility() {
        AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary)
        Permission.accessibility.openSettings()
    }
}

enum Wispr {
    enum Status { case missing, closed, running }
    static var status: Status {
        if NSWorkspace.shared.runningApplications.contains(where: { $0.bundleIdentifier?.lowercased().contains("wispr") == true }) { return .running }
        return url == nil ? .missing : .closed
    }
    static var url: URL? { NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.electron.wispr-flow") }
    static func open() {
        if let url { NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration()) } else { NSWorkspace.shared.open(URL(string: "https://wisprflow.ai")!) }
    }
}

enum Login {
    static var isOn: Bool { SMAppService.mainApp.status == .enabled }
    static func set(_ on: Bool) {
        do { if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() } }
        catch { ReadbackPanel.note("Couldn’t change Open at Login: \(error.localizedDescription)", needsYou: true) }
    }
}

/// All of it at one moment. Windows read it again every second while they're open; `sample` is for `--render`.
struct Health: Equatable {
    var permissions: [Permission: Permission.Status]
    var wispr: Wispr.Status
    var login: Bool
    var listening: Bool

    static func now() -> Health {
        Health(permissions: Dictionary(uniqueKeysWithValues: Permission.allCases.map { ($0, $0.status) }), wispr: Wispr.status, login: Login.isOn, listening: WakeWord.shared.isOn)
    }
}

final class HealthWatch: ObservableObject {
    @Published var now: Health
    private var timer: Timer?
    init(_ fixed: Health? = nil) {
        now = fixed ?? .now()
        if fixed == nil { timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in self?.look() } }
    }
    func look() { let h = Health.now(); if h != now { now = h } }
    deinit { timer?.invalidate() }
}
