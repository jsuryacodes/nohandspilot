// Pilot runs commands you say to Wispr Flow. Wispr is the ears, the Brain decides, Hands act.
//   Pilot                                     the menu-bar app
//   Pilot --run "open chrome, new tab" [--app WhatsApp]
//                                             runs one command and exits, for testing. --app pretends that app is in
//                                             front. Accessibility needs: open -n -g Pilot.app --args --run "…"
//   Pilot --render <folder>                   a picture of every screen in every state
import AppKit

let args = CommandLine.arguments
func option(_ name: String) -> String? { args.firstIndex(of: name).flatMap { $0 + 1 < args.count ? args[$0 + 1] : nil } }

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
if let folder = option("--render") { Render.all(to: URL(fileURLWithPath: folder, isDirectory: true)) }
if let command = option("--run") {
    let pilot = Pilot()
    Screen.start()
    pilot.reloadIfChanged()
    Screen.testFront = option("--app")
    let front = Screen.testFront ?? appName(NSWorkspace.shared.frontmostApplication)
    print(pilot.handle(command, source: "cli", frontApp: front) ? "running" : "not matched")
    Hands.queue.async { DispatchQueue.main.async { DispatchQueue.main.asyncAfter(deadline: .now() + (NumberOverlay.shared.isShown ? 4.4 : 2.6)) { exit(0) } } }
    app.run()
}
let delegate = AppDelegate()
app.delegate = delegate
app.run()
