import SwiftUI

/// A sheet for choosing the Home Screen icon.
struct AppIconPicker: View {
    @State private var selected = AppIcon(alternateName: UIApplication.shared.alternateIconName)
    @State private var isFailureShown = false
    @Environment(\.dismiss) private var dismiss

    private let columns = Array(repeating: GridItem(.flexible(), alignment: .top), count: 3)

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: columns, spacing: 14) {
                    ForEach(AppIcon.allCases) { icon in
                        Button { select(icon) } label: {
                            AppIconOption(icon: icon, isSelected: icon == selected)
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(icon == selected ? .isSelected : [])
                    }
                }
                .padding(.horizontal)
                .padding(.bottom)
            }
            .navigationTitle("App Icon")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close) { dismiss() }
                }
            }
            .alert("Couldn't Change the Icon", isPresented: $isFailureShown) {} message: {
                Text("Please try again.")
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func select(_ icon: AppIcon) {
        guard icon != selected else { return }
        let previous = selected
        selected = icon
        Task {
            do {
                try await UIApplication.shared.setAlternateIconName(icon.alternateName)
            } catch {
                selected = previous
                isFailureShown = true
            }
        }
    }
}
