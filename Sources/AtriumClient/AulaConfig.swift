import Foundation

/// Values sourced from nickknissen/aula's docs/aula-authentication.md
/// (HAR + Android app traffic analysis). Verify these still match reality
/// with your own Charles Proxy capture before relying on them — Aula bumps
/// its API version periodically and endpoint details can drift.
public enum AulaConfig {
    // Level 3 client = full "aula-sensitive" scope (same as official app).
    static let clientID = "_99949a54b8b65423862aac1bf629599ed64231607a"
    static let scope = "aula-sensitive"
    public static let redirectURI = "https://app-private.aula.dk"

    static let authorizeURL = "https://login.aula.dk/simplesaml/module.php/oidc/authorize.php"
    static let tokenURL = "https://login.aula.dk/simplesaml/module.php/oidc/token.php"

    // Bump if Aula moves versions; check response for "API version" errors.
    static let apiVersion = "v24"
    static var apiBaseURL: String { "https://www.aula.dk/api/\(apiVersion)" }

    static let userAgent = "iOS"
}
