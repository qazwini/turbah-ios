import SwiftUI

/// The glyph for a site: the Ka'ba for the Qibla, a shrine for every ziyarah site.
nonisolated struct SiteGlyph: Shape {
    let site: SacredSite

    func path(in rect: CGRect) -> Path {
        site == .kaaba ? KaabaGlyph().path(in: rect) : ShrineGlyph().path(in: rect)
    }
}
