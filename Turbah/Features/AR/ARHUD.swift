import SwiftUI

/// The guidance drawn over the AR camera: the edge arrow, the status card and Place Again.
struct ARHUD: View {
    let guidance: ARGuidance
    let site: SacredSite
    let isCoachingActive: Bool
    let isPlaced: Bool
    let onPlaceAgain: () -> Void

    var body: some View {
        Color.clear
            .overlay {
                if let turnRight = guidance.edgeArrowPointsRight, !isCoachingActive {
                    AREdgeIndicator(turnRight: turnRight)
                        .transition(.opacity.combined(with: .scale(scale: 0.8)))
                }
            }
            .overlay(alignment: .bottom) {
                if !isCoachingActive {
                    HStack(alignment: .bottom, spacing: 12) {
                        ARStatusCard(guidance: guidance, site: site)
                        if isPlaced {
                            Button("Place Again", systemImage: "arrow.counterclockwise", action: onPlaceAgain)
                                .labelStyle(.iconOnly)
                                .font(.title3)
                                .buttonStyle(.glass)
                                .buttonBorderShape(.circle)
                                .controlSize(.large)
                                .transition(.scale.combined(with: .opacity))
                        }
                    }
                    .padding()
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
    }
}
