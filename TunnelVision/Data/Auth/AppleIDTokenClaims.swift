import Foundation

enum AppleIDTokenClaims {
    /// Supabase expects a raw nonce only when the token actually carries a nonce claim.
    /// If parsing fails, we keep current behavior and forward the nonce.
    static func nonceForVerification(rawNonce: String?, idToken: String) -> String? {
        guard let rawNonce, !rawNonce.isEmpty else { return nil }
        guard let claims = extractClaims(from: idToken) else { return rawNonce }
        return claims["nonce"] == nil ? nil : rawNonce
    }

    static func extractClaims(from idToken: String) -> [String: Any]? {
        let components = idToken.split(separator: ".")
        guard components.count >= 2 else { return nil }
        guard let payloadData = base64URLDecode(String(components[1])) else { return nil }
        return (try? JSONSerialization.jsonObject(with: payloadData)) as? [String: Any]
    }

    private static func base64URLDecode(_ value: String) -> Data? {
        var base64 = value
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")

        switch base64.count % 4 {
        case 2: base64 += "=="
        case 3: base64 += "="
        case 0: break
        default: return nil
        }

        return Data(base64Encoded: base64)
    }
}
