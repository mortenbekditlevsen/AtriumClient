//
//  AuthManager.swift
//  AtriumClient
//
//  Created by Morten Bek Ditlevsen on 18/08/2026.
//

import Foundation
import Observation

@MainActor
@Observable
public final class AuthManager {
    public var isLoggingIn = false
    public var isAuthenticated = false
    public var lastError: String?
    public init() {}

    private var codeVerifier = ""
    private var state = ""

    /// URLSession with its own cookie jar (accepts cookies automatically),
    /// used for token exchange, session init, and all subsequent API calls.
    public let session: URLSession = {
        let config = URLSessionConfiguration.default
        config.httpCookieAcceptPolicy = .always
        config.httpShouldSetCookies = true
        return URLSession(configuration: config)
    }()

    /// Builds the authorize URL to hand to LoginWebView.
    public func makeAuthorizeURL() -> URL {
        codeVerifier = PKCE.makeVerifier()
        state = PKCE.randomState()
        let challenge = PKCE.challenge(for: codeVerifier)

        var components = URLComponents(string: AulaConfig.authorizeURL)!
        components.queryItems = [
            .init(name: "client_id", value: AulaConfig.clientID),
            .init(name: "redirect_uri", value: AulaConfig.redirectURI),
            .init(name: "response_type", value: "code"),
            .init(name: "scope", value: AulaConfig.scope),
            .init(name: "code_challenge", value: challenge),
            .init(name: "code_challenge_method", value: "S256"),
            .init(name: "state", value: state),
        ]
        return components.url!
    }

    /// Call from LoginWebView's onCode callback.
    public func handleAuthorizationCode(_ code: String) async {
        isLoggingIn = true
        defer { isLoggingIn = false }

        do {
            let accessToken = try await exchangeCodeForToken(code)
            try await establishSession(accessToken: accessToken)
            isAuthenticated = true
        } catch {
            lastError = error.localizedDescription
            isAuthenticated = false
        }
    }

    private func exchangeCodeForToken(_ code: String) async throws -> String {
        var request = URLRequest(url: URL(string: AulaConfig.tokenURL)!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")

        let bodyParams = [
            "grant_type": "authorization_code",
            "code": code,
            "redirect_uri": AulaConfig.redirectURI,
            "client_id": AulaConfig.clientID,
            "code_verifier": codeVerifier,
        ]
        request.httpBody = bodyParams
            .map { "\($0.key)=\($0.value.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "")" }
            .joined(separator: "&")
            .data(using: .utf8)

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw AuthError.tokenExchangeFailed
        }

        struct TokenResponse: Decodable { let access_token: String }
        let decoded = try JSONDecoder().decode(TokenResponse.self, from: data)
        return decoded.access_token
    }

    /// Mirrors the library's init() step: call two "login-allowed" endpoints
    /// with access_token as a query param so the server establishes a
    /// PHPSESSID session, then never send the token again.
    private func establishSession(accessToken: String) async throws {
        for method in ["profiles.getProfilesByLogin", "profiles.getProfileContext"] {
            var components = URLComponents(string: AulaConfig.apiBaseURL)!
            components.queryItems = [
                .init(name: "method", value: method),
                .init(name: "access_token", value: accessToken),
            ]
            if method == "profiles.getProfileContext" {
                components.queryItems?.append(.init(name: "portalrole", value: "guardian"))
                components.queryItems?.append(.init(name: "deviceId", value: "aula-cli"))
            }
            var request = URLRequest(url: components.url!)
            request.setValue(AulaConfig.userAgent, forHTTPHeaderField: "User-Agent")
            request.setValue("application/json, text/plain", forHTTPHeaderField: "Accept")

            let (data, response) = try await session.data(for: request)
            print(try JSONSerialization.jsonObject(with: data))
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                throw AuthError.sessionInitFailed
            }
        }
        // access token intentionally dropped here — cookies carry the session
        // from this point on, matching the library's stated security choice.
    }

    public func logOut() {
        isAuthenticated = false
        if let cookies = session.configuration.httpCookieStorage?.cookies {
            for cookie in cookies where cookie.domain.contains("aula.dk") {
                session.configuration.httpCookieStorage?.deleteCookie(cookie)
            }
        }
    }
}
