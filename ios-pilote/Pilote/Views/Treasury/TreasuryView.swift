import Charts
import SwiftData
import SwiftUI

/// Cash view. V1 works from invoices and recorded payments; the bank-powered
/// blocks appear only when the banking feature flag is switched on.
struct TreasuryView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        Group {
            if let company = appState.activeCompany {
                TreasuryContent(company: company)
            } else {
                ProgressView().tint(Theme.emerald)
            }
        }
        .canvasBackground()
        .navigationTitle("Trésorerie")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct TreasuryContent: View {
    let company: Company

    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext

    @Query private var invoices: [Invoice]
    @Query private var payments: [Payment]
    @Query private var transactions: [BankTransaction]
    @Query private var accounts: [BankAccount]

    @State private var horizon: Int = 30
    private var flags: FeatureFlags { FeatureFlags.shared }

    init(company: Company) {
        self.company = company
        let id = company.id
        _invoices = Query(filter: #Predicate<Invoice> { $0.companyID == id }, sort: \.dueDate)
        _payments = Query(filter: #Predicate<Payment> { $0.companyID == id }, sort: \.date, order: .reverse)
        _transactions = Query(filter: #Predicate<BankTransaction> { $0.companyID == id }, sort: \.date, order: .reverse)
        _accounts = Query(filter: #Predicate<BankAccount> { $0.companyID == id })
    }

    private var bankBalance: Decimal? {
        guard flags.bankingEnabled, !accounts.isEmpty else { return nil }
        return accounts.reduce(Decimal(0)) { $0 + $1.currentBalance }
    }

    private var metrics: TreasuryMetrics {
        MetricsService.treasury(invoices: invoices, payments: payments, transactions: transactions, bankBalance: bankBalance)
    }

    private var upcoming: [Invoice] {
        invoices
            .filter { $0.outstandingAmount > 0 && $0.status != .overdue }
            .sorted { $0.dueDate < $1.dueDate }
    }

    private var late: [Invoice] {
        invoices.filter { $0.status == .overdue }.sorted { $0.daysOverdue > $1.daysOverdue }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                PayoutCard(company: company, payments: payments)
                balanceCard
                flowTiles
                forecastCard
                if flags.bankingEnabled {
                    NavigationLink {
                        ReconciliationView(company: company)
                    } label: {
                        BankingEntryRow(
                            title: "Rapprochement bancaire",
                            subtitle: pendingMatchCount > 0 ? "\(pendingMatchCount) transaction(s) à vérifier" : "Tout est rapproché"
                        )
                    }
                    .buttonStyle(.plain)
                } else {
                    bankingTeaser
                }
                sectionList(title: "À encaisser bientôt", invoices: Array(upcoming.prefix(5)), emptyText: "Aucune facture en attente.")
                sectionList(title: "Retards de paiement", invoices: Array(late.prefix(5)), emptyText: "Aucun retard. Parfait.")
                if flags.bankingEnabled {
                    expensesSection
                }
            }
            .padding(.horizontal, Theme.hMargin)
            .padding(.bottom, 28)
        }
        .refreshable { appState.refreshDerivedState() }
        .navigationDestination(for: Invoice.self) { invoice in
            InvoiceDetailView(invoice: invoice, company: company)
        }
    }

    // MARK: - Sections

    private var balanceCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(bankBalance == nil ? "Encaissements cumulés" : "Solde actuel")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(.white.opacity(0.82))
            Text(Formatters.money(metrics.currentBalance, currency: company.currency))
                .font(.system(size: 42, weight: .bold))
                .foregroundStyle(.white)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
            if bankBalance == nil {
                Text("Basé sur vos paiements enregistrés. Connectez votre banque pour un solde réel.")
                    .font(.system(size: 13))
                    .foregroundStyle(.white.opacity(0.75))
            } else if let last = accounts.compactMap(\.lastSyncAt).max() {
                Text("Dernière synchronisation \(Formatters.relative(last))")
                    .font(.system(size: 13))
                    .foregroundStyle(.white.opacity(0.75))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(22)
        .background(
            LinearGradient(colors: [Theme.emerald, Theme.emeraldDeep], startPoint: .topLeading, endPoint: .bottomTrailing),
            in: .rect(cornerRadius: Theme.cardRadius)
        )
        .shadow(color: Theme.emerald.opacity(0.22), radius: 14, y: 7)
        .accessibilityElement(children: .combine)
    }

    private var flowTiles: some View {
        HStack(spacing: 10) {
            MetricTile(title: "Entrées ce mois", value: Formatters.money(metrics.inflowThisMonth, currency: company.currency), symbol: "arrow.down.left", tone: .positive)
            MetricTile(title: "Sorties ce mois", value: flags.bankingEnabled ? Formatters.money(metrics.outflowThisMonth, currency: company.currency) : "—", symbol: "arrow.up.right", tone: .danger)
            MetricTile(title: "Prévisionnel", value: Formatters.money(metrics.forecast(days: horizon), currency: company.currency), symbol: "chart.line.uptrend.xyaxis", tone: .info)
        }
    }

    private var forecastCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeaderLabel(title: "Prévision de trésorerie")

            Picker("Horizon", selection: $horizon) {
                Text("30 jours").tag(30)
                Text("60 jours").tag(60)
                Text("90 jours").tag(90)
            }
            .pickerStyle(.segmented)

            let points = forecastPoints
            if points.isEmpty {
                Text("Ajoutez des factures pour visualiser votre prévision.")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.inkSecondary)
                    .frame(height: 120)
            } else {
                Chart(points, id: \.date) { point in
                    AreaMark(x: .value("Date", point.date), y: .value("Solde", point.balance.doubleValue))
                        .foregroundStyle(
                            LinearGradient(colors: [Theme.emerald.opacity(0.25), Theme.emerald.opacity(0.02)], startPoint: .top, endPoint: .bottom)
                        )
                        .interpolationMethod(.monotone)
                    LineMark(x: .value("Date", point.date), y: .value("Solde", point.balance.doubleValue))
                        .foregroundStyle(Theme.emerald)
                        .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                        .interpolationMethod(.monotone)
                }
                .chartYAxis {
                    AxisMarks(position: .leading) { value in
                        AxisGridLine().foregroundStyle(Theme.separator)
                        AxisValueLabel {
                            if let amount = value.as(Double.self) {
                                Text(Formatters.moneyCompact(Decimal(amount), currency: company.currency))
                                    .font(.system(size: 10))
                                    .foregroundStyle(Theme.inkTertiary)
                            }
                        }
                    }
                }
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: 4)) { value in
                        AxisValueLabel {
                            if let date = value.as(Date.self) {
                                Text(Formatters.shortDate(date))
                                    .font(.system(size: 10))
                                    .foregroundStyle(Theme.inkTertiary)
                            }
                        }
                    }
                }
                .frame(height: 150)
                .accessibilityLabel("Prévision de trésorerie sur \(horizon) jours")
            }

            Text("Estimation calculée à partir de vos factures non réglées et de leurs échéances.")
                .font(.system(size: 12))
                .foregroundStyle(Theme.inkTertiary)
        }
        .cardSurface()
    }

    private struct ForecastPoint {
        let date: Date
        let balance: Decimal
    }

    private var forecastPoints: [ForecastPoint] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        var balance = metrics.currentBalance
        var points: [ForecastPoint] = [ForecastPoint(date: today, balance: balance)]
        let step = max(1, horizon / 12)
        for offset in stride(from: step, through: horizon, by: step) {
            guard let day = calendar.date(byAdding: .day, value: offset, to: today),
                  let previous = calendar.date(byAdding: .day, value: offset - step, to: today) else { continue }
            let inflow = invoices
                .filter { $0.outstandingAmount > 0 && $0.dueDate > previous && $0.dueDate <= day }
                .reduce(Decimal(0)) { $0 + $1.outstandingAmount }
            balance += inflow
            points.append(ForecastPoint(date: day, balance: balance))
        }
        return points.count > 1 ? points : []
    }

    private var bankingTeaser: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: "building.columns")
                    .font(.system(size: 16))
                    .foregroundStyle(Theme.brass)
                    .frame(width: 34, height: 34)
                    .background(Theme.brassTint, in: .circle)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Connexion bancaire")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                    Text("Bientôt disponible")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.inkSecondary)
                }
                Spacer()
            }
            Text("Vos dépenses et votre solde réel apparaîtront ici une fois votre banque connectée. L'intégration est prête côté application.")
                .font(.system(size: 13))
                .foregroundStyle(Theme.inkSecondary)
            NavigationLink {
                BankConnectionView(company: company)
            } label: {
                Text("Voir la configuration")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.emerald)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }

    private var expensesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeaderLabel(title: "Dépenses à venir")
            let outgoing = transactions.filter { $0.amount < 0 }.prefix(5)
            if outgoing.isEmpty {
                Text("Aucune dépense synchronisée.")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.inkSecondary)
            } else {
                ForEach(Array(outgoing)) { transaction in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(transaction.label)
                                .font(.system(size: 15, weight: .medium))
                                .foregroundStyle(Theme.ink)
                            Text(Formatters.shortDate(transaction.date))
                                .font(.system(size: 12))
                                .foregroundStyle(Theme.inkSecondary)
                        }
                        Spacer()
                        Text(Formatters.money(transaction.amount, currency: transaction.currency))
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Theme.terracotta)
                    }
                }
            }
        }
        .cardSurface()
    }

    private func sectionList(title: String, invoices: [Invoice], emptyText: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeaderLabel(title: title)
            if invoices.isEmpty {
                Text(emptyText)
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.inkSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                ForEach(invoices) { invoice in
                    NavigationLink(value: invoice) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(invoice.clientLabel)
                                    .font(.system(size: 15, weight: .medium))
                                    .foregroundStyle(Theme.ink)
                                Text("\(invoice.number) · \(invoice.status == .overdue ? "retard de \(Formatters.plural(max(invoice.daysOverdue, 0), "jour", "jours"))" : "échéance \(Formatters.shortDate(invoice.dueDate))")")
                                    .font(.system(size: 12))
                                    .foregroundStyle(Theme.inkSecondary)
                            }
                            Spacer()
                            Text(Formatters.money(invoice.outstandingAmount, currency: invoice.currency))
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(invoice.status == .overdue ? Theme.terracotta : Theme.emerald)
                        }
                    }
                    .buttonStyle(.plain)
                    if invoice.id != invoices.last?.id {
                        Divider().background(Theme.separator)
                    }
                }
            }
        }
        .cardSurface()
    }

    private var pendingMatchCount: Int {
        transactions.filter { $0.isIncoming && $0.reconciledMatch == nil }.count
    }
}

struct BankingEntryRow: View {
    let title: String
    let subtitle: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "arrow.left.arrow.right")
                .font(.system(size: 15))
                .foregroundStyle(Theme.emerald)
                .frame(width: 36, height: 36)
                .background(Theme.emeraldTint, in: .circle)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                Text(subtitle)
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.inkSecondary)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.inkTertiary)
        }
        .cardSurface()
    }
}
