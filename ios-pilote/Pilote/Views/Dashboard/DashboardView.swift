import Charts
import SwiftData
import SwiftUI

/// "Where is my business financially?" — answered in under ten seconds.
struct DashboardView: View {
    @Environment(AppState.self) private var appState
    @Binding var selectedTab: AppTab

    var body: some View {
        NavigationStack {
            Group {
                if let company = appState.activeCompany {
                    DashboardContent(company: company, selectedTab: $selectedTab)
                } else {
                    ProgressView().tint(Theme.emerald)
                }
            }
            .canvasBackground()
        }
    }
}

private struct DashboardContent: View {
    let company: Company
    @Binding var selectedTab: AppTab

    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext

    @Query private var invoices: [Invoice]
    @Query private var quotes: [Quote]
    @Query private var payments: [Payment]
    @Query private var chantiers: [Chantier]
    @Query private var stockItems: [StockItem]

    @State private var range: CashRange = .week
    @State private var newInvoice: Invoice?
    @State private var newQuote: Quote?
    @State private var isCreatingCustomer = false
    @State private var paymentTarget: Invoice?
    @State private var reminderTarget: Invoice?
    @State private var isShowingNotifications = false
    @State private var isShowingSearch = false
    @State private var showsStock = false

    init(company: Company, selectedTab: Binding<AppTab>) {
        self.company = company
        _selectedTab = selectedTab
        let id = company.id
        _invoices = Query(filter: #Predicate<Invoice> { $0.companyID == id }, sort: \.issueDate, order: .reverse)
        _quotes = Query(filter: #Predicate<Quote> { $0.companyID == id }, sort: \.issueDate, order: .reverse)
        _payments = Query(filter: #Predicate<Payment> { $0.companyID == id }, sort: \.date, order: .reverse)
        _chantiers = Query(filter: #Predicate<Chantier> { $0.companyID == id }, sort: \.createdAt, order: .reverse)
        _stockItems = Query(filter: #Predicate<StockItem> { $0.companyID == id }, sort: \.name)
    }

    private var metrics: DashboardMetrics {
        MetricsService.dashboard(invoices: invoices, quotes: quotes, payments: payments)
    }

    private var series: [CashPoint] {
        MetricsService.cashSeries(range: range, invoices: invoices, payments: payments)
    }

    private var tasks: [DashboardTask] {
        DashboardTask.build(invoices: invoices, quotes: quotes)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                header
                PilotageTeaser(
                    company: company,
                    payments: payments,
                    chantiers: chantiers,
                    overdueCount: invoices.filter { $0.status == .overdue }.count
                ) { selectedTab = .pilotage }
                HeroCashCard(metrics: metrics, currency: company.currency)
                metricTiles
                if !chantiers.isEmpty || !stockItems.isEmpty {
                    chantierTiles
                }
                CashChartCard(range: $range, points: series, currency: company.currency)
                todoSection
                quickActions
                if invoices.isEmpty && quotes.isEmpty {
                    EmptyStateView(
                        symbol: "sparkles",
                        title: "Commencez par un document",
                        message: "Créez votre premier devis ou votre première facture en moins d'une minute.",
                        actionLabel: "Créer une facture",
                        action: createInvoice
                    )
                    .cardSurface()
                }
            }
            .padding(.horizontal, Theme.hMargin)
            .padding(.bottom, 24)
        }
        .refreshable { appState.refreshDerivedState() }
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(isPresented: $showsStock) { StockView() }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { isShowingSearch = true } label: {
                    Image(systemName: "magnifyingglass")
                }
                .accessibilityLabel("Rechercher")
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button { isShowingNotifications = true } label: {
                    Image(systemName: "bell")
                }
                .accessibilityLabel("Notifications")
            }
        }
        .sheet(item: $newInvoice) { invoice in
            InvoiceEditorView(invoice: invoice, company: company, isNew: true)
        }
        .sheet(item: $newQuote) { quote in
            QuoteEditorView(quote: quote, company: company, isNew: true)
        }
        .sheet(isPresented: $isCreatingCustomer) {
            CustomerEditorView(customer: nil, company: company)
        }
        .sheet(item: $paymentTarget) { invoice in
            PaymentEditorView(invoice: invoice)
        }
        .sheet(item: $reminderTarget) { invoice in
            ReminderComposerView(invoice: invoice, company: company)
        }
        .sheet(isPresented: $isShowingNotifications) {
            NotificationsView(company: company)
        }
        .sheet(isPresented: $isShowingSearch) {
            GlobalSearchView(company: company)
        }
    }

    // MARK: - Sections

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Bonjour \(appState.currentUser?.firstName.isEmpty == false ? appState.currentUser!.firstName : company.displayName)")
                .font(.system(size: 30, weight: .bold))
                .foregroundStyle(Theme.ink)
            Text(Formatters.monthYear(Date()))
                .font(.system(size: 16))
                .foregroundStyle(Theme.inkSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 4)
    }

