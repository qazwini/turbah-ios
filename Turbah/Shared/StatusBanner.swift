import SwiftUI

/// A compact Liquid Glass capsule for transient hints, such as "Compass needs calibration".
struct StatusBanner: View {
    let title: LocalizedStringResource
    let message: LocalizedStringResource?
    let systemImage: String
    var tint: Color = .yellow

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: systemImage)
                .font(.title3)
                .foregroundStyle(tint)
                .symbolEffect(.pulse, options: .repeating)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline)
                    .bold()
                if let message {
                    Text(message)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .glassEffect(.regular, in: .rect(cornerRadius: 22))
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    StatusBanner(
        title: "Compass needs calibration",
        message: "Move your iPhone in a figure 8, away from metal.",
        systemImage: "exclamationmark.triangle.fill"
    )
    .padding()
    .background(.black)
}
