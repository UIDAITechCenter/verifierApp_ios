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
    /// Must be on the backend's redirect_uri allowlist.
    static let redirectURI = "verifierApp://openid/return"
    /// Host of `redirectURI`, used to recognise the return URL.
    static let returnHost = "openid"
    /// Claim names the backend accepts in create-request `fields`.
    static let supportedFields: Set<String> = [
        "ResidentName", "Dob", "Gender", "MaskedUID", "ResidentImage",
        "Address", "Mobile", "Email", "RegionalAddress"
    ]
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

    /// POST create-request and return the link that opens Pehchaan.
    /// Empty `fields` → backend default claims.
    func createRequest(
        fields: [String],
        completion: @escaping (Result<URL, OpenIDVerifierError>) -> Void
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
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)

        perform(request, label: "create-request") { result in
            switch result {
            case .success(let json):
                guard let link = Self.appLink(from: json), let linkURL = URL(string: link) else {
                    completion(.failure(.missingAppLink))
                    return
                }
                completion(.success(linkURL))
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }

    // MARK: - Result

    /// GET result for the response_code Pehchaan returned with.
    func fetchResult(
        responseCode: String,
        completion: @escaping (Result<[String: Any], OpenIDVerifierError>) -> Void
    ) {
        var components = URLComponents(string: "\(OpenIDVerifierConfig.baseURL)/result")
        components?.queryItems = [URLQueryItem(name: "response_code", value: responseCode)]
        guard let url = components?.url else { return }

        perform(URLRequest(url: url), label: "result") { result in
            completion(result.map { json in
                // Accept either the fields at the top level or under a data key.
                (json["verified_data"] as? [String: Any])
                    ?? (json["data"] as? [String: Any])
                    ?? json
            })
        }
    }

    // MARK: - Return URL

    static func isReturnURL(_ url: URL) -> Bool {
        url.host == OpenIDVerifierConfig.returnHost
    }

    // MARK: - Helpers

    /// Uses the backend's `app_link`; falls back to building it from
    /// `client_id` (or the one inside `qr_code_url`) and `request_uri`.
    static func appLink(from json: [String: Any]) -> String? {
        if let link = json["app_link"] as? String, !link.isEmpty { return link }

        guard let requestURI = json["request_uri"] as? String else { return nil }
        var clientID = json["client_id"] as? String
        if clientID == nil,
           let qr = json["qr_code_url"] as? String,
           let items = URLComponents(string: qr)?.queryItems {
            clientID = items.first(where: { $0.name == "client_id" })?.value
        }
        guard let clientID else { return nil }

        return "pehchaan://in.gov.uidai.pehchaan?client_id=\(encode(clientID))&request_uri=\(encode(requestURI))"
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
        URLSession.shared.dataTask(with: request) { data, response, error in
            if let error = error {
                completion(.failure(.network(error.localizedDescription)))
                return
            }

            let status = (response as? HTTPURLResponse)?.statusCode ?? -1
            guard let data = data,
                  let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
                completion(.failure(.invalidResponse(status: status)))
                return
            }
            print("[OpenIDFlow] \(label) HTTP \(status): \(json.keys.sorted())")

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
}
