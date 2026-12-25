// The voice line: one stroke whose thickness is how loud you are, growing from left to right as you speak.
import SwiftUI

struct VoiceLine: Shape {
    /// Loudness from 0 (the room) to 1, about 47 a second.
    var levels: [Float]
    /// Points per level. Once the line is as wide as the space, it's squeezed so the whole sentence stays in view.
    var pace: CGFloat = 2.4

    func path(in r: CGRect) -> Path {
        let thin: CGFloat = 3
        guard levels.count > 1 else { return Path(ellipseIn: CGRect(x: r.minX, y: r.midY - 4, width: 8, height: 8)) }   // where the line begins
        let dx = min(pace, r.width / CGFloat(levels.count - 1))
        // drops off slower than it rises, like a voice, so it reads as one stroke and not as noise
        var held: Float = 0
        let half = levels.map { v -> CGFloat in
            held = max(v, held * 0.8)
            return (thin + (r.height - thin) * CGFloat(min(1, held))) / 2
        }
        let soft = half.indices.map { i in (half[max(0, i - 1)] + 2 * half[i] + half[min(half.count - 1, i + 1)]) / 4 }
        let top = soft.enumerated().map { CGPoint(x: r.minX + CGFloat($0.offset) * dx, y: r.midY - $0.element) }
        let bottom = soft.enumerated().reversed().map { CGPoint(x: r.minX + CGFloat($0.offset) * dx, y: r.midY + $0.element) }
        return Path { p in
            p.move(to: top[0])
            curve(&p, top)
            p.addQuadCurve(to: bottom[0], control: CGPoint(x: top.last!.x + soft.last!, y: r.midY))   // a round end
            curve(&p, bottom)
            p.addQuadCurve(to: top[0], control: CGPoint(x: r.minX - soft[0], y: r.midY))
        }
    }

    /// Through the middle of each pair of points, with the points as handles.
    private func curve(_ p: inout Path, _ pts: [CGPoint]) {
        for i in 1..<pts.count {
            p.addQuadCurve(to: CGPoint(x: (pts[i - 1].x + pts[i].x) / 2, y: (pts[i - 1].y + pts[i].y) / 2), control: pts[i - 1])
        }
        p.addLine(to: pts.last!)
    }
}
