import SwiftUI

/// A minimal Ka'ba: a slightly rounded cube face with the gold band (hizam) and the door cut out.
/// Filled with even-odd so the band and door show whatever is behind the glyph.
nonisolated struct KaabaGlyph: Shape {
    func path(in rect: CGRect) -> Path {
        let side = min(rect.width, rect.height)
        let square = CGRect(
            x: rect.midX - side / 2,
            y: rect.midY - side / 2,
            width: side,
            height: side
        )
        var path = Path()
        path.addRoundedRect(in: square, cornerSize: CGSize(width: side * 0.08, height: side * 0.08))

        let band = CGRect(
            x: square.minX,
            y: square.minY + side * 0.24,
            width: side,
            height: side * 0.1
        )
        path.addRect(band)

        let door = CGRect(
            x: square.minX + side * 0.62,
            y: square.minY + side * 0.5,
            width: side * 0.16,
            height: side * 0.3
        )
        path.addRoundedRect(in: door, cornerSize: CGSize(width: side * 0.02, height: side * 0.02))
        return path
    }
}

#Preview {
    KaabaGlyph()
        .fill(.qiblaAccent, style: FillStyle(eoFill: true))
        .frame(width: 120, height: 120)
        .padding()
        .background(.black)
}
