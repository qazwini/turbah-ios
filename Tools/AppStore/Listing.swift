// Sets a version's App Store listing text from Tools/AppStore/listing.json: name, subtitle and
// privacy policy URL on the app info, and description, keywords, What's New and URLs on the
// version. Creates a locale's listing if it doesn't exist yet; skips locales App Store Connect
// doesn't support.
//
// Usage (see Tools/upload_listing.sh): Listing <version> <path to listing.json>
import Foundation

@main
struct Listing {
    static let bundleID = "com.MMQ.Turbah"

    static func main() async {
        do {
            try await run(Array(CommandLine.arguments.dropFirst()))
        } catch {
            FileHandle.standardError.write(Data("\(error)\n".utf8))
            exit(1)
        }
    }

    static func run(_ arguments: [String]) async throws {
        guard arguments.count == 2 else { throw ASC.Failure("Usage: Listing <version> <listing.json>") }
        let document = try JSONSerialization.jsonObject(with: Data(contentsOf: URL(filePath: arguments[1]))) as? [String: Any] ?? [:]
        let common = document["common"] as? [String: String] ?? [:]
        let locales = document["locales"] as? [String: [String: String]] ?? [:]

        guard let app = ASC.items(try await ASC.request("GET", "/v1/apps?filter[bundleId]=\(bundleID)")).first else {
            throw ASC.Failure("No app with bundle ID \(bundleID).")
        }
        guard let version = ASC.items(try await ASC.request(
            "GET", "/v1/apps/\(app.id)/appStoreVersions?filter[versionString]=\(arguments[0])&filter[platform]=IOS"
        )).first else { throw ASC.Failure("No version \(arguments[0]).") }
        // The app info being prepared alongside the new version is the editable one; the live
        // one reports READY_FOR_SALE or READY_FOR_DISTRIBUTION.
        guard let appInfo = ASC.items(try await ASC.request("GET", "/v1/apps/\(app.id)/appInfos"))
            .first(where: { info in
                ["state", "appStoreState"].allSatisfy { !((info.attributes[$0] as? String) ?? "").hasPrefix("READY_FOR") }
            })
        else { throw ASC.Failure("No editable app info; is a version being prepared?") }

        let infoLocalizations = ASC.items(try await ASC.request("GET", "/v1/appInfos/\(appInfo.id)/appInfoLocalizations"))
        let versionLocalizations = ASC.items(try await ASC.request(
            "GET", "/v1/appStoreVersions/\(version.id)/appStoreVersionLocalizations"
        ))

        for (locale, text) in locales.sorted(by: { $0.key < $1.key }) {
            do {
                try await upsert(
                    type: "appInfoLocalizations",
                    existing: infoLocalizations.first { $0.attributes["locale"] as? String == locale },
                    attributes: [
                        "name": text["name"], "subtitle": text["subtitle"],
                        "privacyPolicyUrl": common["privacyPolicyUrl"],
                    ].compactMapValues { $0 },
                    locale: locale,
                    parent: ("appInfo", "appInfos", appInfo.id)
                )
                try await upsert(
                    type: "appStoreVersionLocalizations",
                    existing: versionLocalizations.first { $0.attributes["locale"] as? String == locale },
                    attributes: [
                        "description": text["description"], "keywords": text["keywords"],
                        "whatsNew": text["whatsNew"], "promotionalText": text["promotionalText"],
                        "supportUrl": common["supportUrl"], "marketingUrl": common["marketingUrl"],
                    ].compactMapValues { $0 },
                    locale: locale,
                    parent: ("appStoreVersion", "appStoreVersions", version.id)
                )
                print("\(locale): updated")
            } catch {
                print("\(locale): skipped (\(error))")
            }
        }
    }

    /// Updates a localization, or creates it with the locale when it doesn't exist.
    static func upsert(
        type: String,
        existing: [String: Any]?,
        attributes: [String: String],
        locale: String,
        parent: (relationship: String, type: String, id: String)
    ) async throws {
        if let existing {
            try await ASC.request("PATCH", "/v1/\(type)/\(existing.id)", body: ["data": [
                "type": type, "id": existing.id, "attributes": attributes,
            ]])
        } else {
            var created = attributes
            created["locale"] = locale
            try await ASC.request("POST", "/v1/\(type)", body: ["data": [
                "type": type,
                "attributes": created,
                "relationships": [parent.relationship: ["data": ["type": parent.type, "id": parent.id]]],
            ]])
        }
    }
}
