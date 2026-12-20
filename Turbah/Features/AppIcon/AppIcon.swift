import Foundation

/// The Home Screen icons to choose from. Raw values are the icon files' names, which iOS remembers, so
/// don't rename them. The icons themselves are drawn by `Tools/make_icons.py`.
enum AppIcon: String, CaseIterable, Identifiable {
    case indigo = "AppIcon"
    case night = "AppIconNight"
    case purple = "AppIconPurple"
    case green = "AppIconGreen"
    case teal = "AppIconTeal"
    case blue = "AppIconBlue"
    case maroon = "AppIconMaroon"
    case slate = "AppIconSlate"
    case cream = "AppIconCream"

    /// iOS uses nil for the app's main icon.
    init(alternateName: String?) {
        self = alternateName.flatMap(AppIcon.init(rawValue:)) ?? .indigo
    }

    var id: String { rawValue }

    var alternateName: String? {
        self == .indigo ? nil : rawValue
    }

    /// iOS can't show an app its own icon files, so each has a picture too.
    var previewName: String { "\(rawValue)Preview" }

    var title: LocalizedStringResource {
        switch self {
        case .indigo: "Indigo"
        case .night: "Night"
        case .purple: "Purple"
        case .green: "Green"
        case .teal: "Teal"
        case .blue: "Blue"
        case .maroon: "Maroon"
        case .slate: "Slate"
        case .cream: "Cream"
        }
    }
}
