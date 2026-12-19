import SwiftUI

/// A minimal shrine for the ziyarah sites: an onion dome on a plinth, split by a thin gap.
/// Sized to fill its frame like `KaabaGlyph`, so the two sit at the same visual weight.
nonisolated struct ShrineGlyph: Shape {
    func path(in rect: CGRect) -> Path {
        let side = min(rect.width, rect.height)
        let origin = CGPoint(x: rect.midX - side / 2, y: rect.midY - side / 2)
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: origin.x + x * side, y: origin.y + y * side)
        }
        func box(_ x0: CGFloat, _ y0: CGFloat, _ x1: CGFloat, _ y1: CGFloat) -> CGRect {
            CGRect(origin: point(x0, y0), size: CGSize(width: (x1 - x0) * side, height: (y1 - y0) * side))
        }

        // Onion dome: swells out past its base, then narrows to a point.
        let width: CGFloat = 0.84, base: CGFloat = 0.8, tip: CGFloat = 0.06
        let height = base - tip
        var dome = Path()
        dome.move(to: point(0.5 - width / 2, base))
        dome.addCurve(
            to: point(0.5, tip),
            control1: point(0.5 - width / 2 - width * 0.14, base - height * 0.62),
            control2: point(0.5 - width * 0.04, tip + height * 0.22)
        )
        dome.addCurve(
            to: point(0.5 + width / 2, base),
            control1: point(0.5 + width * 0.04, tip + height * 0.22),
            control2: point(0.5 + width / 2 + width * 0.14, base - height * 0.62)
        )
        dome.closeSubpath()

        let plinth = Path(roundedRect: box(0.04, 0.8, 0.96, 0.94), cornerRadius: side * 0.03)
        let gap = Path(box(0, 0.78, 1, 0.815))
        return dome.union(plinth).subtracting(gap)
    }
}

#Preview {
    ShrineGlyph()
        .fill(.qiblaAccent, style: FillStyle(eoFill: true))
        .frame(width: 120, height: 120)
    .padding()
    .background(.black)
}
