// "What can I say?": every phrase, by app, with the slots as blanks to fill in. Built from commands.json, so it's never
// out of date.
import AppKit
import PilotBrain
import SwiftUI

/// The phrasebook's contents.
final class PhraseList: ObservableObject {
    struct Entry: Identifiable {
        let id = UUID()
        let phrase: String          // "open {app}"
        var also: [String] = []
        var keys: [String] = []     // the shortcut it presses
        var detail = ""             // what it does, when that isn't in the words
        var taught = false
    }
    struct Section { let place: Phrasebook.Place; let title: String; let about: String; var entries: [Entry] }

    @Published private(set) var sections: [Section] = []
    private let pilot: Pilot
    private let front: String?

    init(_ pilot: Pilot, front: String?) {
        self.pilot = pilot
        self.front = front == "Pilot" ? nil : front
        read()
    }

    func forget(_ e: Entry) {
        let result = pilot.forget(e.phrase)
        ReadbackPanel.note(result.text, needsYou: !result.ok)
        read()
    }

    private func read() {
        guard let c = pilot.brain?.config else { sections = []; return }
        func entries(_ app: String?) -> [Entry] {
            c.commands.filter { $0.app == app }.map { cmd in
                let keys = cmd.action.keys ?? "", todo = keys.uppercased().hasPrefix("TODO")
                return Entry(phrase: cmd.phrases[0], also: Array(cmd.phrases.dropFirst()), keys: keys.isEmpty || todo || keys.contains("{") ? [] : Step.keycaps(keys), detail: todo ? "Not set up yet" : "")
            }
        }
        var out = [Section(place: .anywhere, title: "Anywhere", about: "Chain them with commas: “open Chrome, new tab, search for cats”. Add “in” and an app’s name to run one there.", entries: entries(nil))]
        for app in Set(c.commands.compactMap(\.app)).sorted() {
            out.append(Section(place: .app(app), title: app, about: "Work when \(app) is in front, or with “in \(app)” at the end.", entries: entries(app)))
        }
        out.append(Section(place: .taught, title: "Your own", about: "Say “when I say focus time, do open Notion, mute”. Or, right after a miss, “teach that: new tab”.",
                           entries: pilot.learned.sorted { $0.key < $1.key }.map { Entry(phrase: $0.key, detail: $0.value.joined(separator: ", "), taught: true) }))
        out.append(Section(place: .macros, title: "Several at once", about: "One phrase, several commands.",
                           entries: c.macros.filter { pilot.learned[$0.key] == nil }.sorted { $0.key < $1.key }.map { Entry(phrase: $0.key, detail: $0.value.joined(separator: ", ")) }))
        out.append(Section(place: .sites, title: "Websites", about: "Open one by name, or search it: “search YouTube for lofi”.",
                           entries: (c.sites ?? [:]).keys.sorted().map { Entry(phrase: "open " + $0, detail: c.sites?[$0]?.search == nil ? "" : "or search \($0) for…") }))
        out.append(Section(place: .apps, title: "App names", about: "Any installed app works by its name. These have a second one.",
                           entries: c.apps.sorted { $0.key < $1.key }.map { Entry(phrase: "open " + $0.key, detail: $0.value) }))
        let profiles = Array(Set(Hands.chromeProfiles().map(\.key))).sorted()
        if !profiles.isEmpty { out.append(Section(place: .profiles, title: "Chrome profiles", about: "Opens a window in that profile.", entries: profiles.map { Entry(phrase: "switch to \($0) profile") })) }
        if let front {   // read once, when the window opens
            let menus = Screen.menus(of: front, budget: 0.5)
            if !menus.isEmpty { out.append(Section(place: .menus, title: "\(front)’s menus", about: "Any menu item, by its exact title.", entries: menus.map { Entry(phrase: $0.last ?? "", detail: $0.dropLast().joined(separator: " › ")) })) }
        }
        sections = out
    }
}

