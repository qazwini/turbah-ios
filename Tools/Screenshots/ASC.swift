// Minimal App Store Connect API client for the screenshot tools: signs a JWT with the API key
// and sends JSON requests.
//
// Needs ASC_KEY_ID and ASC_ISSUER_ID in the environment, and the key at
// ~/.appstoreconnect/private_keys/AuthKey_<ASC_KEY_ID>.p8.
import CryptoKit
import Foundation

enum ASC {
    static let environment = ProcessInfo.processInfo.environment

    static func token() throws -> String {
        guard let keyID = environment["ASC_KEY_ID"], let issuer = environment["ASC_ISSUER_ID"] else {
            throw Failure("Set ASC_KEY_ID and ASC_ISSUER_ID.")
        }
        let path = FileManager.default.homeDirectoryForCurrentUser
            .appending(path: ".appstoreconnect/private_keys/AuthKey_\(keyID).p8")
        let pem = try String(contentsOf: path, encoding: .utf8)
        let key = try P256.Signing.PrivateKey(pemRepresentation: pem)
        let now = Int(Date.now.timeIntervalSince1970)
        let header = try JSONSerialization.data(withJSONObject: ["alg": "ES256", "kid": keyID, "typ": "JWT"])
        let claims = try JSONSerialization.data(withJSONObject: [
            "iss": issuer, "iat": now, "exp": now + 1200, "aud": "appstoreconnect-v1",
        ] as [String: Any])
        let signingInput = base64URL(header) + "." + base64URL(claims)
        let signature = try key.signature(for: Data(signingInput.utf8)).rawRepresentation
        return signingInput + "." + base64URL(signature)
    }

    static func base64URL(_ data: Data) -> String {
        data.base64EncodedString()
            .replacing("+", with: "-").replacing("/", with: "_").replacing("=", with: "")
    }

    @discardableResult
    static func request(_ method: String, _ path: String, body: [String: Any]? = nil) async throws -> [String: Any] {
        let url = path.hasPrefix("http") ? URL(string: path)! : URL(string: "https://api.appstoreconnect.apple.com" + path)!
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("Bearer \(try token())", forHTTPHeaderField: "Authorization")
        if let body {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
        }
        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else {
            throw Failure("\(method) \(path) → \(status): \(String(decoding: data, as: UTF8.self))")
        }
        guard !data.isEmpty else { return [:] }
        return (try JSONSerialization.jsonObject(with: data) as? [String: Any]) ?? [:]
    }

    static func items(_ response: [String: Any]) -> [[String: Any]] {
        response["data"] as? [[String: Any]] ?? []
    }

    struct Failure: Error, CustomStringConvertible {
        let description: String
        init(_ description: String) { self.description = description }
    }
}

extension Dictionary where Key == String, Value == Any {
    var id: String { self["id"] as? String ?? "" }
    var attributes: [String: Any] { self["attributes"] as? [String: Any] ?? [:] }
}
