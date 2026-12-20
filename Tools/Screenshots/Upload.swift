// Replaces the screenshots in one of a version's listings in App Store Connect with the
// generated ones. Every slot in the listing is cleared first, including sizes these tools don't
// make, so old screenshots never show beside new ones.
//
// Usage (see Tools/upload_screenshots.sh): Upload <version> <locale> <display type>=<folder> ...
// for example 2.0 en-US APP_IPHONE_67="Tools/Screenshots/Output/en/iPhone 18 Pro Max"
import CryptoKit
import Foundation

@main
struct Upload {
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
        guard arguments.count >= 2 else { throw ASC.Failure("Usage: Upload <version> <locale> TYPE=folder ...") }
        let (versionString, locale) = (arguments[0], arguments[1])
        guard let app = ASC.items(try await ASC.request("GET", "/v1/apps?filter[bundleId]=\(bundleID)")).first else {
            throw ASC.Failure("No app with bundle ID \(bundleID).")
        }
        guard let version = ASC.items(try await ASC.request(
            "GET", "/v1/apps/\(app.id)/appStoreVersions?filter[versionString]=\(versionString)&filter[platform]=IOS"
        )).first else { throw ASC.Failure("No version \(versionString).") }
        guard let localization = ASC.items(try await ASC.request(
            "GET", "/v1/appStoreVersions/\(version.id)/appStoreVersionLocalizations"
        )).first(where: { $0.attributes["locale"] as? String == locale }) else {
            throw ASC.Failure("Version \(versionString) has no \(locale) listing.")
        }
        let sets = ASC.items(try await ASC.request(
            "GET", "/v1/appStoreVersionLocalizations/\(localization.id)/appScreenshotSets"
        ))
        for set in sets {
            for screenshot in ASC.items(try await ASC.request("GET", "/v1/appScreenshotSets/\(set.id)/appScreenshots")) {
                try await ASC.request("DELETE", "/v1/appScreenshots/\(screenshot.id)")
            }
        }
        print("\(locale): cleared old screenshots")

        for pair in arguments.dropFirst(2) {
            let parts = pair.split(separator: "=", maxSplits: 1).map(String.init)
            guard parts.count == 2 else { throw ASC.Failure("Expected TYPE=folder, got \(pair)") }
            let (displayType, folder) = (parts[0], parts[1])
            let setID: String
            if let existing = sets.first(where: { $0.attributes["screenshotDisplayType"] as? String == displayType }) {
                setID = existing.id
            } else {
                setID = try await ASC.request("POST", "/v1/appScreenshotSets", body: ["data": [
                    "type": "appScreenshotSets",
                    "attributes": ["screenshotDisplayType": displayType],
                    "relationships": ["appStoreVersionLocalization": ["data": [
                        "type": "appStoreVersionLocalizations", "id": localization.id,
                    ]]],
                ]])["data"].map { ($0 as? [String: Any])?.id ?? "" } ?? ""
            }
            let files = try FileManager.default.contentsOfDirectory(atPath: folder)
                .filter { $0.hasSuffix(".png") }
                .sorted()
            print("\(displayType): \(files.count) screenshots")
            for file in files {
                try await upload(URL(filePath: folder).appending(path: file), toSet: setID)
                print("  \(file)")
            }
        }
    }

    static func upload(_ file: URL, toSet setID: String) async throws {
        let data = try Data(contentsOf: file)
        let reserved = try await ASC.request("POST", "/v1/appScreenshots", body: ["data": [
            "type": "appScreenshots",
            "attributes": ["fileName": file.lastPathComponent, "fileSize": data.count],
            "relationships": ["appScreenshotSet": ["data": ["type": "appScreenshotSets", "id": setID]]],
        ]])
        guard let screenshot = reserved["data"] as? [String: Any],
              let operations = screenshot.attributes["uploadOperations"] as? [[String: Any]]
        else { throw ASC.Failure("No upload operations for \(file.lastPathComponent).") }

        for operation in operations {
            guard let url = (operation["url"] as? String).flatMap(URL.init(string:)),
                  let offset = operation["offset"] as? Int, let length = operation["length"] as? Int
            else { continue }
            var request = URLRequest(url: url)
            request.httpMethod = operation["method"] as? String ?? "PUT"
            for header in operation["requestHeaders"] as? [[String: String]] ?? [] {
                if let name = header["name"], let value = header["value"] {
                    request.setValue(value, forHTTPHeaderField: name)
                }
            }
            let (_, response) = try await URLSession.shared.upload(for: request, from: data.subdata(in: offset..<offset + length))
            guard let status = (response as? HTTPURLResponse)?.statusCode, (200..<300).contains(status) else {
                throw ASC.Failure("Upload of \(file.lastPathComponent) failed.")
            }
        }

        let checksum = Insecure.MD5.hash(data: data).map { String(format: "%02x", $0) }.joined()
        try await ASC.request("PATCH", "/v1/appScreenshots/\(screenshot.id)", body: ["data": [
            "type": "appScreenshots", "id": screenshot.id,
            "attributes": ["uploaded": true, "sourceFileChecksum": checksum],
        ]])
    }
}
