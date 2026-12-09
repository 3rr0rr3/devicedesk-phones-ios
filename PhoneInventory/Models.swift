import Foundation

struct Phone: Decodable, Identifiable {
    let id: String
    let firstName: String
    let lastName: String
    let `extension`: String
    let model: String
    let serial: String
    let instanceId: String
    let clinic: String?
    let password: String?
    var person: String { [firstName, lastName].filter { !$0.isEmpty }.joined(separator: " ") }
}

struct Account: Decodable {
    let email: String
    let role: String
    var isAdmin: Bool { role == "Admin" }
}

struct PhoneResponse: Decodable { let phones: [Phone] }
struct ServerError: Decodable { let error: String }

enum PhoneOrder: String, CaseIterable, Identifiable {
    case ext = "Extension", person = "Name", model = "Model", serial = "Serial number"
    var id: String { rawValue }
    func value(_ phone: Phone) -> String {
        switch self {
        case .ext: return phone.extension
        case .person: return phone.person
        case .model: return phone.model
        case .serial: return phone.serial
        }
    }
}

enum APIError: LocalizedError {
    case invalidServer, signedOut, message(String)
    var errorDescription: String? {
        switch self {
        case .invalidServer: return "Enter an HTTPS server address, such as https://devicedesk.example.com:5443."
        case .signedOut: return "Your session expired. Please sign in again."
        case .message(let text): return text
        }
    }
}

enum ServerAddress {
    static let initial = "https://devicedesk.example.com:5443"
    static func validate(_ text: String) throws -> URL {
        guard let components = URLComponents(string: text.trimmingCharacters(in: .whitespacesAndNewlines)),
              components.scheme?.lowercased() == "https", let host = components.host, !host.isEmpty,
              components.user == nil, components.password == nil, components.query == nil,
              components.fragment == nil, components.path.isEmpty || components.path == "/",
              let url = components.url else { throw APIError.invalidServer }
        return url
    }
}
