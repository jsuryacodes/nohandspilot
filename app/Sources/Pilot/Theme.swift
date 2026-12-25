// Theme: the "Out loud" design system in code. docs/design/system.md says what each of these means.
import AppKit
import SwiftUI

extension NSColor {
    fileprivate convenience init(_ hex: Int) {
        self.init(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: 1)
    }
    static let tongue = NSColor(0xFF8FA6)
    static let throat = NSColor(0x2B0511)
    /// One colour in light mode, another in dark mode.
    fileprivate static func role(_ light: Int, _ dark: Int) -> NSColor {
        NSColor(name: nil) { $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? NSColor(dark) : NSColor(light) }
    }
}

extension Color {
    // States. The ink on these is always throat, in both modes.
    static let tongue = Color(nsColor: .tongue)                      // Pilot hears you, or has heard you
    static let tongueLight = Color(nsColor: NSColor(0xFFB3C2))       // a part waiting its turn
    static let mint = Color(nsColor: NSColor(0x5FE3B1))              // done
    static let gold = Color(nsColor: NSColor(0xFFC93D))              // it needs you
    static let throat = Color(nsColor: .throat)
    // Roles, for windows. These swap with the Mac's appearance.
    static let ground = Color(nsColor: .role(0xFFDFE5, 0x2B0511))
    static let paper = Color(nsColor: .role(0xFFFFFF, 0x3A0918))
    static let ink = Color(nsColor: .role(0x2B0511, 0xFF8FA6))       // headings, lines, controls
    static let reading = Color(nsColor: .role(0x2B0511, 0xFFDFE5))   // long text
}

/// Commissioner, the one typeface. FLAR and VOLM open the letters like a mouth as they get louder.
enum Voice {
    /// From the app's Resources; run from a checkout (swift run, tests), from app/Resources.
    private static let registered: Bool = {
        let url = Bundle.main.url(forResource: "Commissioner", withExtension: "ttf")
            ?? URL(fileURLWithPath: "Resources/Fonts/Commissioner.ttf")
        return CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
    }()
    private static let axis = { (tag: String) in tag.utf8.reduce(0) { $0 << 8 | Int($1) } }
    private static let wght = axis("wght"), flar = axis("FLAR"), volm = axis("VOLM")
    private static var cache: [String: NSFont] = [:]   // main thread only, like everything drawn

    /// The file's default instance is Thin, so the weight is always given.
    static func font(_ size: CGFloat, _ weight: CGFloat, open: CGFloat = 0) -> NSFont {
        let key = "\(size) \(weight) \(open)"
        if let hit = cache[key] { return hit }
        let d = NSFontDescriptor(fontAttributes: [.name: "Commissioner-Thin", .variation: [wght: weight, flar: open, volm: open]])
        let f = (registered ? NSFont(descriptor: d, size: size) : nil) ?? .systemFont(ofSize: size, weight: weight > 700 ? .black : weight < 400 ? .light : .regular)
        if cache.count > 400 { cache = [:] }
        cache[key] = f
        return f
    }
    static func loud(_ size: CGFloat) -> NSFont { font(size, 900, open: 100) }
    static func quiet(_ size: CGFloat) -> NSFont { font(size, size < 40 ? 350 : 200) }
    /// Big loud type sits closer together; small type doesn't.
    static func tracking(_ size: CGFloat) -> CGFloat { size * (size >= 64 ? -0.028 : size >= 32 ? -0.02 : size >= 20 ? -0.01 : 0) }

    static func width(_ text: String, _ font: NSFont) -> CGFloat {
        NSAttributedString(string: text, attributes: [.font: font, .kern: tracking(font.pointSize)]).size().width
    }
}

extension Text {
    /// Words Pilot used, headlines, buttons, numbers.
    func loud(_ size: CGFloat) -> Text { font(Font(Voice.loud(size) as CTFont)).tracking(Voice.tracking(size)) }
    /// Words it skipped.
    func quiet(_ size: CGFloat) -> Text { font(Font(Voice.quiet(size) as CTFont)).tracking(Voice.tracking(size)) }
    /// Everything you read.
    func talk(_ size: CGFloat, _ weight: CGFloat = 450) -> Text { font(Font(Voice.font(size, weight) as CTFont)) }
}

extension View {
    /// Its own colour, or whatever ink it's already in.
    @ViewBuilder func tinted(_ color: Color?) -> some View { if let color { foregroundColor(color) } else { self } }
}

/// The tongue: square-ish at the top, round at the bottom, as if it hangs from something.
func tongueShape(_ top: CGFloat, _ bottom: CGFloat) -> UnevenRoundedRectangle {
    UnevenRoundedRectangle(topLeadingRadius: top, bottomLeadingRadius: bottom, bottomTrailingRadius: bottom, topTrailingRadius: top, style: .continuous)
}

