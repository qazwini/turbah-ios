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