    private var metricTiles: some View {
        HStack(spacing: 10) {
            MetricTile(
                title: "À encaisser",
                value: Formatters.money(metrics.toCollect, currency: company.currency),
                symbol: "wallet.bifold",
                tone: .positive
            )
            MetricTile(
                title: "En retard",
                value: Formatters.money(metrics.overdue, currency: company.currency),
                symbol: "exclamationmark.circle",
                tone: .danger
            )
            MetricTile(
                title: "Devis en attente",
                value: Formatters.money(metrics.pendingQuotes, currency: company.currency),
                symbol: "clock",
                tone: .warning
            )
        }
    }

    private var chantierTiles: some View {
        let active = chantiers.filter { $0.status == .inProgress }
        let averageProgress = chantiers.isEmpty ? 0 : chantiers.map(\.globalProgress).reduce(0, +) / chantiers.count
        let critical = stockItems.filter { $0.health == .critical }.count
        return HStack(spacing: 10) {
            Button { selectedTab = .chantiers } label: {
                MetricTile(
                    title: "Chantiers actifs",
                    value: "\(active.count)",
                    symbol: "hammer",
                    tone: .positive
                )
            }
            .buttonStyle(.plain)
            Button { selectedTab = .chantiers } label: {
                MetricTile(
                    title: "Progression moyenne",
                    value: "\(averageProgress) %",
                    symbol: "chart.line.uptrend.xyaxis",
                    tone: .info
                )
            }
            .buttonStyle(.plain)
            Button { showsStock = true } label: {
                MetricTile(
                    title: "Stock critique",
                    value: "\(critical)",
                    symbol: "shippingbox",
                    tone: critical > 0 ? .danger : .neutral
                )
            }
            .buttonStyle(.plain)
        }
        .accessibilityElement(children: .contain)
    }

    private var todoSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeaderLabel(title: "À faire")

            if tasks.isEmpty {
                HStack(spacing: 10) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(Theme.emerald)
                    Text("Rien d'urgent aujourd'hui. Tout est à jour.")
                        .font(.system(size: 14))
                        .foregroundStyle(Theme.inkSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 6)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(tasks.prefix(4).enumerated()), id: \.element.id) { index, task in
                        TaskRow(task: task) { handle(task) }
                        if index < min(tasks.count, 4) - 1 {
                            Divider().background(Theme.separator)
                        }
                    }
                }
            }
        }
        .cardSurface()
    }

    private var quickActions: some View {
        HStack(spacing: 10) {
            QuickActionButton(title: "Devis", symbol: "doc.plaintext", action: createQuote)
            QuickActionButton(title: "Facture", symbol: "doc.text", action: createInvoice)
            QuickActionButton(title: "Paiement", symbol: "creditcard", action: openPayment)
            QuickActionButton(title: "Client", symbol: "person.badge.plus") { isCreatingCustomer = true }
        }
    }

    // MARK: - Actions

    private func createInvoice() {
        newInvoice = DocumentService.makeInvoice(company: company, customer: nil, context: modelContext)
    }

    private func createQuote() {
        newQuote = DocumentService.makeQuote(company: company, customer: nil, context: modelContext)
    }

    private func openPayment() {
        let open = invoices.filter { $0.outstandingAmount > 0 }
        paymentTarget = open.sorted { $0.dueDate < $1.dueDate }.first
        if paymentTarget == nil { selectedTab = .documents }
    }

    private func handle(_ task: DashboardTask) {
        switch task.action {
        case .remind(let invoice): reminderTarget = invoice
        case .openDocuments: selectedTab = .documents
        case .recordPayment(let invoice): paymentTarget = invoice
        case .sendInvoice(let invoice):
            DocumentService.markSent(invoice: invoice, user: appState.currentUser, context: modelContext)
        }
    }
}

// MARK: - Hero card

private struct HeroCashCard: View {
    let metrics: DashboardMetrics
    let currency: String
    @State private var appeared = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Encaissés ce mois")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(.white.opacity(0.82))

