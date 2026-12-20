#if DEBUG
import SwiftUI
import UIKit

/// The AR tab as it looks in use, staged over a floor photo for App Store screenshots.
struct ARStagedView: View {
    let stage: ARScreenshotStage
    let site: SacredSite

    var body: some View {
        ZStack {
            FloorPhoto()
            // A bright floor washes out the toolbar; a real camera image varies, but a staged
            // one should read cleanly, so darken it toward the top.
            LinearGradient(
                stops: [.init(color: .black.opacity(0.55), location: 0), .init(color: .black.opacity(0.15), location: 0.3)],
                startPoint: .top,
                endPoint: .bottom
            )
            ARStagedScene(stage: stage)
        }
        .ignoresSafeArea()
        .overlay {
            ARHUD(guidance: stage.guidance, site: site, isCoachingActive: false, isPlaced: stage == .placed) {}
        }
    }
}

/// The photo standing in for the camera feed, or a dark floor if none was given.
private struct FloorPhoto: View {
    var body: some View {
        if let path = ARScreenshotStage.floorPhotoPath, let image = UIImage(contentsOfFile: path) {
            Color.clear
                .overlay {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                }
                .clipped()
        } else {
            LinearGradient(colors: [.gray, .black], startPoint: .top, endPoint: .bottom)
        }
    }
}
#endif
