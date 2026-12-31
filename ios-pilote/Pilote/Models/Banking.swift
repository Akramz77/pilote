import Foundation
import SwiftData

/// V2 — Open Banking entities. Persisted from day one so that enabling the
/// feature flag never requires a data migration.
///
/// Security note: no banking credential is ever stored on device. Only the
/// provider connection identifier returned by the aggregator is kept, and the
/// access token exchange must happen server-side.
@Model
final class BankConnection {
    var id: UUID = UUID()
    var companyID: UUID = UUID()
    var provider: String = ""
    var providerConnectionID: String = ""
    var institutionName: String = ""
    var statusRaw: String = BankConnectionStatus.pendingConfiguration.rawValue
    var createdAt: Date = Date()
    var lastSyncAt: Date?
    var lastErrorMessage: String?

    @Relationship(deleteRule: .cascade, inverse: \BankAccount.connection)
    var accounts: [BankAccount]? = []

    var status: BankConnectionStatus {
        get { BankConnectionStatus(rawValue: statusRaw) ?? .pendingConfiguration }
        set { statusRaw = newValue.rawValue }
    }

    init(companyID: UUID, provider: String, providerConnectionID: String, institutionName: String) {
        self.id = UUID()
        self.companyID = companyID
        self.provider = provider
        self.providerConnectionID = providerConnectionID
        self.institutionName = institutionName
        self.createdAt = Date()
        self.accounts = []
    }
}

@Model
final class BankAccount {
    var id: UUID = UUID()
    var companyID: UUID = UUID()
    var provider: String = ""
    var providerAccountID: String = ""
    var accountName: String = ""
    var ibanMasked: String = ""
    var currency: String = "EUR"
    var currentBalance: Decimal = 0
    var availableBalance: Decimal = 0
    var lastSyncAt: Date?

    var connection: BankConnection?

    @Relationship(deleteRule: .cascade, inverse: \BankTransaction.account)
    var transactions: [BankTransaction]? = []

    init(companyID: UUID, provider: String, providerAccountID: String, accountName: String, ibanMasked: String, currency: String = "EUR") {
        self.id = UUID()
        self.companyID = companyID
        self.provider = provider
        self.providerAccountID = providerAccountID
        self.accountName = accountName
        self.ibanMasked = ibanMasked
        self.currency = currency
        self.transactions = []
    }
}

@Model
final class BankTransaction {
    var id: UUID = UUID()
    var companyID: UUID = UUID()
    /// Aggregator identifier used for deduplication on every sync.
    var externalTransactionID: String = ""
    var date: Date = Date()
    var valueDate: Date = Date()
    var amount: Decimal = 0
    var currency: String = "EUR"
    var label: String = ""
    var reference: String = ""
    var counterparty: String = ""
    var counterpartyIBANMasked: String = ""
    var categoryID: UUID?
    var categoryConfidence: Double = 0
    var categoryValidatedByUser: Bool = false
    var rawProviderMetadata: String = ""
    var createdAt: Date = Date()

    var account: BankAccount?

    @Relationship(deleteRule: .cascade, inverse: \TransactionMatch.transaction)
    var matches: [TransactionMatch]? = []

    var isIncoming: Bool { amount > 0 }

    var reconciledMatch: TransactionMatch? {
        (matches ?? []).first { $0.decision == .confirmed }
    }

    init(companyID: UUID, externalTransactionID: String, date: Date, amount: Decimal, label: String, counterparty: String = "", reference: String = "") {
        self.id = UUID()
        self.companyID = companyID
        self.externalTransactionID = externalTransactionID
        self.date = date
        self.valueDate = date
        self.amount = amount
        self.label = label
        self.counterparty = counterparty
        self.reference = reference
        self.createdAt = Date()
        self.matches = []
    }
}

/// A suggested (or confirmed) link between a bank transaction and an invoice.
/// Always kept, even after confirmation, to preserve the audit trail.
@Model
final class TransactionMatch {
    var id: UUID = UUID()
    var companyID: UUID = UUID()
    var invoiceID: UUID = UUID()
    var invoiceNumber: String = ""
    var paymentID: UUID?
    var confidence: Double = 0
    var reasons: String = ""
    var decisionRaw: String = MatchDecision.suggested.rawValue
    var decidedAt: Date?
    var decidedByUserID: UUID?
    var createdAt: Date = Date()

    var transaction: BankTransaction?

    var decision: MatchDecision {
        get { MatchDecision(rawValue: decisionRaw) ?? .suggested }
        set { decisionRaw = newValue.rawValue }
    }

    init(companyID: UUID, invoiceID: UUID, invoiceNumber: String, confidence: Double, reasons: String) {
        self.id = UUID()
        self.companyID = companyID
        self.invoiceID = invoiceID
        self.invoiceNumber = invoiceNumber
        self.confidence = confidence
        self.reasons = reasons
        self.createdAt = Date()
    }
}