            Text(Formatters.money(metrics.collectedThisMonth, currency: currency))
                .font(.system(size: 46, weight: .bold))
                .foregroundStyle(.white)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
                .contentTransition(.numericText())

            if let delta = metrics.monthDelta {
                HStack(spacing: 8) {
                    Image(systemName: delta >= 0 ? "arrow.up.right" : "arrow.down.right")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(Theme.emeraldDeep)
                        .frame(width: 22, height: 22)
                        .background(.white.opacity(0.9), in: .circle)
                    Text("\(Formatters.signedPercent(delta)) vs mois dernier")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(.white.opacity(0.9))
                }
            } else {
                Text("Premier mois de suivi")
                    .font(.system(size: 14))
                    .foregroundStyle(.white.opacity(0.75))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(22)
        .background(
            LinearGradient(
                colors: [Theme.emerald, Theme.emeraldDeep],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: .rect(cornerRadius: Theme.cardRadius)
        )
        .shadow(color: Theme.emerald.opacity(0.25), radius: 16, x: 0, y: 8)
        .scaleEffect(appeared || reduceMotion ? 1 : 0.96)
        .opacity(appeared || reduceMotion ? 1 : 0)
        .onAppear {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) { appeared = true }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Metric tile

struct MetricTile: View {
    let title: String
    let value: String
    let symbol: String
    let tone: StatusTone

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Theme.inkSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(value)
                .font(.system(size: 19, weight: .bold))
                .foregroundStyle(tone.foreground)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Image(systemName: symbol)
                .font(.system(size: 13))
                .foregroundStyle(tone.foreground)
                .frame(width: 28, height: 28)
                .background(tone.background, in: .circle)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface(padding: 14, radius: Theme.tileRadius)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title) : \(value)")
    }
}

// MARK: - Chart

private struct CashChartCard: View {
    @Binding var range: CashRange
    let points: [CashPoint]
    let currency: String

