import Foundation
import SwiftData

/// V3 — transaction classification. A deterministic keyword engine that learns
/// from user corrections stored as `CategorizationRule`.
nonisolated enum CategorizationService {
    nonisolated struct Suggestion: Sendable {
        let categoryID: UUID
        let categoryName: String
        let confidence: Double
    }

    /// Categories seeded for a new company. Plain French, no accounting jargon.
    nonisolated static let seeds: [(name: String, parent: String, income: Bool, key: String, keywords: [String])] = [
        ("Ventes & prestations", "Recettes", true, "sales", ["virement", "paiement", "facture"]),
        ("Logiciels & hébergement", "Dépenses", false, "software", ["ovh", "aws", "google cloud", "adobe", "figma", "notion", "slack", "github", "apple.com/bill", "microsoft"]),
        ("Publicité", "Dépenses", false, "advertising", ["meta", "facebook", "google ads", "linkedin", "tiktok ads"]),
        ("Transport", "Dépenses", false, "transport", ["uber", "sncf", "ratp", "total", "essence", "peage", "blablacar"]),
        ("Restauration", "Dépenses", false, "meals", ["restaurant", "brasserie", "deliveroo", "ubereats", "boulangerie"]),
        ("Frais bancaires", "Dépenses", false, "bank_fees", ["frais", "commission", "cotisation carte", "agios"]),
        ("Télécom & internet", "Dépenses", false, "telecom", ["orange", "sfr", "free", "bouygues"]),
        ("Matériel", "Dépenses", false, "equipment", ["fnac", "darty", "apple store", "amazon"]),
        ("Loyer & charges", "Dépenses", false, "rent", ["loyer", "bail", "edf", "engie", "eau"]),
        ("Assurances", "Dépenses", false, "insurance", ["axa", "maif", "allianz", "assurance"]),
        ("Cotisations sociales", "Dépenses", false, "social", ["urssaf", "rsi", "retraite"]),
        ("Impôts & taxes", "Dépenses", false, "taxes", ["dgfip", "impots", "tva", "cfe"]),
        ("Honoraires", "Dépenses", false, "fees", ["avocat", "expert comptable", "comptable", "notaire"]),
        ("À classer", "Dépenses", false, "uncategorized", [])
    ]

    static func seedCategoriesIfNeeded(companyID: UUID, context: ModelContext) {
        let descriptor = FetchDescriptor<AccountingCategory>(predicate: #Predicate { $0.companyID == companyID })
        let existing = (try? context.fetchCount(descriptor)) ?? 0
        guard existing == 0 else { return }
        for seed in seeds {
            context.insert(AccountingCategory(
                companyID: companyID,
                name: seed.name,
                parentName: seed.parent,
                isIncome: seed.income,
                systemKey: seed.key,
                keywords: seed.keywords
            ))
        }
    }

    /// Best guess for a transaction: learned rules first, then keywords.
    static func suggest(for transaction: BankTransaction, categories: [AccountingCategory], rules: [CategorizationRule]) -> Suggestion? {
        let haystack = MatchingEngine.normalize("\(transaction.label) \(transaction.counterparty)")
        guard !haystack.isEmpty else { return nil }

        if let rule = rules
            .filter({ haystack.contains($0.matchToken) })
            .max(by: { $0.hitCount < $1.hitCount }),
           let category = categories.first(where: { $0.id == rule.categoryID }) {
            let confidence = min(0.98, 0.75 + Double(rule.hitCount) * 0.05)
            return Suggestion(categoryID: category.id, categoryName: category.name, confidence: confidence)
        }

        var best: (category: AccountingCategory, score: Double)?
        for category in categories {
            for keyword in category.keywords where !keyword.isEmpty {
                if haystack.contains(keyword) {
                    let score = 0.6 + min(0.25, Double(keyword.count) / 40)
                    if best == nil || score > best!.score { best = (category, score) }
                }
            }
        }
        if let best {
            return Suggestion(categoryID: best.category.id, categoryName: best.category.name, confidence: best.score)
        }
        if transaction.isIncoming, let sales = categories.first(where: { $0.systemKey == "sales" }) {
            return Suggestion(categoryID: sales.id, categoryName: sales.name, confidence: 0.5)
        }
        return nil
    }

    /// Records a manual correction so the same counterparty is classified
    /// automatically next time.
    static func learn(from transaction: BankTransaction, categoryID: UUID, companyID: UUID, context: ModelContext) {
        let token = MatchingEngine.normalize(transaction.counterparty.isEmpty ? transaction.label : transaction.counterparty)
            .split(separator: " ")
            .prefix(2)
            .joined(separator: " ")
        guard !token.isEmpty else { return }

        let descriptor = FetchDescriptor<CategorizationRule>(predicate: #Predicate { $0.companyID == companyID && $0.matchToken == token })
        if let existing = try? context.fetch(descriptor).first {
            existing.hitCount += 1
            existing.categoryID = categoryID
            existing.updatedAt = Date()
        } else {
            context.insert(CategorizationRule(companyID: companyID, matchToken: token, categoryID: categoryID))
        }
    }
}

/// Monthly readiness summary for the accountant hand-off (V3).
nonisolated struct AccountingMonthSummary: Sendable, Identifiable {
    nonisolated var id: Date { month }
    let month: Date
    let categorizedTransactions: Int
    let totalTransactions: Int
    let invoiceCount: Int
    let missingReceipts: Int
    let transactionsToReview: Int

    var completeness: Double {
        var checks: [Double] = []
        if totalTransactions > 0 {
            checks.append(Double(categorizedTransactions) / Double(totalTransactions))
        }
        checks.append(missingReceipts == 0 ? 1 : max(0, 1 - Double(missingReceipts) / 20))
        checks.append(transactionsToReview == 0 ? 1 : max(0, 1 - Double(transactionsToReview) / 20))
        guard !checks.isEmpty else { return 1 }
        return checks.reduce(0, +) / Double(checks.count)
    }

    var completenessPercent: Int { Int((completeness * 100).rounded()) }
}
