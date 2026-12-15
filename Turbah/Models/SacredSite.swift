import Foundation

/// A place the user can face. The Ka'ba (the Qibla) is the default; the rest are sites of
/// ziyarah that some users like to face when reciting a ziyarah from afar.
nonisolated enum SacredSite: String, CaseIterable, Identifiable, Sendable {
    case kaaba
    case prophetsMosque
    case aqsa
    case baqi
    case imamAli
    case imamHussain
    case imamRidha
    case askariyain
    case masuma
    case zainab

    var id: String { rawValue }

    /// Sites other than the Ka'ba, in the order they appear in menus.
    static let ziyarahSites: [SacredSite] = allCases.filter { $0 != .kaaba }

    var coordinate: GeoCoordinate {
        switch self {
        case .kaaba:          GeoCoordinate(latitude: 21.422487, longitude: 39.826206)
        case .prophetsMosque: GeoCoordinate(latitude: 24.467210, longitude: 39.611110)
        case .aqsa:           GeoCoordinate(latitude: 31.776172, longitude: 35.235825)
        case .baqi:           GeoCoordinate(latitude: 24.467196, longitude: 39.615326)
        case .imamAli:        GeoCoordinate(latitude: 31.995882, longitude: 44.314644)
        case .imamHussain:    GeoCoordinate(latitude: 32.616487, longitude: 44.032431)
        case .imamRidha:      GeoCoordinate(latitude: 36.287825, longitude: 59.615547)
        case .askariyain:     GeoCoordinate(latitude: 34.198780, longitude: 43.873380)
        case .masuma:         GeoCoordinate(latitude: 34.641772, longitude: 50.878990)
        case .zainab:         GeoCoordinate(latitude: 33.444303, longitude: 36.340989)
        }
    }

    var name: LocalizedStringResource {
        switch self {
        case .kaaba:          "Ka'ba"
        case .prophetsMosque: "Masjid al-Nabawi"
        case .aqsa:           "Masjid al-Aqsa"
        case .baqi:           "Al-Baqi'"
        case .imamAli:        "Imam Ali Shrine"
        case .imamHussain:    "Imam Hussain Shrine"
        case .imamRidha:      "Imam al-Ridha Shrine"
        case .askariyain:     "Al-Askariyain Shrine"
        case .masuma:         "Sayyida Ma'suma Shrine"
        case .zainab:         "Sayyida Zainab Shrine"
        }
    }

    var city: LocalizedStringResource {
        switch self {
        case .kaaba:          "Makkah"
        case .prophetsMosque: "Madinah"
        case .aqsa:           "Al-Quds"
        case .baqi:           "Madinah"
        case .imamAli:        "Najaf"
        case .imamHussain:    "Karbala"
        case .imamRidha:      "Mashhad"
        case .askariyain:     "Samarra"
        case .masuma:         "Qom"
        case .zainab:         "Damascus"
        }
    }

    /// The direction label used in headings, e.g. "Qibla" for the Ka'ba.
    var directionTitle: LocalizedStringResource {
        self == .kaaba ? "Qibla" : name
    }
}
