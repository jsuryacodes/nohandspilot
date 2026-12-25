import Testing
@testable import Pilot

struct WakeWordTests {
    private func wakes(_ s: String) -> Bool {
        let w = s.split(separator: " ").map(String.init)
        return w.indices.contains { WakeWord.calls(w, at: $0) }
    }
    private func project(_ s: String) -> Bool { WakeWord.isProjectName(s.split(separator: " ").map(String.init)) }

    @Test func itsNameWakesIt() {
        #expect(wakes("pilot") && wakes("so then i said pilot") && wakes("violet open chrome"))
        #expect(!wakes("open chrome"))
    }
    @Test func theProjectsNameDoesNot() { #expect(!wakes("no hands pilot") && !wakes("this is nohands pilot")) }

    @Test func aWakeIsTakenBackWhenItWasTheProjectsName() {
        #expect(project("pilot no hands pilot"))   // how the recognizer corrects itself
        #expect(project("no hands pilot"))
    }
    @Test func aCommandRightAfterTheNameGoesOn() {
        for s in ["pilot", "pilot open chrome", "pilot mute and pause", "pilot no", "pilot undo and save"] { #expect(!project(s), "\(s)") }
    }
}
