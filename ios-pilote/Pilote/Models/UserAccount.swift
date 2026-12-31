import Foundation
import SwiftData

/// Local representation of an authenticated user.
/// The credential material is never stored here — only a salted hash reference
/// kept in the Keychain by `AuthService`.
@Model
final class UserAccount {
    #Index<UserAccount>([\.email])

    var id: UUID = UUID()
    var email: String = ""
    var firstName: String = ""
    var lastName: String = ""
    var providerRaw: String = AuthProvider.password.rawValue
    var externalIdentifier: String?
    var createdAt: Date = Date()
    var lastSignInAt: Date?

    var provider: AuthProvider {
        get { AuthProvider(rawValue: providerRaw) ?? .password }
        set { providerRaw = newValue.rawValue }
    }

    var displayName: String {
        let full = [firstName, lastName].filter { !$0.isEmpty }.joined(separator: " ")
        return full.isEmpty ? email : full
    }

    init(email: String, firstName: String = "", lastName: String = "", provider: AuthProvider = .password, externalIdentifier: String? = nil) {
        self.id = UUID()
        self.email = email.lowercased()
        self.firstName = firstName
        self.lastName = lastName
        self.providerRaw = provider.rawValue
        self.externalIdentifier = externalIdentifier
        self.createdAt = Date()
    }
}

nonisolated enum AuthProvider: String, Codable, Sendable {
    case password
    case apple
    case google

    nonisolated var label: String {
        switch self {
        case .password: "E-mail"
        case .apple: "Apple"
        case .google: "Google"
        }
    }
}
