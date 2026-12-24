// The Brain's answers in the shape of commands/cases.json, which is the TypeScript Brain's: {"kind": "openApp", "app": "Finder"}.
import PilotBrain

extension Plan {
    /// Without the steps: cases check those as `actions` and `readback`.
    var json: [String: Any] {
        switch self {
        case .notForPilot: return ["kind": "notForPilot"]
        case .run: return ["kind": "run"]
        case .unmatched(let segment, _): return ["kind": "unmatched", "segment": segment]
        case .teach(nil, let commands): return ["kind": "teach", "commands": commands]
        case .teach(let phrase?, let commands): return ["kind": "teach", "phrase": phrase, "commands": commands]
        case .forget(let phrase): return ["kind": "forget", "phrase": phrase]
        }
    }
}

extension Action {
    var json: [String: Any] {
        switch self {
        case .openApp(let app): return ["kind": "openApp", "app": app]
        case .quitApp(let app): return ["kind": "quitApp", "app": app]
        case .hideApp(let app): return ["kind": "hideApp", "app": app]
        case .previousApp: return ["kind": "previousApp"]
        case .openURL(let url): return ["kind": "openURL", "url": url]
        case .chromeProfile(let profile): return ["kind": "chromeProfile", "profile": profile]
        case .keys(let keys): return ["kind": "keys", "keys": keys]
        case .type(let text): return ["kind": "type", "text": text]
        case .scroll(let direction, let amount): return ["kind": "scroll", "direction": direction, "amount": amount]
        case .media(let key): return ["kind": "media", "key": key]
        case .wait(let ms): return ["kind": "wait", "ms": ms]
        case .help: return ["kind": "help"]
        case .menu(let app, let path): return ["kind": "menu", "app": app, "path": path]
        case .click(let target): return ["kind": "click", "target": target]
        case .numbers(let show): return ["kind": "numbers", "show": show]
        case .playMusic(let query): return ["kind": "playMusic", "query": query]
        case .pasteScreenshot: return ["kind": "pasteScreenshot"]
        case .uploadScreenshot: return ["kind": "uploadScreenshot"]
        case .copyLink(let target): return ["kind": "copyLink", "target": target]
        case .selectText(let phrase, let op, let click): return ["kind": "selectText", "phrase": phrase, "op": op, "click": click]
        case .openFile(let name, let folder, let reveal): return ["kind": "openFile", "name": name, "folder": folder, "reveal": reveal]
        case .listen(let on): return ["kind": "listen", "on": on]
        case .dictate: return ["kind": "dictate"]
        case .notConfigured(let note): return ["kind": "notConfigured", "note": note]
        }
    }
}
