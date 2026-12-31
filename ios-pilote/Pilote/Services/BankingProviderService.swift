import Foundation
import SwiftData

/// Provider-agnostic Open Banking contract (V2).
///
/// The app is intentionally NOT coupled to a single aggregator: Powens, Bridge,
/// Tink or any other PSD2 provider can be plugged in by implementing this
/// protocol. Banking credentials are never handled by the app — the provider's
/// own authentication flow issues a connection identifier, and token exchange
/// must happen in a server-side function.
@MainActor
protocol BankingProvider {
    nonisolated var identifier: String { get }
    nonisolated var displayName: String { get }
    /// True only when the required server-side keys are present.
    var isConfigured: Bool { get }
    /// URL of the provider-hosted consent screen.
    func authorizationURL(companyID: UUID) throws -> URL
    func fetchAccounts(connectionID: String) async throws -> [RemoteBankAccount]
    func fetchTransactions(accountID: String, since: Date?) async throws -> [RemoteBankTransaction]
}

nonisolated struct RemoteBankAccount: Sendable, Identifiable {
    let id: String
    let name: String
    let ibanMasked: String
    let currency: String
    let currentBalance: Decimal
    let availableBalance: Decimal
}

nonisolated struct RemoteBankTransaction: Sendable, Identifiable {
    let id: String
    let date: Date
    let valueDate: Date
    let amount: Decimal
    let currency: String
    let label: String
    let reference: String
    let counterparty: String
    let counterpartyIBANMasked: String
    let rawMetadata: String
}

nonisolated enum BankingError: LocalizedError, Sendable {
    case notConfigured(provider: String, missingKey: String)
    case featureDisabled

    nonisolated var errorDescription: String? {
        switch self {
        case .notConfigured(let provider, let key):
            "La connexion \(provider) n'est pas configurée. Clé requise : \(key)."
        case .featureDisabled:
            "La connexion bancaire n'est pas activée sur cette version."
        }
    }
}

/// Powens/Bridge-style implementation stub. It reports its real configuration
/// state instead of simulating a connection.
struct PSD2AggregatorProvider: BankingProvider {
    nonisolated let identifier: String
    nonisolated let displayName: String
    nonisolated let requiredKey: String
    nonisolated let baseURL: String

    var isConfigured: Bool {
        !(Config.allValues[requiredKey] ?? "").isEmpty
    }

    func authorizationURL(companyID: UUID) throws -> URL {
        guard isConfigured, let url = URL(string: "\(baseURL)/auth?company=\(companyID.uuidString)") else {
            throw BankingError.notConfigured(provider: displayName, missingKey: requiredKey)
        }
        return url
    }

    func fetchAccounts(connectionID: String) async throws -> [RemoteBankAccount] {
        guard isConfigured else { throw BankingError.notConfigured(provider: displayName, missingKey: requiredKey) }
        return []
    }

    func fetchTransactions(accountID: String, since: Date?) async throws -> [RemoteBankTransaction] {
        guard isConfigured else { throw BankingError.notConfigured(provider: displayName, missingKey: requiredKey) }
        return []
    }
}

/// Registry + synchronisation orchestration.
@Observable
final class BankingService {
    static let shared = BankingService()

    private(set) var providers: [any BankingProvider] = [
        PSD2AggregatorProvider(identifier: "powens", displayName: "Powens", requiredKey: "POWENS_CLIENT_ID", baseURL: "https://api.powens.com"),
        PSD2AggregatorProvider(identifier: "bridge", displayName: "Bridge", requiredKey: "BRIDGE_CLIENT_ID", baseURL: "https://api.bridgeapi.io"),
        PSD2AggregatorProvider(identifier: "tink", displayName: "Tink", requiredKey: "TINK_CLIENT_ID", baseURL: "https://link.tink.com")
    ]

    var isSyncing: Bool = false
    var lastError: String?

    private init() {}

    var anyProviderConfigured: Bool {
        providers.contains { $0.isConfigured }
    }

    func provider(identifier: String) -> (any BankingProvider)? {
        providers.first { $0.identifier == identifier }
    }

    /// Pull accounts and transactions, deduplicating on the external identifier.
    func synchronize(connection: BankConnection, context: ModelContext) async {
        guard FeatureFlags.shared.bankingEnabled else {
            lastError = BankingError.featureDisabled.localizedDescription
            return
        }
        guard let provider = provider(identifier: connection.provider) else { return }
        isSyncing = true
        defer { isSyncing = false }
        do {
            let remoteAccounts = try await provider.fetchAccounts(connectionID: connection.providerConnectionID)
            for remote in remoteAccounts {
                let account = upsertAccount(remote, connection: connection, context: context)
                let transactions = try await provider.fetchTransactions(accountID: remote.id, since: account.lastSyncAt)
                ingest(transactions, into: account, context: context)
                account.lastSyncAt = Date()
            }
            connection.lastSyncAt = Date()
            connection.lastErrorMessage = nil
            try context.save()
            lastError = nil
        } catch {
            connection.lastErrorMessage = error.localizedDescription
            lastError = error.localizedDescription
        }
    }

    private func upsertAccount(_ remote: RemoteBankAccount, connection: BankConnection, context: ModelContext) -> BankAccount {
        let existing = (connection.accounts ?? []).first { $0.providerAccountID == remote.id }
        let account = existing ?? BankAccount(
            companyID: connection.companyID,
            provider: connection.provider,
            providerAccountID: remote.id,
            accountName: remote.name,
            ibanMasked: remote.ibanMasked,
            currency: remote.currency
        )
        account.accountName = remote.name
        account.currentBalance = remote.currentBalance
        account.availableBalance = remote.availableBalance
        if existing == nil {
            account.connection = connection
            context.insert(account)
        }
        return account
    }

    /// Inserts only transactions whose external identifier is unknown.
    private func ingest(_ remotes: [RemoteBankTransaction], into account: BankAccount, context: ModelContext) {
        let known = Set((account.transactions ?? []).map(\.externalTransactionID))
        for remote in remotes where !known.contains(remote.id) {
            let transaction = BankTransaction(
                companyID: account.companyID,
                externalTransactionID: remote.id,
                date: remote.date,
                amount: remote.amount,
                label: remote.label,
                counterparty: remote.counterparty,
                reference: remote.reference
            )
            transaction.valueDate = remote.valueDate
            transaction.currency = remote.currency
            transaction.counterpartyIBANMasked = remote.counterpartyIBANMasked
            transaction.rawProviderMetadata = remote.rawMetadata
            transaction.account = account
            context.insert(transaction)
        }
    }
}
