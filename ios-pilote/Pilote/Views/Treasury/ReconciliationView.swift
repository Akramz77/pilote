import SwiftData
import SwiftUI

/// V2 — invoice ↔ transaction reconciliation with an explicit audit trail.
/// Even a 98 % match requires a human confirmation before a payment is created.
struct ReconciliationView: View {
    let company: Company

    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext

    @Query private var transactions: [BankTransaction]
    @Query private var invoices: [Invoice]

    @State private var segment: Segment = .toReview

    private enum Segment: String, CaseIterable, Identifiable {
        case toReview, reconciled, unidentified
        var id: String { rawValue }
        var label: String {
            switch self {
            case .toReview: "À vérifier"
            case .reconciled: "Rapprochées"
            case .unidentified: "Non identifiées"
            }
        }
    }

    init(company: Company) {
        self.company = company
        let id = company.id
        _transactions = Query(filter: #Predicate<BankTransaction> { $0.companyID == id }, sort: \.date, order: .reverse)
        _invoices = Query(filter: #Predicate<Invoice> { $0.companyID == id })
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                Picker("Catégorie", selection: $segment) {
                    ForEach(Segment.allCases) { value in
                        Text(value.label).tag(value)
                    }
                }
                .pickerStyle(.segmented)

                if filtered.isEmpty {
                    EmptyStateView(
                        symbol: "arrow.left.arrow.right",
                        title: emptyTitle,
                        message: emptyMessage
                    )
                    .cardSurface()
                } else {
                    ForEach(filtered) { transaction in
                        TransactionMatchCard(
                            transaction: transaction,
                            candidates: candidates(for: transaction),
                            onConfirm: { candidate in confirm(transaction: transaction, candidate: candidate) },
                            onIgnore: { ignore(transaction: transaction) }
                        )
                    }
                }
            }
            .padding(.horizontal, Theme.hMargin)
            .padding(.bottom, 28)
        }
        .canvasBackground()
        .navigationTitle("Rapprochement bancaire")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
    }

    private var filtered: [BankTransaction] {
        switch segment {
        case .toReview:
            transactions.filter { $0.isIncoming && $0.reconciledMatch == nil && !candidates(for: $0).isEmpty }
        case .reconciled:
            transactions.filter { $0.reconciledMatch != nil }
        case .unidentified:
            transactions.filter { $0.isIncoming && $0.reconciledMatch == nil && candidates(for: $0).isEmpty }
        }
    }

    private var emptyTitle: String {
        switch segment {
        case .toReview: "Rien à vérifier"
        case .reconciled: "Aucun rapprochement"
        case .unidentified: "Aucune transaction isolée"
        }
    }

    private var emptyMessage: String {
        FeatureFlags.shared.bankingEnabled
            ? "Les transactions apparaîtront ici après la synchronisation de votre banque."
            : "Activez la connexion bancaire pour rapprocher automatiquement vos paiements."
    }

    private func candidates(for transaction: BankTransaction) -> [MatchingEngine.Candidate] {
        let fingerprints = invoices
            .filter { $0.outstandingAmount > 0 && $0.status != .draft && $0.status != .cancelled }
            .map {
                MatchingEngine.InvoiceFingerprint(
                    id: $0.id,
                    number: $0.number,
                    clientLabel: $0.clientLabel,
                    clientIBANMasked: $0.customer?.ibanMasked ?? "",
                    remaining: $0.remainingAmount,
                    total: $0.totals.totalTTC,
                    issueDate: $0.issueDate,
                    dueDate: $0.dueDate
                )
            }
        return MatchingEngine.candidates(for: transaction, invoices: fingerprints)
    }

    private func confirm(transaction: BankTransaction, candidate: MatchingEngine.Candidate) {
        guard let invoice = invoices.first(where: { $0.id == candidate.invoiceID }) else { return }
        let match = TransactionMatch(
            companyID: company.id,
            invoiceID: invoice.id,
            invoiceNumber: invoice.number,
            confidence: candidate.confidence,
            reasons: candidate.reasons.joined(separator: " · ")
        )
        match.transaction = transaction
        match.decision = .confirmed
        match.decidedAt = Date()
        match.decidedByUserID = appState.currentUser?.id
        modelContext.insert(match)

        let payment = DocumentService.addPayment(
            to: invoice,
            amount: min(transaction.amount, invoice.remainingAmount),
            date: transaction.date,
            method: .transfer,
            reference: transaction.reference.isEmpty ? transaction.label : transaction.reference,
            note: "Rapprochement bancaire (\(Int(candidate.confidence * 100)) %)",
            bankTransactionID: transaction.id,
            user: appState.currentUser,
            context: modelContext
        )
        match.paymentID = payment.id

        appState.audit(
            .bankTransactionMatched,
            entityType: "BankTransaction",
            entityID: transaction.id,
            entityLabel: invoice.number,
            metadata: "confiance \(Int(candidate.confidence * 100)) %"
        )
        try? modelContext.save()
        AnalyticsService.shared.track(.transactionMatched)
    }

    private func ignore(transaction: BankTransaction) {
        let match = TransactionMatch(companyID: company.id, invoiceID: UUID(), invoiceNumber: "", confidence: 0, reasons: "Ignorée par l'utilisateur")
        match.transaction = transaction
        match.decision = .ignored
        match.decidedAt = Date()
        match.decidedByUserID = appState.currentUser?.id
        modelContext.insert(match)
        try? modelContext.save()
    }
}

private struct TransactionMatchCard: View {
    let transaction: BankTransaction
    let candidates: [MatchingEngine.Candidate]
    let onConfirm: (MatchingEngine.Candidate) -> Void
    let onIgnore: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(Formatters.money(transaction.amount, currency: transaction.currency))
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(transaction.isIncoming ? Theme.emerald : Theme.terracotta)
                    Text(transaction.counterparty.isEmpty ? transaction.label : transaction.counterparty)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(Theme.ink)
                    Text(Formatters.dayMonthYear(transaction.date))
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.inkSecondary)
                }
                Spacer()
                if let match = transaction.reconciledMatch {
                    StatusChip(label: match.decision.label, tone: match.decision == .confirmed ? .positive : .neutral, compact: true)
                }
            }

            if let best = candidates.first, transaction.reconciledMatch == nil {
                Divider().background(Theme.separator)
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Suggestion")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Theme.inkSecondary)
                        Spacer()
                        Text("\(Int(best.confidence * 100)) % de confiance")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(best.confidence >= MatchingEngine.highConfidenceThreshold ? Theme.emerald : Theme.brass)
                    }
                    Text("Facture \(best.invoiceNumber) · \(best.clientLabel)")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(Theme.ink)
                    ForEach(best.reasons, id: \.self) { reason in
                        Label(reason, systemImage: "checkmark")
                            .font(.system(size: 12))
                            .foregroundStyle(Theme.inkSecondary)
                    }
                }

                HStack(spacing: 10) {
                    Button("Rapprocher") { onConfirm(best) }
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(Theme.emerald, in: .rect(cornerRadius: 12))
                    Button("Ignorer", action: onIgnore)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.inkSecondary)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(Theme.slateTint, in: .rect(cornerRadius: 12))
                }
            } else if transaction.reconciledMatch == nil {
                Text("Aucune facture ne correspond à ce montant.")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.inkSecondary)
            } else if let match = transaction.reconciledMatch {
                Divider().background(Theme.separator)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Rapprochée avec \(match.invoiceNumber)")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(Theme.ink)
                    Text(match.reasons)
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.inkTertiary)
                }
            }
        }
        .cardSurface()
    }
}