    var body: some View {
        VStack(spacing: 14) {
            Picker("Période", selection: $range) {
                ForEach(CashRange.allCases) { value in
                    Text(value.label).tag(value)
                }
            }
            .pickerStyle(.segmented)

            if points.allSatisfy({ $0.received == 0 && $0.expected == 0 }) {
                VStack(spacing: 6) {
                    Image(systemName: "chart.line.uptrend.xyaxis")
                        .font(.system(size: 22))
                        .foregroundStyle(Theme.inkTertiary)
                    Text("Aucun mouvement sur cette période.")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.inkSecondary)
                }
                .frame(height: 170)
            } else {
                Chart {
                    ForEach(points) { point in
                        AreaMark(
                            x: .value("Date", point.date),
                            y: .value("Encaissé", point.received.doubleValue)
                        )
                        .foregroundStyle(
                            LinearGradient(
                                colors: [Theme.emerald.opacity(0.28), Theme.emerald.opacity(0.02)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .interpolationMethod(.monotone)

                        LineMark(
                            x: .value("Date", point.date),
                            y: .value("Encaissé", point.received.doubleValue),
                            series: .value("Série", "Encaissés")
                        )
                        .foregroundStyle(Theme.emerald)
                        .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                        .interpolationMethod(.monotone)

                        LineMark(
                            x: .value("Date", point.date),
                            y: .value("Attendu", point.expected.doubleValue),
                            series: .value("Série", "Attendus")
                        )
                        .foregroundStyle(Theme.emerald.opacity(0.55))
                        .lineStyle(StrokeStyle(lineWidth: 2, dash: [5, 4]))
                        .interpolationMethod(.monotone)
                    }
                }
                .chartLegend(.hidden)
                .chartYAxis {
                    AxisMarks(position: .leading) { value in
                        AxisGridLine().foregroundStyle(Theme.separator)
                        AxisValueLabel {
                            if let amount = value.as(Double.self) {
                                Text(Formatters.moneyCompact(Decimal(amount), currency: currency))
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
                                Text(range.usesMonthlyBuckets ? Formatters.monthYear(date).prefix(4).description : Formatters.shortDate(date))
                                    .font(.system(size: 10))
                                    .foregroundStyle(Theme.inkTertiary)
                            }
                        }
                    }
                }
                .frame(height: 170)
                .accessibilityLabel("Graphique des encaissements sur \(range.label)")
            }

            HStack(spacing: 18) {
                LegendItem(color: Theme.emerald, label: "Encaissés", dashed: false)
                LegendItem(color: Theme.emerald.opacity(0.55), label: "Attendus", dashed: true)
            }
        }
        .cardSurface()
    }
}

private struct LegendItem: View {
    let color: Color
    let label: String
    let dashed: Bool

    var body: some View {
        HStack(spacing: 6) {
            Capsule()
                .strokeBorder(color, style: StrokeStyle(lineWidth: 2.5, dash: dashed ? [4, 3] : []))
                .frame(width: 22, height: 2.5)
            Text(label)
                .font(.system(size: 12))
                .foregroundStyle(Theme.inkSecondary)
        }
    }
}

// MARK: - To-do

struct DashboardTask: Identifiable {
    enum Action {
        case remind(Invoice)
        case recordPayment(Invoice)
        case sendInvoice(Invoice)
        case openDocuments
    }

    let id: String
    let title: String
    let subtitle: String
    let symbol: String
    let tone: StatusTone
    let actionLabel: String
    let action: Action

    static func build(invoices: [Invoice], quotes: [Quote]) -> [DashboardTask] {
        var tasks: [DashboardTask] = []
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let weekEnd = calendar.date(byAdding: .day, value: 7, to: today) ?? today

        for invoice in invoices.filter({ $0.status == .overdue }).sorted(by: { $0.daysOverdue > $1.daysOverdue }).prefix(2) {
            tasks.append(DashboardTask(
                id: "overdue-\(invoice.id)",
                title: "Facture \(invoice.number) en retard",
                subtitle: "depuis \(Formatters.plural(max(invoice.daysOverdue, 0), "jour", "jours")) · \(invoice.clientLabel)",
                symbol: "exclamationmark.circle",
                tone: .danger,
                actionLabel: "Relancer",
                action: .remind(invoice)
            ))
        }

        for invoice in invoices.filter({ $0.status == .draft && !$0.sortedItems.isEmpty }).prefix(1) {
            tasks.append(DashboardTask(
                id: "draft-\(invoice.id)",
                title: "Facture \(invoice.number) prête à envoyer",
                subtitle: invoice.clientLabel,
                symbol: "paperplane",
                tone: .info,
                actionLabel: "Envoyer",
                action: .sendInvoice(invoice)
            ))
        }

        for quote in quotes.filter({ $0.status == .sent }).sorted(by: { $0.expiryDate < $1.expiryDate }).prefix(1) {
            let days = calendar.dateComponents([.day], from: today, to: quote.expiryDate).day ?? 0
            if days <= 10 {
                tasks.append(DashboardTask(
                    id: "quote-\(quote.id)",
                    title: "Relancer \(quote.clientLabel)",
                    subtitle: "devis \(quote.number) expire dans \(Formatters.plural(max(days, 0), "jour", "jours"))",
                    symbol: "person.crop.circle.badge.clock",
                    tone: .warning,
                    actionLabel: "Voir",
                    action: .openDocuments
                ))
            }
        }

        let dueSoon = invoices.filter { $0.outstandingAmount > 0 && $0.status != .overdue && $0.dueDate <= weekEnd }
        if !dueSoon.isEmpty {
            tasks.append(DashboardTask(
                id: "duesoon",
                title: "\(Formatters.plural(dueSoon.count, "facture arrive", "factures arrivent")) à échéance",
                subtitle: "cette semaine",
                symbol: "calendar",
                tone: .positive,
                actionLabel: "Voir",
                action: .openDocuments
            ))
        }
        return tasks
    }
}

private struct TaskRow: View {
    let task: DashboardTask
    let action: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: task.symbol)
                .font(.system(size: 15))
                .foregroundStyle(task.tone.foreground)
                .frame(width: 34, height: 34)
                .background(task.tone.background, in: .circle)

            VStack(alignment: .leading, spacing: 2) {
                Text(task.title)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                Text(task.subtitle)
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.inkSecondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)

            Button(task.actionLabel, action: action)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.emerald)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(Theme.emeraldTint, in: .capsule)
        }
        .padding(.vertical, 10)
    }
}

private struct QuickActionButton: View {
    let title: String
    let symbol: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: symbol)
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(Theme.emerald)
                Text("+ \(title)")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, minHeight: 74)
            .background(Theme.surface, in: .rect(cornerRadius: Theme.tileRadius))
            .shadow(color: .black.opacity(0.04), radius: 8, y: 3)
        }
        .accessibilityLabel("Créer : \(title)")
    }
}
