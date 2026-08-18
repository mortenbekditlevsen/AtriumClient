import Foundation

public struct MessageThread: Identifiable, Decodable {
    public let id: Int
    public let subject: String?
//    let latestMessage: String?
    // let starred: Bool?

    enum CodingKeys: String, CodingKey {
        case id
        case subject
//        case latestMessage
//        case starred
    }
}

/// The exact response envelope (and the "messaging.getThreads" method name
/// itself) is inferred from the library's naming and other open-source Aula
/// clients — it is NOT verified against a live capture here. Before relying
/// on this, run the app once, log the raw JSON from `fetchRecentThreads`,
/// and adjust `AulaThreadsResponse`/`AulaMessageThread` to match what your
/// account's Aula instance actually returns (a Charles Proxy trace of the
/// official app hitting this same method is the fastest way to confirm it).
private struct ThreadsResponse: Decodable {
    struct Payload: Decodable {
        let threads: [MessageThread]
    }
    let data: Payload
}

public final class APIClient {
    private let session: URLSession

    public init(session: URLSession) {
        self.session = session
    }

    public func fetchRecentThreads(limit: Int = 20) async throws -> [MessageThread] {
        var components = URLComponents(string: AulaConfig.apiBaseURL)!
        components.queryItems = [
            .init(name: "method", value: "messaging.getThreads"),
            .init(name: "sortOn", value: "date"),
            .init(name: "orderDirection", value: "desc"),
            .init(name: "page", value: "0"),
            .init(name: "limit", value: String(limit)),
        ]
        var request = URLRequest(url: components.url!)
        request.setValue(AulaConfig.userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("application/json, text/plain", forHTTPHeaderField: "Accept")

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw URLError(.badServerResponse)
        }
        guard http.statusCode == 200 else {
            // 403 here usually means the PHPSESSID cookie is stale/rotated —
            // caller should treat this as "please log in again".
            throw URLError(.userAuthenticationRequired)
        }

        let decoded = try JSONDecoder().decode(ThreadsResponse.self, from: data)
        return decoded.data.threads
    }
}
