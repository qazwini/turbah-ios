import SwiftUI

/// A glass chevron at the left or right edge of the screen pointing toward an off-screen turbah.
struct AREdgeIndicator: View {
    let turnRight: Bool

    var body: some View {
        Image(systemName: turnRight ? "chevron.right" : "chevron.left")
            .font(.title)
            .bold()
            .foregroundStyle(.qiblaAccent)
            .symbolEffect(.wiggle.byLayer, options: .repeat(.periodic(delay: 1.2)))
            .padding()
            .glassEffect(.regular, in: .circle)
            .frame(maxWidth: .infinity, alignment: turnRight ? .trailing : .leading)
            .padding(.horizontal)
            // Left and right here are physical directions, so don't mirror in right-to-left
            // languages.
            .environment(\.layoutDirection, .leftToRight)
            .accessibilityLabel(turnRight ? "Turbah is to your right" : "Turbah is to your left")
    }
}