struct Phrasebook: View {
    enum Place: Hashable { case anywhere, app(String), taught, macros, sites, apps, profiles, menus }
    @ObservedObject var book: PhraseList
    @State var place = Place.anywhere
    @State var query = ""
    @FocusState private var focus: Field?
    private enum Field { case search, places }

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            places.frame(width: 214)
            VStack(alignment: .leading, spacing: 0) {
                search
                ScrollViewReader { scroll in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 30, pinnedViews: []) { ForEach(shown, id: \.place) { page($0) } }
                            .padding(.leading, 34).padding(.trailing, 40).padding(.top, 22).padding(.bottom, 50)
                            .id("top")
                    }
                    .onChange(of: place) { _ in scroll.scrollTo("top", anchor: .top) }
                }
            }
            .background(Color.paper)
        }
        .background(Color.ground)
        .foregroundColor(.ink)
        .ignoresSafeArea()
        .onAppear { focus = .search }
    }

    /// The chosen place, or everything that matches the search.
    private var shown: [PhraseList.Section] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return book.sections.filter { $0.place == place } }
        return book.sections.compactMap { s in
            var s = s
            if !s.title.lowercased().contains(q) { s.entries = s.entries.filter { ([$0.phrase, $0.detail] + $0.also).contains { $0.lowercased().contains(q) } } }
            return s.entries.isEmpty ? nil : s
        }
    }

    private var places: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("What can I say?").loud(23).fixedSize(horizontal: false, vertical: true).padding(.leading, 14).padding(.bottom, 14)
            ForEach(book.sections, id: \.place) { s in
                let on = s.place == place && query.isEmpty
                Button { choose(s.place) } label: {
                    HStack {
                        (on ? Text(s.title).loud(15) : Text(s.title).talk(15, 520)).lineLimit(1)
                        Spacer(minLength: 4)
                        Text("\(s.entries.count)").talk(12.5, 520).opacity(0.75)
                    }
                    .foregroundColor(on ? .ground : .ink)
                    .padding(.horizontal, 14).padding(.top, 5).padding(.bottom, 7)
                    .background { if on { tongueShape(6, 14).fill(Color.ink) } }
                    .contentShape(Rectangle())
                    .modifier(FocusRing(shape: tongueShape(8, 16)))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
            Spacer(minLength: 0)
        }
        .padding(.top, 46).padding(.horizontal, 12)
        .focusable()
        .focused($focus, equals: .places)
        .onMoveCommand { move in
            guard let i = book.sections.firstIndex(where: { $0.place == place }) else { return }
            let next = i + (move == .down ? 1 : move == .up ? -1 : 0)
            if book.sections.indices.contains(next) { choose(book.sections[next].place) }
        }
    }

    private func choose(_ p: Place) { query = ""; place = p }

    private var search: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").font(.system(size: 15, weight: .bold))
            TextField("Search every phrase", text: $query)
                .textFieldStyle(.plain)
                .font(Font(Voice.font(18, 520) as CTFont))
                .focused($focus, equals: .search)
                .accessibilityLabel("Search every phrase")
            if !query.isEmpty { Button("Clear") { query = "" }.buttonStyle(TongueButton(solid: false, size: 12)) }
        }
        .padding(.leading, 34).padding(.trailing, 24).padding(.top, 18).padding(.bottom, 14)
        .overlay(alignment: .bottom) { Rectangle().fill(Color.ink).frame(height: 2) }
    }

    @ViewBuilder private func page(_ s: PhraseList.Section) -> some View {
        VStack(alignment: .leading, spacing: 15) {
            VStack(alignment: .leading, spacing: 4) {
                Text(s.title).loud(30)
                Text(s.about).talk(15).foregroundColor(.reading).fixedSize(horizontal: false, vertical: true)
            }
            .padding(.bottom, 4)
            if s.entries.isEmpty { Text("Nothing yet.").talk(17, 520) }
            ForEach(s.entries) { row($0) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func row(_ e: PhraseList.Entry) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 16) {
            VStack(alignment: .leading, spacing: 3) {
                Blanks(phrase: e.phrase)
                if !e.also.isEmpty {
                    Text("or " + e.also.map(Self.plain).joined(separator: ", ")).talk(13.5).foregroundColor(.reading).opacity(0.85)
                        .lineLimit(query.isEmpty ? 2 : nil).fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 8)
            if !e.detail.isEmpty { Text(e.detail).talk(14, 500).foregroundColor(.reading).multilineTextAlignment(.trailing).frame(maxWidth: 280, alignment: .trailing) }
            HStack(spacing: 3) { ForEach(e.keys.indices, id: \.self) { Keycap(key: e.keys[$0], height: 24) } }
            if e.taught { Button("Forget") { book.forget(e) }.buttonStyle(TongueButton(solid: false, size: 13)).accessibilityLabel("Forget “\(e.phrase)”") }
        }
        .accessibilityElement(children: e.taught ? .contain : .combine)
    }

    static func plain(_ phrase: String) -> String { phrase.replacingOccurrences(of: "\\{\\w+\\}", with: "…", options: .regularExpression) }
}

/// A phrase with its slots as blanks to fill in: "open ____".
struct Blanks: View {
    let phrase: String
    private static let names = ["app": "an app", "site": "a website", "n": "a number", "url": "an address", "query": "anything", "text": "anything", "target": "its name or number",
                                "profile": "a profile", "folder": "a folder", "phrase": "words in the text"]
    var body: some View {
        Flow(gap: 6, rowGap: 2) {
            ForEach(Array(phrase.split(separator: " ").enumerated()), id: \.offset) { _, word in
                if word.hasPrefix("{") {
                    Text(Self.names[word.trimmingCharacters(in: CharacterSet(charactersIn: "{}"))] ?? "anything").quiet(18)
                        .padding(.horizontal, 10).padding(.bottom, 1)
                        .overlay(alignment: .bottom) { Rectangle().frame(height: 2) }
                } else { Text(word == "i" ? "I" : word).loud(20) }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Phrasebook.plain(phrase))
    }
}
