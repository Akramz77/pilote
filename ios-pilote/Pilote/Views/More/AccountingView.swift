import SwiftData
import SwiftUI

/// V3 — accounting preparation. Shows month-by-month readiness computed from
/// real rows, and never claims an export is legally compliant.
struct AccountingView: View {
    let company: Company

    @Environment(\.modelContext) private var modelContext
    @Query private var invoices: [Invoice]
    @Query private var transactions: [BankTransaction]
    @Query private var categories: [AccountingCategory]

    @State private var exportURL: URL?
    private var flags: FeatureFlags { FeatureFlags.shared }

    init(company: Company) {
        self.company = company
        let id = company.id
        _invoices = Query(filter: #Predicate<Invoice> { $0.companyID == id })
        _transactions = Query(filter: #Predicate<BankTransaction> { $0.companyID == id })
        _categories = Query(filter: #Predicate<AccountingCategory> { $0.companyID == id }, sort: \.name)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                if !flags.accountingEnabled {
                    InfoNote(
                        text: "Le module comptable arrive en version 3. Vous pouvez l'activer dès maintenant dans Plus › Fonctionnalités pour le découvrir.",
                        symbol: "hourglass"
                    )
                }

                ForEach(monthSummaries) { summary in
                    MonthReadinessCard(summary: summary)
                }

                if monthSummaries.isEmpty {
                    EmptyStateView(
                        symbol: "doc.text.magnifyingglass",
                        title: "Rien à préparer",
                        message: "Dès que vous émettez des factures, votre dossier mensuel se construit ici."
                    )
                    .cardSurface()
                }

                VStack(alignment: .leading, spacing: 12) {
                    SectionHeaderLabel(title: "Catégories")
                    ForEach(categories.prefix(8)) { category in
                        HStack {
                            Text(category.name)
                                .font(.system(size: 15))
                                .foregroundStyle(Theme.ink)
                            Spacer()
                            Text(category.parentName)
                                .font(.system(size: 12))
                                .foregroundStyle(Theme.inkTertiary)
                        }
                        if category.id != categories.prefix(8).last?.id {
                            Divider().background(Theme.separator)
                        }
                    }
                    if categories.isEmpty {
                        Text("Les catégories seront créées automatiquement à la première synchronisation bancaire.")
                            .font(.system(size: 13))
                            .foregroundStyle(Theme.inkSecondary)
                    }
                }
                .cardSurface()

                Button("Préparer pour mon comptable") { export() }
                    .buttonStyle(PrimaryButtonStyle())

                Text("L'export regroupe vos factures et, le cas échéant, vos transactions catégorisées au format CSV. Il ne constitue pas un format comptable réglementaire.")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.inkTertiary)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, Theme.hMargin)
            .padding(.bottom, 28)
        }
        .canvasBackground()
        .navigationTitle("Comptabilité")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .sheet(item: Binding(
            get: { exportURL.map { ExportFile(url: $0) } },
            set: { if $0 == nil { exportURL = nil } }
        )) { file in
            ShareSheet(items: [file.url])
        }
    }

    private var monthSummaries: [AccountingMonthSummary] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: invoices.filter { $0.status != .draft }) { invoice in
            calendar.dateInterval(of: .month, for: invoice.issueDate)?.start ?? invoice.issueDate
        }
        return grouped
            .map { month, monthInvoices in
                let monthTransactions = transactions.filter {
                    calendar.dateInterval(of: .month, for: $0.date)?.start == month
                }
                return AccountingMonthSummary(
                    month: month,
                    categorizedTransactions: monthTransactions.filter { $0.categoryID != nil }.count,
                    totalTransactions: monthTransactions.count,
                    invoiceCount: monthInvoices.count,
                    missingReceipts: monthTransactions.filter { $0.amount < 0 && $0.categoryID == nil }.count,
                    transactionsToReview: monthTransactions.filter { $0.isIncoming && $0.reconciledMatch == nil }.count
                )
            }
            .sorted { $0.month > $1.month }
    }

    private func export() {
        var csv = "type;numero;client;date_emission;date_echeance;total_ht;tva;total_ttc;encaisse;statut\n"
        for invoice in invoices.filter({ $0.status != .draft }).sorted(by: { $0.issueDate < $1.issueDate }) {
            let totals = invoice.totals
            let row = [
                "facture",
                invoice.number,
                invoice.clientLabel.replacingOccurrences(of: ";", with: ","),
                ISO8601DateFormatter.dateOnly.string(from: invoice.issueDate),
                ISO8601DateFormatter.dateOnly.string(from: invoice.dueDate),
                "\(totals.netHT)",
                "\(totals.vat)",
                "\(totals.totalTTC)",
                "\(invoice.paidAmount)",
                invoice.status.label
            ].joined(separator: ";")
            csv.append(row + "\n")
        }
        for transaction in transactions.sorted(by: { $0.date < $1.date }) {
            let category = categories.first { $0.id == transaction.categoryID }?.name ?? "À classer"
            let row = [
                "transaction",
                transaction.externalTransactionID,
                transaction.counterparty.replacingOccurrences(of: ";", with: ","),
                ISO8601DateFormatter.dateOnly.string(from: transaction.date),
                "",
                "\(transaction.amount)",
                "",
                "\(transaction.amount)",
                "",
                category
            ].joined(separator: ";")
            csv.append(row + "\n")
        }

        let name = "pilote-export-\(Calendar.current.component(.year, from: Date())).csv"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        do {
            try csv.write(to: url, atomically: true, encoding: .utf8)
            exportURL = url
            AnalyticsService.shared.track(.accountingExported)
        } catch {
            print("[Accounting] export failed: \(error.localizedDescription)")
        }
    }
}

struct ExportFile: Identifiable {
    let id = UUID()
    let url: URL
}

private struct MonthReadinessCard: View {
    let summary: AccountingMonthSummary

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(Formatters.monthYear(summary.month).uppercased())
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.inkSecondary)
                    .kerning(0.8)
                Spacer()
                Text("\(summary.completenessPercent) % prêt")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(summary.completenessPercent >= 90 ? Theme.emerald : Theme.brass)
            }

            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.slateTint)
                    Capsule()
                        .fill(summary.completenessPercent >= 90 ? Theme.emerald : Theme.brass)
                        .frame(width: geometry.size.width * CGFloat(summary.completeness))
                }
            }
            .frame(height: 6)

            VStack(alignment: .leading, spacing: 6) {
                readinessLine(ok: true, text: "\(summary.invoiceCount) factures clients")
                if summary.totalTransactions > 0 {
                    readinessLine(ok: summary.categorizedTransactions == summary.totalTransactions, text: "\(summary.categorizedTransactions)/\(summary.totalTransactions) transactions catégorisées")
                }
                if summary.transactionsToReview > 0 {
                    readinessLine(ok: false, text: "\(summary.transactionsToReview) transactions à vérifier")
                }
                if summary.missingReceipts > 0 {
                    readinessLine(ok: false, text: "\(summary.missingReceipts) justificatifs manquants")
                }
            }
        }
        .cardSurface()
    }

    private func readinessLine(ok: Bool, text: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: ok ? "checkmark" : "exclamationmark.triangle")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(ok ? Theme.emerald : Theme.brass)
            Text(text)
                .font(.system(size: 14))
                .foregroundStyle(Theme.inkSecondary)
        }
    }
}

extension ISO8601DateFormatter {
    nonisolated static let dateOnly: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withFullDate]
        return formatter
    }()
}