/// The tick for "done". Drawn, so it matches the type's weight.
struct Tick: Shape {
    func path(in r: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: r.minX + r.width * 0.08, y: r.minY + r.height * 0.55))
            p.addLine(to: CGPoint(x: r.minX + r.width * 0.36, y: r.minY + r.height * 0.86))
            p.addLine(to: CGPoint(x: r.minX + r.width * 0.92, y: r.minY + r.height * 0.14))
        }
    }
    static func mark(_ size: CGFloat) -> some View {
        Tick().stroke(style: StrokeStyle(lineWidth: size * 0.19, lineCap: .round, lineJoin: .round)).frame(width: size, height: size)
    }
}

/// A key on a keyboard. Its thick bottom edge goes flat while it's pressed.
struct Keycap: View {
    let key: String
    var pressed = false
    var height: CGFloat = 26
    var ground = Color.mint   // shows through the letter of a pressed key

    var body: some View {
        let glyph = key.count == 1 && key.unicodeScalars.allSatisfy { !$0.isASCII }   // ⌘ ⇧ ⌥ ⌃ ↩ aren't in Commissioner
        let shape = tongueShape(height * 0.24, height * 0.32)
        (glyph ? Text(key).font(.system(size: height * 0.54, weight: .semibold)) : Text(key).talk(height * 0.54, 650))
            .tinted(pressed ? ground : nil)
            .padding(.horizontal, height * 0.24)
            .frame(minWidth: height, minHeight: height - (pressed ? 0 : 2))
            .background { if pressed { shape.fill() } }
            .overlay { if !pressed { shape.strokeBorder(lineWidth: 1.75) } }
            .overlay(alignment: .bottom) {   // the thicker bottom edge
                if !pressed { shape.strokeBorder(lineWidth: 1.75).mask(alignment: .bottom) { Rectangle().frame(height: height * 0.34) }.offset(y: 2) }
            }
            .offset(y: pressed ? 2 : 0)
            .padding(.bottom, 2)
    }
}

/// Left to right, then the next row: the parts of a sentence, or the words of a part.
struct Flow: Layout {
    var gap: CGFloat
    var rowGap: CGFloat

    struct Row { var items: [(index: Int, size: CGSize)] = [], width: CGFloat = 0, height: CGFloat = 0 }

    func rows(_ subviews: Subviews, _ width: CGFloat) -> [Row] {
        var rows: [Row] = []
        for (i, v) in subviews.enumerated() {
            var size = v.sizeThatFits(.unspecified)
            if size.width > width { size = v.sizeThatFits(ProposedViewSize(width: width, height: nil)) }
            if let last = rows.last, last.width + gap + size.width <= width + 0.5 {
                rows[rows.count - 1].items.append((i, size))
                rows[rows.count - 1].width += gap + size.width
                rows[rows.count - 1].height = max(last.height, size.height)
            } else { rows.append(Row(items: [(i, size)], width: size.width, height: size.height)) }
        }
        return rows
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = rows(subviews, proposal.width ?? .infinity)
        return CGSize(width: rows.map(\.width).max() ?? 0, height: rows.map(\.height).reduce(0, +) + rowGap * CGFloat(max(0, rows.count - 1)))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in rows(subviews, bounds.width) {
            var x = bounds.minX
            for (i, size) in row.items {   // the same height along a row
                subviews[i].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(width: size.width, height: row.height))
                x += size.width + gap
            }
            y += row.height + rowGap
        }
    }
}

/// As wide as its content wants to be, up to `width`; past that it wraps. (A plain `frame(maxWidth:)` measures the height of
/// one long row, and what wrapped falls out of the bottom.)
struct UpTo: Layout {
    var width: CGFloat
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let free = subviews[0].sizeThatFits(.unspecified)
        return free.width <= width ? free : subviews[0].sizeThatFits(ProposedViewSize(width: width, height: nil))
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews[0].place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}

/// The keyboard's place, in the ink of whatever it's on. The Mac's own ring is the accent colour, which can vanish on a
/// coloured ground.
struct FocusRing<S: InsettableShape>: ViewModifier {
    let shape: S
    var ink = Color.ink
    @Environment(\.isFocused) private var focused

    @ViewBuilder func body(content: Content) -> some View {
        let ringed = content.overlay { if focused { shape.strokeBorder(ink, lineWidth: 2).padding(-4) } }
        if #available(macOS 14, *) { ringed.focusEffectDisabled() } else { ringed }
    }
}

/// Buttons hang too. Solid for the one thing to do, a line for the rest.
struct TongueButton: ButtonStyle {
    var solid = true
    var ink = Color.ink, on = Color.ground
    var size: CGFloat = 15
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {   // on tongue, mint and gold, pass ink: .throat
        let shape = tongueShape(size * 0.5, size * 1.15)
        configuration.label
            .font(Font(Voice.loud(size) as CTFont))
            .foregroundColor(solid ? on : ink)
            .padding(.horizontal, size * 1.15)
            .padding(.top, size * 0.56).padding(.bottom, size * 0.66)
            .background { if solid { shape.fill(ink) } else { shape.strokeBorder(ink, lineWidth: 2) } }
            .contentShape(shape)
            .modifier(FocusRing(shape: tongueShape(size * 0.5 + 4, size * 1.15 + 4), ink: ink))
            .opacity(enabled ? configuration.isPressed ? 0.75 : 1 : 0.4)
    }
}
