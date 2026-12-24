// Starts everything and connects it: Wispr's pastes, the wake word, the command bar and the menu all go to one Pilot.
import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    let pilot = Pilot()
    let interceptor = PasteInterceptor()
    private(set) var hotkey = "ctrl+opt+p"
    private var menu: StatusMenu!

    func applicationDidFinishLaunching(_ note: Notification) {
        Screen.start()
        Hands.trackActivations()
        pilot.onLoad = { WakeWord.shared.train($0.trainingPhrases()) }
        pilot.reloadIfChanged()
        ReadbackPanel.shared.warmUp()
        menu = StatusMenu(self)
        Windows.installMenu()

        interceptor.onWisprPaste = { [pilot] text in pilot.wisprPaste(text) }
        interceptor.onLandedPaste = { [pilot] text in pilot.landedPaste(text) }
        CommandBar.shared.pilot = pilot
        hotkey = pilot.brain?.config.hotkey ?? hotkey
        if !Hotkey.register(hotkey, { CommandBar.shared.toggle() }) { Log.debug("Couldn't register hotkey \(hotkey)") }

        startTapWhenTrusted()
        WakeWord.shared.onWake = { [pilot] in pilot.wakeStarted() }
        WakeWord.shared.onCancel = { [pilot] in pilot.wakeCancelled() }
        WakeWord.shared.onListening = { [pilot] dictating in
            ReadbackPanel.shared.listening(dictating: dictating, ideas: pilot.ideas(for: appName(NSWorkspace.shared.frontmostApplication)))
        }
        WakeWord.shared.onCommand = { [pilot] spoke in pilot.wakeCommand(spoke: spoke) }
        WakeWord.shared.onDictated = { ReadbackPanel.shared.hide() }
        if WakeWord.shared.isOn { WakeWord.shared.setOn(true) }
        if !AXIsProcessTrusted() || !Log.prefs.bool(forKey: "onboarded") { showOnboarding() }
        Log.debug("Pilot started. Accessibility: \(AXIsProcessTrusted()). Terminal's Secure Keyboard Entry: "
                  + (UserDefaults(suiteName: "com.apple.Terminal")?.bool(forKey: "SecureKeyboardEntry") == true ? "on" : "off"))
    }

    /// The paste interceptor needs Accessibility; keep retrying until it's granted.
    private func startTapWhenTrusted() {
        if interceptor.start() { Log.debug("Wispr paste interceptor running"); menu.refreshIcon(); return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in self?.startTapWhenTrusted() }
    }

    // MARK: windows

    @objc func showBar() { CommandBar.shared.show() }
    @objc func showPhrasebook() { Windows.phrasebook(pilot) }
    @objc func showSettings() { Windows.settings(self) }
    @objc func showOnboarding() { Windows.onboarding(self) }
    @objc func toggleListening() { WakeWord.shared.setOn(!WakeWord.shared.isOn) }
}
