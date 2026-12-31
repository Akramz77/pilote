import CryptoKit
import Foundation
import SwiftData

nonisolated enum AuthError: LocalizedError, Sendable {
    case invalidEmail
    case weakPassword
    case emailAlreadyUsed
    case unknownAccount
    case wrongPassword
    case providerUnavailable(String)

    nonisolated var errorDescription: String? {
        switch self {
        case .invalidEmail: "Cette adresse e-mail n'est pas valide."
        case .weakPassword: "Le mot de passe doit contenir au moins 8 caractères."
        case .emailAlreadyUsed: "Un compte existe déjà avec cette adresse."
        case .unknownAccount: "Aucun compte ne correspond à cette adresse."
        case .wrongPassword: "Mot de passe incorrect."
        case .providerUnavailable(let name): "\(name) n'est pas encore configuré sur ce build."
        }
    }
}

/// Authentication contract. `LocalAuthService` is the V1 implementation that
/// keeps everything on-device; a hosted implementation can be substituted
/// without touching any view.
protocol AuthServing {
    func signUp(email: String, password: String, firstName: String, lastName: String, context: ModelContext) throws -> UserAccount
    func signIn(email: String, password: String, context: ModelContext) throws -> UserAccount
    func signOut()
    func restoreSession(context: ModelContext) -> UserAccount?
    func deleteAccount(_ user: UserAccount, context: ModelContext) throws
}

final class LocalAuthService: AuthServing {
    static let shared = LocalAuthService()

    private let sessionKey = "session.current_user_id"
    private let iterations = 20_000

    private init() {}

    // MARK: - Public API

    func signUp(email: String, password: String, firstName: String, lastName: String, context: ModelContext) throws -> UserAccount {
        let normalized = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard Self.isValidEmail(normalized) else { throw AuthError.invalidEmail }
        guard password.count >= 8 else { throw AuthError.weakPassword }
        if findUser(email: normalized, context: context) != nil { throw AuthError.emailAlreadyUsed }

        let user = UserAccount(email: normalized, firstName: firstName, lastName: lastName, provider: .password)
        context.insert(user)
        try storeCredentials(password: password, userID: user.id)
        user.lastSignInAt = Date()
        try context.save()
        persistSession(user.id)
        AnalyticsService.shared.track(.signupCompleted)
        return user
    }

    func signIn(email: String, password: String, context: ModelContext) throws -> UserAccount {
        let normalized = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard let user = findUser(email: normalized, context: context) else { throw AuthError.unknownAccount }
        guard verify(password: password, userID: user.id) else { throw AuthError.wrongPassword }
        user.lastSignInAt = Date()
        try? context.save()
        persistSession(user.id)
        return user
    }

    func signOut() {
        UserDefaults.standard.removeObject(forKey: sessionKey)
    }

    func restoreSession(context: ModelContext) -> UserAccount? {
        guard let raw = UserDefaults.standard.string(forKey: sessionKey), let id = UUID(uuidString: raw) else { return nil }
        let descriptor = FetchDescriptor<UserAccount>(predicate: #Predicate { $0.id == id })
        return try? context.fetch(descriptor).first
    }

    func deleteAccount(_ user: UserAccount, context: ModelContext) throws {
        KeychainStore.delete(credentialAccount(user.id))
        context.delete(user)
        try context.save()
        signOut()
    }

    // MARK: - Helpers

    func findUser(email: String, context: ModelContext) -> UserAccount? {
        let normalized = email.lowercased()
        let descriptor = FetchDescriptor<UserAccount>(predicate: #Predicate { $0.email == normalized })
        return try? context.fetch(descriptor).first
    }

    nonisolated static func isValidEmail(_ value: String) -> Bool {
        let pattern = #"^[A-Z0-9a-z._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$"#
        return value.range(of: pattern, options: .regularExpression) != nil
    }

    private func persistSession(_ id: UUID) {
        UserDefaults.standard.set(id.uuidString, forKey: sessionKey)
    }

    private func credentialAccount(_ userID: UUID) -> String { "user.\(userID.uuidString)" }

    private func storeCredentials(password: String, userID: UUID) throws {
        var salt = Data(count: 16)
        let result = salt.withUnsafeMutableBytes { pointer -> Int32 in
            guard let base = pointer.baseAddress else { return errSecParam }
            return SecRandomCopyBytes(kSecRandomDefault, 16, base)
        }
        guard result == errSecSuccess else { throw AuthError.weakPassword }
        let hash = Self.derive(password: password, salt: salt, iterations: iterations)
        let record = StoredCredential(salt: salt, hash: hash, iterations: iterations)
        let data = try JSONEncoder().encode(record)
        KeychainStore.set(data, for: credentialAccount(userID))
    }

    private func verify(password: String, userID: UUID) -> Bool {
        guard let data = KeychainStore.get(credentialAccount(userID)),
              let record = try? JSONDecoder().decode(StoredCredential.self, from: data) else { return false }
        let candidate = Self.derive(password: password, salt: record.salt, iterations: record.iterations)
        return candidate == record.hash
    }

    /// Iterated salted SHA-256. Deliberately slow to make brute forcing costly.
    nonisolated private static func derive(password: String, salt: Data, iterations: Int) -> Data {
        var current = Data(SHA256.hash(data: salt + Data(password.utf8)))
        for _ in 1..<iterations {
            current = Data(SHA256.hash(data: salt + current))
        }
        return current
    }
}

nonisolated private struct StoredCredential: Codable, Sendable {
    let salt: Data
    let hash: Data
    let iterations: Int
}

/// Third-party identity providers. The interface exists so the UI is complete,
/// but each provider reports its real configuration state instead of pretending.
nonisolated enum SocialAuthProviderRegistry {
    nonisolated static var appleIsConfigured: Bool {
        // Requires the "Sign in with Apple" capability + an entitlements file.
        Bundle.main.object(forInfoDictionaryKey: "PiloteAppleSignInEnabled") as? Bool ?? false
    }

    nonisolated static var googleIsConfigured: Bool {
        // Requires a Google OAuth client identifier delivered through Config.
        false
    }
}
