import SwiftUI

/// One icon in the picker: its picture, ringed when it's the current icon, and its name.
struct AppIconOption: View {
    let icon: AppIcon
    let isSelected: Bool

    var body: some View {
        VStack(spacing: 4) {
            Image(icon.previewName)
                .resizable()
                .scaledToFit()
                .frame(width: 76)
                .padding(5)
                .overlay {
                    RoundedRectangle(cornerRadius: 23, style: .continuous)
                        .strokeBorder(.primary, lineWidth: 2.5)
                        .opacity(isSelected ? 1 : 0)
                }
                .accessibilityHidden(true)
            Text(icon.title)
                .font(.footnote)
                .bold(isSelected)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .contentShape(.rect)
    }
}
