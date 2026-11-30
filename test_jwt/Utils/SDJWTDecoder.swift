//
//  SDJWTDecoder.swift
//  test_jwt
//
//  Splits an SD-JWT (`<jwt>~<disclosure>~…`) and decodes its disclosures.
//  Signatures are NOT verified here.
//

import Foundation

enum SDJWTDecoder {

    /// Decoded disclosures, each `[salt, claimName, claimValue]`.
    static func disclosures(from sdJWT: String) -> [[Any]] {
        let parts = sdJWT.components(separatedBy: "~")
        let encoded = Array(parts.dropFirst())
        print("disclosures: \(encoded)")
        return encoded.compactMap(decodeDisclosure)
    }

    private static func decodeDisclosure(_ disclosure: String) -> [Any]? {
        guard let data = decodeBase64URL(disclosure),
              let json = try? JSONSerialization.jsonObject(with: data) as? [Any] else {
            print("Failed to decode disclosure: \(disclosure)")
            return nil
        }
        return json
    }

    private static func decodeBase64URL(_ input: String) -> Data? {
        var base64 = input
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        let padding = base64.count % 4
        if padding > 0 {
            base64 += String(repeating: "=", count: 4 - padding)
        }
        return Data(base64Encoded: base64)
    }
}
