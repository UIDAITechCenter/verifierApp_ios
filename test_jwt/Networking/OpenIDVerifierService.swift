//
//  OpenIDVerifierService.swift
//  test_jwt
//
//  OpenID4VP same-device (app-to-app) verifier calls:
//  1. POST create-request (fields + redirect_uri) → app_link for Pehchaan
//  2. Pehchaan returns to redirect_uri?response_code=…
//  3. GET result?response_code=… → verified fields
//

import Foundation

enum OpenIDVerifierConfig {
    static let baseURL = "https://pehchaanstage.uidai.gov.in/samvaad/openid"
    static let acrValues = "urn:uidai:acr:face"
    /// Universal link Pehchaan opens to return here (no custom URL scheme).
    /// The AASA on this domain routes `/openid/app/return*` to this app
    /// (applinks entitlement). Must be on the backend's redirect_uri allowlist.
    /// (The website uses `/openid/web/return`, which is not in the AASA.)
    static let redirectURI = "https://verifier-server-iota.vercel.app/openid/app/return"
    /// Host and path of `redirectURI`, used to recognise the return URL.
    static let returnHost = "verifier-server-iota.vercel.app"
    static let returnPath = "/openid/app/return"
    /// Claim names the backend accepts in create-request `fields`.
    static let supportedFields: Set<String> = [
        "ResidentName", "Dob", "Gender", "MaskedUID", "ResidentImage",
        "Address", "Mobile", "Email", "RegionalAddress", "AgeAbove18"
    ]
}

/// Result returned by GET /result — verified fields, or the failure Pehchaan reported.
struct OpenIDVerificationResult {
    struct Failure {
        let error: String          // e.g. access_denied
        let description: String?   // e.g. Face authentication failed due to mismatch…
        let code: String?          // UIDAI code, e.g. 304
    }

    /// Verified claims plus any backend metadata (empty on failure).
    let fields: [String: Any]
    let transactionId: String?
    /// Set when Pehchaan reported an error instead of sharing.
    let failure: Failure?
}

enum OpenIDVerifierError: Error {
    case network(String)
    case invalidResponse(status: Int)
    case server(String)
    case missingAppLink

    var message: String {
        switch self {
        case .network(let message): return message
        case .invalidResponse(let status): return "Invalid response (HTTP \(status))"
        case .server(let message): return message
        case .missingAppLink: return "No app_link / request_uri in response"
        }
    }
}

final class OpenIDVerifierService {

    static let shared = OpenIDVerifierService()
    private init() {}

    // MARK: - Fields

    /// Splits the selected fields into those the backend supports and the rest.
    func partition(fields: [String]) -> (supported: [String], skipped: [String]) {
        let supported = fields.filter { OpenIDVerifierConfig.supportedFields.contains($0) }
        let skipped = fields.filter { !OpenIDVerifierConfig.supportedFields.contains($0) }
        return (supported, skipped)
    }

    // MARK: - Create request

    /// Links that open the Aadhaar App for one request.
    struct AppLinks {
        /// `openid4vp://?client_id=…&request_uri=…` (always present).
        let openID4VP: URL
        /// Aadhaar-App-only universal link (`https://…/samvaad/openid/app?…`),
        /// when the backend returns one in `app_link`.
        let universal: URL?
    }

    /// POST create-request and return the links that open Pehchaan.
    /// Empty `fields` → backend default claims. `optionalFields` go to an
    /// optional DCQL credential query (credential_sets, required: false).
    func createRequest(
        fields: [String],
        optionalFields: [String] = [],
        completion: @escaping (Result<AppLinks, OpenIDVerifierError>) -> Void
    ) {
        guard let url = URL(string: "\(OpenIDVerifierConfig.baseURL)/create-request") else { return }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        var body: [String: Any] = [
            "acr_values": OpenIDVerifierConfig.acrValues,
            "redirect_uri": OpenIDVerifierConfig.redirectURI
        ]
        if !fields.isEmpty {
            body["fields"] = fields
        }
        if !optionalFields.isEmpty {
            body["optional_fields"] = optionalFields
        }
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)

