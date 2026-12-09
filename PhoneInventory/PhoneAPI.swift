import Foundation

// Session cookies are held only in the ephemeral URLSession. No credentials or
// phone records are written to UserDefaults, files, logs, or analytics services.
final class PhoneAPI {
    let baseURL: URL
    private let session: URLSession
    init(baseURL: URL) {
        self.baseURL = baseURL
        let config = URLSessionConfiguration.ephemeral
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.urlCache = nil
        config.httpShouldSetCookies = true
        config.timeoutIntervalForRequest = 20
        session = URLSession(configuration: config)
    }
    deinit { session.invalidateAndCancel() }

    private func request(_ path: String, method: String = "GET", body: [String: String]? = nil) async throws -> Data {
        var request = URLRequest(url: baseURL.appendingPathComponent("api").appendingPathComponent(path))
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let body {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONEncoder().encode(body)
        }
        let (data, response) = try await session.data(for: request)
        guard let response = response as? HTTPURLResponse else { throw APIError.message("The server returned an invalid response.") }
        if response.statusCode == 401 && path != "login" { throw APIError.signedOut }
        guard (200..<300).contains(response.statusCode) else {
            let message = (try? JSONDecoder().decode(ServerError.self, from: data))?.error
            throw APIError.message(message ?? "The server could not complete the request (\(response.statusCode)).")
        }
        return data
    }

    func signIn(email: String, password: String) async throws -> Account {
        let data = try await request("login", method: "POST", body: ["email": email, "password": password])
        return try JSONDecoder().decode(Account.self, from: data)
    }
    func account() async throws -> Account { try JSONDecoder().decode(Account.self, from: await request("me")) }
    func phones() async throws -> [Phone] { try JSONDecoder().decode(PhoneResponse.self, from: await request("phones")).phones }
    func signOut() async {
        _ = try? await request("logout", method: "POST", body: [:])
        session.configuration.httpCookieStorage?.cookies?.forEach { session.configuration.httpCookieStorage?.deleteCookie($0) }
        session.invalidateAndCancel()
    }
}
