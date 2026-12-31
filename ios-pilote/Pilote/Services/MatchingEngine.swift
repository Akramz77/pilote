import Foundation

/// Scores how likely a bank transaction settles a given invoice (V2).
/// The score is fully explainable: every point comes from a named reason that is
/// stored on the match so the reconciliation stays auditable.
nonisolated enum MatchingEngine {
    nonisolated struct Candidate: Sendable, Identifiable {
        let id: UUID
        let invoiceID: UUID
        let invoiceNumber: String
        let clientLabel: String
        let amount: Decimal
        let confidence: Double
        let reasons: [String]
    }

    nonisolated struct InvoiceFingerprint: Sendable {
        let id: UUID
        let number: String
        let clientLabel: String
        let clientIBANMasked: String
        let remaining: Decimal
        let total: Decimal
        let issueDate: Date
        let dueDate: Date
    }

    /// Ranked candidates for one incoming transaction, best first.
    static func candidates(for transaction: BankTransaction, invoices: [InvoiceFingerprint]) -> [Candidate] {
        guard transaction.amount > 0 else { return [] }
        let haystack = normalize("\(transaction.label) \(transaction.counterparty) \(transaction.reference)")

        return invoices.compactMap { invoice -> Candidate? in
            var score = 0.0
            var reasons: [String] = []

            // 1. Amount
            if invoice.remaining == transaction.amount {
                score += 0.45
                reasons.append("Montant identique au solde restant")
            } else if invoice.total == transaction.amount {
                score += 0.40
                reasons.append("Montant identique au total de la facture")
            } else if invoice.remaining > 0, transaction.amount < invoice.remaining {
                score += 0.12
                reasons.append("Montant compatible avec un paiement partiel")
            } else {
                return nil
            }

            // 2. Invoice reference in the transaction label
            if haystack.contains(normalize(invoice.number)) {
                score += 0.30
                reasons.append("Référence \(invoice.number) présente dans le libellé")
            }

            // 3. Customer name
            let clientTokens = normalize(invoice.clientLabel).split(separator: " ").filter { $0.count > 3 }
            if !clientTokens.isEmpty, clientTokens.allSatisfy({ haystack.contains($0) }) {
                score += 0.20
                reasons.append("Nom du client reconnu")
            } else if clientTokens.contains(where: { haystack.contains($0) }) {
                score += 0.10
                reasons.append("Nom du client partiellement reconnu")
            }

            // 4. Known IBAN
            if !invoice.clientIBANMasked.isEmpty,
               normalize(transaction.counterpartyIBANMasked) == normalize(invoice.clientIBANMasked) {
                score += 0.15
                reasons.append("IBAN du client connu")
            }

            // 5. Date proximity
            let days = abs(Calendar.current.dateComponents([.day], from: invoice.issueDate, to: transaction.date).day ?? 999)
            if days <= 45 {
                score += 0.08
                reasons.append("Date proche de l'émission de la facture")
            }

            let confidence = min(score, 0.99)
            guard confidence >= 0.35 else { return nil }
            return Candidate(
                id: UUID(),
                invoiceID: invoice.id,
                invoiceNumber: invoice.number,
                clientLabel: invoice.clientLabel,
                amount: transaction.amount,
                confidence: confidence,
                reasons: reasons
            )
        }
        .sorted { $0.confidence > $1.confidence }
    }

    /// Above this threshold the app can pre-select a suggestion, but a human
    /// confirmation is always required before a payment is created.
    nonisolated static let highConfidenceThreshold = 0.9

    nonisolated static func normalize(_ value: String) -> String {
        value.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Formatters.locale)
            .replacingOccurrences(of: "[^a-z0-9 ]", with: " ", options: .regularExpression)
            .replacingOccurrences(of: " +", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
    }
}