        perform(request, label: "create-request") { result in
            switch result {
            case .success(let json):
                guard let link = Self.appLink(from: json), let linkURL = URL(string: link) else {
                    completion(.failure(.missingAppLink))
                    return
                }
                completion(.success(AppLinks(openID4VP: linkURL, universal: Self.universalLink(from: json))))
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }

    // MARK: - Result

    /// GET result for the response_code Pehchaan returned with.
    func fetchResult(
        responseCode: String,
        completion: @escaping (Result<OpenIDVerificationResult, OpenIDVerifierError>) -> Void
    ) {
        var components = URLComponents(string: "\(OpenIDVerifierConfig.baseURL)/result")
        components?.queryItems = [URLQueryItem(name: "response_code", value: responseCode)]
        guard let url = components?.url else { return }

        perform(URLRequest(url: url), label: "result") { result in
            completion(result.map { json in
                let transactionId = json["transaction_id"] as? String

                // Pehchaan reported a failure (face mismatch, user denied, …):
                // {"status":"error","error":"access_denied","error_description":…,"error_code":"304"}
                if (json["status"] as? String)?.lowercased() == "error" {
                    let failure = OpenIDVerificationResult.Failure(
                        error: json["error"] as? String ?? "error",
                        description: json["error_description"] as? String,
                        code: json["error_code"] as? String
                    )
                    return OpenIDVerificationResult(fields: [:], transactionId: transactionId, failure: failure)
                }

                // Accept either the fields under verified_data / data, or at the top level.
                let fields = (json["verified_data"] as? [String: Any])
                    ?? (json["data"] as? [String: Any])
                    ?? json
                return OpenIDVerificationResult(
                    fields: fields,
                    transactionId: transactionId ?? (fields["transaction_id"] as? String),
                    failure: nil
                )
            })
        }
    }

    // MARK: - Field matching

    /// Value of a selected field in the result, matching names loosely
    /// (`ResidentImage` ↔ `resident_image`, `MaskedUID` ↔ `masked_uid`).
    static func value(for field: String, in fields: [String: Any]) -> Any? {
        let wanted = normalized(field)
        return fields.first(where: { normalized($0.key) == wanted })?.value
    }

    private static func normalized(_ name: String) -> String {
        name.replacingOccurrences(of: "_", with: "").lowercased()
    }

    // MARK: - Return URL

    /// OpenID return: https universal link on our domain + path, carrying
    /// `response_code` (or `error`) from the backend.
    static func isReturnURL(_ url: URL) -> Bool {
        guard url.scheme?.lowercased() == "https",
              url.host?.lowercased() == OpenIDVerifierConfig.returnHost,
              url.path.hasPrefix(OpenIDVerifierConfig.returnPath) else { return false }
        let names = Set(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.map(\.name) ?? [])
        return names.contains("response_code") || names.contains("error")
    }

    // MARK: - Helpers

    /// Standard OpenID4VP link `openid4vp://?client_id=…&request_uri=…`, built
    /// from `client_id` (or the one inside `qr_code_url`) and `request_uri`.
    /// Falls back to the backend's `app_link` if those are missing.
    static func appLink(from json: [String: Any]) -> String? {
        let qrItems = (json["qr_code_url"] as? String).flatMap { URLComponents(string: $0)?.queryItems } ?? []
        let requestURI = json["request_uri"] as? String
            ?? qrItems.first(where: { $0.name == "request_uri" })?.value
        let clientID = json["client_id"] as? String
            ?? qrItems.first(where: { $0.name == "client_id" })?.value

        guard let requestURI, let clientID else {
            if let link = json["app_link"] as? String, !link.isEmpty { return link }
            return nil
        }
        return "openid4vp://?client_id=\(encode(clientID))&request_uri=\(encode(requestURI))"
    }

    /// The backend's `app_link` when it is an https universal link.
    static func universalLink(from json: [String: Any]) -> URL? {
        guard let link = json["app_link"] as? String,
              let url = URL(string: link),
              url.scheme?.lowercased() == "https" else { return nil }
        return url
    }

    private static func encode(_ value: String) -> String {
        var unreserved = CharacterSet.alphanumerics
        unreserved.insert(charactersIn: "-._~")
        return value.addingPercentEncoding(withAllowedCharacters: unreserved) ?? value
    }

    /// Runs the request and returns the JSON object of a 2xx response.
    private func perform(
        _ request: URLRequest,
        label: String,
        completion: @escaping (Result<[String: Any], OpenIDVerifierError>) -> Void
    ) {
        let body = request.httpBody.flatMap { String(data: $0, encoding: .utf8) } ?? "-"
        print("[OpenIDFlow] \(label) → \(request.httpMethod ?? "GET") \(request.url?.absoluteString ?? "") body: \(body)")

        URLSession.shared.dataTask(with: request) { data, response, error in
            if let error = error {
                print("[OpenIDFlow] \(label) network error: \(error.localizedDescription)")
                completion(.failure(.network(error.localizedDescription)))
                return
            }

            let status = (response as? HTTPURLResponse)?.statusCode ?? -1
            print("[OpenIDFlow] \(label) ← HTTP \(status): \(Self.logText(data))")
            guard let data = data,
                  let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
                completion(.failure(.invalidResponse(status: status)))
                return
            }

            guard (200..<300).contains(status) else {
                let message = json["error_description"] as? String
                    ?? json["error"] as? String
                    ?? "HTTP \(status)"
                completion(.failure(.server(message)))
                return
            }
            completion(.success(json))
        }.resume()
    }

    /// Response body for logs, cut short so base64 images don't flood the console.
    private static func logText(_ data: Data?, limit: Int = 2000) -> String {
        guard let data, let text = String(data: data, encoding: .utf8) else { return "<no body>" }
        return text.count > limit ? "\(text.prefix(limit))… (\(text.count) chars)" : text
    }
}
