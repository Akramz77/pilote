import SwiftData
import SwiftUI

/// The business cockpit: what you can pay yourself, which jobs earn or lose money,
/// who to chase, and every on-site action one tap away.
struct PilotageView: View {
    @Environment(AppState.self) private var appState
    @Binding var selectedTab: AppTab

    var body: some View {
        NavigationStack {
            Group {
                if let company = appState.activeCompany {
                    PilotageContent(company: company, selectedTab: $selectedTab)
                        .id(company.id)
                } else {
                    ProgressView().tint(Theme.emerald)
                }
            }
            .canvasBackground()
            .navigationTitle("Pilotage")
        }
    }
}

private enum PilotAction: String, CaseIterable, Identifiable {
    case ticket, hours, amendment, aiQuote, photo

    var id: String { rawValue }
    var title: String {
        switch self {
        case .ticket: "Ajouter un ticket"
        case .hours: "Noter des heures"
        case .amendment: "Faire signer un avenant"
        case .aiQuote: "Devis avec l'IA"
        case .photo: "Photo analysée par l'IA"
        }
    }
    var symbol: String {
        switch self {
        case .ticket: "receipt"
        case .hours: "clock"
        case .amendment: "signature"
        case .aiQuote: "sparkles"
        case .photo: "camera.viewfinder"
        }
    }
}

private enum PilotSheet: Identifiable {
    case ticket(Chantier)
    case hours(Chantier)
    case amendment(Chantier)
    case aiQuote(Chantier)
    case photoPicker(Chantier)
    case newPhoto(Chantier, Data)
    case quote(Quote)
    case reminder(Invoice)
    case settings

    var id: String {
        switch self {
        case .ticket(let c): "ticket-\(c.id)"
        case .hours(let c): "hours-\(c.id)"
        case .amendment(let c): "amendment-\(c.id)"
        case .aiQuote(let c): "aiQuote-\(c.id)"
        case .photoPicker(let c): "picker-\(c.id)"
        case .newPhoto(let c, _): "photo-\(c.id)"
        case .quote(let q): "quote-\(q.id)"
        case .reminder(let i): "reminder-\(i.id)"
        case .settings: "settings"
        }
    }
}

private struct ChantierRoute: Hashable {
    let chantier: Chantier
    let section: ChantierDetailView.Section
}

private struct PilotageContent: View {
    let company: Company
    @Binding var selectedTab: AppTab

    @Environment(AppState.self) private var appState

    @Query private var chantiers: [Chantier]
    @Query private var expenses: [ChantierExpense]
    @Query private var entries: [ChantierTimeEntry]
    @Query private var amendments: [ChantierAmendment]
    @Query private var payments: [Payment]
    @Query private var invoices: [Invoice]
    @Query private var quotes: [Quote]

    @State private var sheet: PilotSheet?
    @State private var nextSheet: PilotSheet?
    @State private var signing: ChantierAmendment?
    @State private var pendingSignature: ChantierAmendment?
    @State private var pendingAction: PilotAction?
    @State private var needsChantier = false
    @State private var route: ChantierRoute?
    @State private var openedInvoice: Invoice?
    @State private var openedQuote: Quote?

    init(company: Company, selectedTab: Binding<AppTab>) {
        self.company = company
        _selectedTab = selectedTab
        let id = company.id
        _chantiers = Query(filter: #Predicate<Chantier> { $0.companyID == id }, sort: \.createdAt, order: .reverse)
        _expenses = Query(filter: #Predicate<ChantierExpense> { $0.companyID == id })
        _entries = Query(filter: #Predicate<ChantierTimeEntry> { $0.companyID == id })
        _amendments = Query(filter: #Predicate<ChantierAmendment> { $0.companyID == id })
        _payments = Query(filter: #Predicate<Payment> { $0.companyID == id })
        _invoices = Query(filter: #Predicate<Invoice> { $0.companyID == id }, sort: \.issueDate, order: .reverse)
        _quotes = Query(filter: #Predicate<Quote> { $0.companyID == id }, sort: \.issueDate, order: .reverse)
    }

    private var openChantiers: [Chantier] { chantiers.filter { $0.status != .done } }

    private var profits: [(chantier: Chantier, profit: ChantierProfit)] {
        let prefs = CompanyPrefs(companyID: company.id)
        return openChantiers.map { chantier in
            (chantier, PilotageService.profit(
                chantier: chantier,
                expenses: expenses.filter { $0.chantierID == chantier.id },
                entries: entries.filter { $0.chantierID == chantier.id },
                amendments: amendments.filter { $0.chantierID == chantier.id },
                prefs: prefs
            ))
        }
        // Losing jobs first, then thin margins, then the rest.
        .sorted { rank($0.1) < rank($1.1) }
    }

    private func rank(_ p: ChantierProfit) -> Int {
        switch p.verdict {
        case .loss: 0
        case .thin: 1
        case .healthy: 2
        case .noData: 3
        }
    }

    private var overdue: [Invoice] {
        invoices.filter { $0.status == .overdue }.sorted { $0.daysOverdue > $1.daysOverdue }
    }

    private var draftInvoices: [Invoice] { invoices.filter { $0.status == .draft && !$0.sortedItems.isEmpty } }
    private var draftQuotes: [Quote] { quotes.filter { $0.status == .draft && !$0.sortedItems.isEmpty } }
    private var unsigned: [ChantierAmendment] { amendments.filter { !$0.isSigned } }

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                if invoices.isEmpty && chantiers.isEmpty && !company.isDemo {
                    exampleCard
                }
                PayoutHero(company: company, payments: payments, expenses: expenses) { sheet = .settings }
                actionsSection
                profitSection
                if !unsigned.isEmpty { amendmentSection }
                clientsSection
                sendCheckSection
                Label("Vos calculs restent sur l'iPhone et fonctionnent sans réseau. Les fonctions IA (Google Gemini) demandent une connexion.", systemImage: "wifi.slash")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.inkTertiary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxWidth: 720)
            .padding(.horizontal, Theme.hMargin)
            .padding(.top, 4)
            .padding(.bottom, 28)
            .frame(maxWidth: .infinity)
        }
        .refreshable { appState.refreshDerivedState() }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { sheet = .settings } label: { Image(systemName: "slider.horizontal.3") }
                    .accessibilityLabel("Réglages de pilotage")
            }
        }
        .sheet(item: $sheet, onDismiss: presentNext) { item in
            sheetContent(item)
        }
        .fullScreenCover(item: $signing) { amendment in
            if let chantier = chantiers.first(where: { $0.id == amendment.chantierID }) {
                AmendmentSignView(amendment: amendment, chantier: chantier, company: company)
            }
        }
        .confirmationDialog(
            "Sur quel chantier ?",
            isPresented: Binding(get: { pendingAction != nil }, set: { if !$0 { pendingAction = nil } }),
            titleVisibility: .visible,
            presenting: pendingAction
        ) { action in
            ForEach(openChantiers) { chantier in
                Button(chantier.name) { perform(action, on: chantier) }
            }
            Button("Annuler", role: .cancel) {}
        }
        .alert("Créez d'abord un chantier", isPresented: $needsChantier) {
            Button("Aller aux chantiers") { selectedTab = .chantiers }
            Button("Annuler", role: .cancel) {}
        } message: {
            Text("Tickets, heures, avenants et IA sont rattachés à un chantier en cours.")
        }
        .navigationDestination(item: $route) { route in
            ChantierDetailView(chantier: route.chantier, company: company, initialSection: route.section)
        }
        .navigationDestination(item: $openedInvoice) { InvoiceDetailView(invoice: $0, company: company) }
        .navigationDestination(item: $openedQuote) { QuoteDetailView(quote: $0, company: company) }
    }

    // MARK: - Actions

    private func start(_ action: PilotAction) {
        if openChantiers.isEmpty {
            needsChantier = true
        } else if openChantiers.count == 1 {
            perform(action, on: openChantiers[0])
        } else {
            pendingAction = action
        }
    }

    private func perform(_ action: PilotAction, on chantier: Chantier) {
        switch action {
        case .ticket: sheet = .ticket(chantier)
        case .hours: sheet = .hours(chantier)
        case .amendment: sheet = .amendment(chantier)
        case .aiQuote: sheet = .aiQuote(chantier)
        case .photo: sheet = .photoPicker(chantier)
        }
    }

    /// Chains a follow-up screen once the current sheet has fully closed.
    private func presentNext() {
        if let next = nextSheet {
            nextSheet = nil
            sheet = next
        } else if let amendment = pendingSignature {
            pendingSignature = nil
            signing = amendment
        }
    }

    @ViewBuilder
    private func sheetContent(_ item: PilotSheet) -> some View {
        switch item {
        case .ticket(let chantier): ExpenseSheet(chantier: chantier, company: company)
        case .hours(let chantier): HoursSheet(chantier: chantier, company: company)
        case .amendment(let chantier):
            AmendmentSheet(chantier: chantier, company: company, count: amendments.filter { $0.chantierID == chantier.id }.count) {
                pendingSignature = $0
            }
        case .aiQuote(let chantier):
            AIQuoteSheet(chantier: chantier, company: company) { nextSheet = .quote($0) }
        case .photoPicker(let chantier):
            SitePhotoPicker { nextSheet = .newPhoto(chantier, $0) }
                .presentationDetents([.medium, .large])
        case .newPhoto(let chantier, let data): NewPhotoSheet(chantier: chantier, imageData: data)
        case .quote(let quote): QuoteEditorView(quote: quote, company: company, isNew: true)
        case .reminder(let invoice): ReminderComposerView(invoice: invoice, company: company)
        case .settings: PilotageSettingsView(company: company)
        }
    }

    // MARK: - Sections

    private var exampleCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Découvrez le pilotage avec un exemple")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Theme.ink)
            Text("Une entreprise fictive avec chantiers, tickets et factures. Vos vraies données ne sont pas mélangées.")
                .font(.system(size: 14))
                .foregroundStyle(Theme.inkSecondary)
            Button("Voir l'exemple") { appState.enterDemoMode() }
                .buttonStyle(PrimaryButtonStyle())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }

    private var actionsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeaderLabel(title: "Sur le terrain")
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 10)], spacing: 10) {
                ForEach(PilotAction.allCases) { action in
                    let isAI = action == .aiQuote || action == .photo
                    Button { start(action) } label: {
                        VStack(alignment: .leading, spacing: 10) {
                            Image(systemName: action.symbol)
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(isAI ? Theme.azure : Theme.emerald)
                                .frame(width: 38, height: 38)
                                .background(isAI ? Theme.azureTint : Theme.emeraldTint, in: .rect(cornerRadius: 12))
                            Text(action.title)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(Theme.ink)
                                .multilineTextAlignment(.leading)
                                .lineLimit(2, reservesSpace: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .cardSurface(padding: 14, radius: Theme.tileRadius)
                    }
                    .buttonStyle(PressScaleStyle())
                }
            }
        }
    }

    private var profitSection: some View {
        let losing = profits.filter { $0.profit.verdict == .loss }.count
        return VStack(alignment: .leading, spacing: 12) {
            SectionHeaderLabel(title: "Chantiers : gagné ou perdu ?")
            if losing > 0 {
                Label(Formatters.plural(losing, "chantier vous fait perdre de l'argent", "chantiers vous font perdre de l'argent"), systemImage: "exclamationmark.triangle.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.terracotta)
            }
            if profits.isEmpty {
                EmptyStateView(symbol: "hammer", title: "Aucun chantier en cours", message: "Créez un chantier pour suivre sa marge en direct.", actionLabel: "Aller aux chantiers") { selectedTab = .chantiers }
                    .cardSurface()
            }
            ForEach(profits, id: \.chantier.id) { item in
                Button { route = ChantierRoute(chantier: item.chantier, section: .finance) } label: {
                    ProfitRow(chantier: item.chantier, profit: item.profit)
                }
                .buttonStyle(PressScaleStyle())
            }
        }
    }

    private var amendmentSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeaderLabel(title: "Avenants à faire signer")
            VStack(spacing: 0) {
                ForEach(unsigned) { amendment in
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(amendment.title).font(.system(size: 15, weight: .medium)).foregroundStyle(Theme.ink)
                            Text("\(Formatters.money(amendment.amountTTC, currency: company.currency)) TTC")
                                .font(.system(size: 13)).foregroundStyle(Theme.inkSecondary)
                        }
                        Spacer(minLength: 8)
                        Button("Faire signer") { signing = amendment }
                            .buttonStyle(CapsuleActionStyle())
                    }
                    .padding(.vertical, 8)
                }
            }
            .cardSurface(padding: 14)
        }
    }

    private var clientsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeaderLabel(title: "Clients à relancer")
            if overdue.isEmpty {
                calmRow("Aucune facture en retard.")
            } else {
                VStack(spacing: 0) {
                    ForEach(overdue.prefix(5)) { invoice in
                        let risk = risk(for: invoice)
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(invoice.clientLabel).font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.ink).lineLimit(1)
                                Text("\(Formatters.money(invoice.outstandingAmount, currency: company.currency)) · \(invoice.daysOverdue) j de retard")
                                    .font(.system(size: 13)).foregroundStyle(Theme.inkSecondary)
                                Text(risk.level.label)
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(risk.level.tone.foreground)
                                    .padding(.horizontal, 8).padding(.vertical, 3)
                                    .background(risk.level.tone.background, in: .capsule)
                            }
                            Spacer(minLength: 8)
                            Button(invoice.daysOverdue >= 15 ? "Mettre en demeure" : "Relancer") { sheet = .reminder(invoice) }
                                .buttonStyle(CapsuleActionStyle())
                        }
                        .padding(.vertical, 10)
                        if invoice.id != overdue.prefix(5).last?.id { Divider().background(Theme.separator) }
                    }
                }
                .cardSurface(padding: 14)
            }
        }
    }

    private func risk(for invoice: Invoice) -> ClientRisk {
        let id = invoice.customer?.id
        return ClientRiskService.assess(customerInvoices: invoices.filter { id != nil ? $0.customer?.id == id : $0.clientLabel == invoice.clientLabel })
    }

    private var sendCheckSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeaderLabel(title: "Vérifié avant envoi")
            if draftInvoices.isEmpty && draftQuotes.isEmpty {
                calmRow("Aucun brouillon. Chaque devis et facture est contrôlé avant l'envoi.")
            } else {
                VStack(spacing: 0) {
                    ForEach(draftInvoices.prefix(3)) { invoice in
                        let report = PreSendCheckService.check(company: company, customer: invoice.customer, clientName: invoice.clientLabel, lines: invoice.sortedItems.map { PreSendLine(description: $0.itemDescription, quantity: $0.quantity, unitPriceHT: $0.unitPriceHT, vatRate: $0.vatRate) }, paymentTerms: invoice.paymentTermsText, isInvoice: true)
                        checkRow("Facture \(invoice.number)", client: invoice.clientLabel, report: report) { openedInvoice = invoice }
                    }
                    ForEach(draftQuotes.prefix(3)) { quote in
                        let report = PreSendCheckService.check(company: company, customer: quote.customer, clientName: quote.clientLabel, lines: quote.sortedItems.map { PreSendLine(description: $0.itemDescription, quantity: $0.quantity, unitPriceHT: $0.unitPriceHT, vatRate: $0.vatRate) }, paymentTerms: nil, isInvoice: false)
                        checkRow("Devis \(quote.number)", client: quote.clientLabel, report: report) { openedQuote = quote }
                    }
                }
                .cardSurface(padding: 14)
            }
        }
    }

    private func checkRow(_ title: String, client: String, report: PreSendReport, open: @escaping () -> Void) -> some View {
        let count = report.issues.count
        let tone: Color = report.hasBlocking ? Theme.terracotta : (count > 0 ? Theme.brass : Theme.emerald)
        return Button(action: open) {
            HStack(spacing: 12) {
                Image(systemName: report.hasBlocking ? "xmark.shield.fill" : (count > 0 ? "exclamationmark.shield.fill" : "checkmark.shield.fill"))
                    .font(.system(size: 20)).foregroundStyle(tone)
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(title) · \(client)").font(.system(size: 15, weight: .medium)).foregroundStyle(Theme.ink).lineLimit(1)
                    Text(count == 0 ? "Prêt à envoyer" : Formatters.plural(count, "point à vérifier", "points à vérifier"))
                        .font(.system(size: 13)).foregroundStyle(tone)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.inkTertiary)
            }
            .padding(.vertical, 9)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    private func calmRow(_ text: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.emerald)
            Text(text).font(.system(size: 14)).foregroundStyle(Theme.inkSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }
}

// MARK: - Payout hero

private struct PayoutHero: View {
    let company: Company
    let payments: [Payment]
    let expenses: [ChantierExpense]
    let onSettings: () -> Void

    private struct Part: Identifiable {
        let id: String
        let value: Decimal
        let color: Color
    }

    private let gold = Color(uiColor: UIColor(hex: 0xE5C558))

    var body: some View {
        let e = PayoutService.estimate(company: company, payments: payments, expenses: expenses, prefs: CompanyPrefs(companyID: company.id))
        let parts = [
            Part(id: "Pour vous", value: e.available, color: gold),
            Part(id: "TVA", value: e.vat, color: .white.opacity(0.75)),
            Part(id: "URSSAF", value: e.urssaf, color: .white.opacity(0.52)),
            Part(id: "Impôt", value: e.tax, color: .white.opacity(0.34)),
            Part(id: "Frais", value: e.expenses, color: .white.opacity(0.18)),
        ]
        let total = max(parts.reduce(Decimal(0)) { $0 + $1.value }.doubleValue, 1)

        VStack(alignment: .leading, spacing: 14) {
            Text("Je peux me verser")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white.opacity(0.82))
            Text(Formatters.money(e.available, currency: company.currency, fractionDigits: 0))
                .font(.system(size: 52, weight: .bold, design: .rounded))
                .foregroundStyle(gold)
                .minimumScaleFactor(0.5)
                .lineLimit(1)
                .contentTransition(.numericText())

            if e.collectedTTC > 0 {
                Text("sur \(Formatters.money(e.collectedTTC, currency: company.currency, fractionDigits: 0)) encaissés ce mois-ci")
                    .font(.system(size: 14))
                    .foregroundStyle(.white.opacity(0.75))
                GeometryReader { geo in
                    HStack(spacing: 2) {
                        ForEach(parts.filter { $0.value > 0 }) { part in
                            part.color.frame(width: max(3, (geo.size.width - 8) * part.value.doubleValue / total))
                        }
                    }
                }
                .frame(height: 12)
                .clipShape(.capsule)
                .accessibilityHidden(true)
                VStack(spacing: 6) {
                    ForEach(parts) { part in
                        HStack(spacing: 8) {
                            Circle().fill(part.color).frame(width: 9, height: 9)
                            Text(part.id == "Pour vous" ? part.id : "\(part.id) mis de côté")
                            Spacer()
                            Text(Formatters.money(part.value, currency: company.currency, fractionDigits: 0)).fontWeight(.semibold)
                        }
                        .font(.system(size: 13))
                        .foregroundStyle(.white.opacity(0.9))
                    }
                }
            } else {
                Text("Enregistrez vos paiements reçus ce mois-ci : la TVA, l'URSSAF, l'impôt et les frais sont mis de côté automatiquement.")
                    .font(.system(size: 14))
                    .foregroundStyle(.white.opacity(0.8))
            }

            Button(action: onSettings) {
                Label("Régler mes pourcentages", systemImage: "slider.horizontal.3")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14).padding(.vertical, 9)
                    .background(.white.opacity(0.16), in: .capsule)
            }
            Text("Estimation indicative, à confirmer avec votre comptable.")
                .font(.system(size: 11))
                .foregroundStyle(.white.opacity(0.6))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(22)
        .background(
            LinearGradient(
                colors: [Color(uiColor: UIColor(hex: 0x0E6F5C)), Color(uiColor: UIColor(hex: 0x062E25))],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: .rect(cornerRadius: 26)
        )
        .shadow(color: Color(uiColor: UIColor(hex: 0x062E25)).opacity(0.28), radius: 18, y: 10)
    }
}

// MARK: - Rows & styles

private struct ProfitRow: View {
    let chantier: Chantier
    let profit: ChantierProfit

    private var tone: Color {
        switch profit.verdict {
        case .loss: Theme.terracotta
        case .thin: Theme.brass
        case .healthy: Theme.emerald
        case .noData: Theme.inkTertiary
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(chantier.name).font(.system(size: 16, weight: .semibold)).foregroundStyle(Theme.ink).lineLimit(1)
                    Text("\(chantier.clientLabel) · \(chantier.globalProgress) % fait").font(.system(size: 12)).foregroundStyle(Theme.inkSecondary).lineLimit(1)
                }
                Spacer(minLength: 8)
                if profit.hasData {
                    Text((profit.projectedMargin >= 0 ? "+" : "") + Formatters.money(profit.projectedMargin, fractionDigits: 0))
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundStyle(tone)
                }
            }
            if profit.hasData {
                // Projected cost against revenue: a full bar means the margin is gone.
                let ratio = profit.revenueHT > 0 ? min(1, profit.projectedCost.doubleValue / profit.revenueHT.doubleValue) : 1
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Theme.slateTint)
                        Capsule().fill(tone).frame(width: geo.size.width * ratio)
                    }
                }
                .frame(height: 8)
                .accessibilityHidden(true)
            }
            Text(profit.headline)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(profit.verdict == .noData ? Theme.inkSecondary : tone)
                .multilineTextAlignment(.leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }
}

private struct PressScaleStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: configuration.isPressed)
            .sensoryFeedback(.impact(weight: .light), trigger: configuration.isPressed) { _, pressed in pressed }
    }
}

private struct CapsuleActionStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 14).padding(.vertical, 9)
            .background(Theme.emerald, in: .capsule)
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
    }
}

// MARK: - Home teaser

/// Puts the pilotage headline figures on the home screen.
struct PilotageTeaser: View {
    let company: Company
    let payments: [Payment]
    let chantiers: [Chantier]
    let overdueCount: Int
    let action: () -> Void

    @Query private var expenses: [ChantierExpense]
    @Query private var entries: [ChantierTimeEntry]
    @Query private var amendments: [ChantierAmendment]

    init(company: Company, payments: [Payment], chantiers: [Chantier], overdueCount: Int, action: @escaping () -> Void) {
        self.company = company
        self.payments = payments
        self.chantiers = chantiers
        self.overdueCount = overdueCount
        self.action = action
        let id = company.id
        _expenses = Query(filter: #Predicate<ChantierExpense> { $0.companyID == id })
        _entries = Query(filter: #Predicate<ChantierTimeEntry> { $0.companyID == id })
        _amendments = Query(filter: #Predicate<ChantierAmendment> { $0.companyID == id })
    }

    var body: some View {
        let prefs = CompanyPrefs(companyID: company.id)
        let payout = PayoutService.estimate(company: company, payments: payments, expenses: expenses, prefs: prefs).available
        let losing = chantiers.filter { chantier in
            chantier.status != .done && PilotageService.profit(
                chantier: chantier,
                expenses: expenses.filter { $0.chantierID == chantier.id },
                entries: entries.filter { $0.chantierID == chantier.id },
                amendments: amendments.filter { $0.chantierID == chantier.id },
                prefs: prefs
            ).verdict == .loss
        }.count

        Button(action: action) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Image(systemName: "gauge.with.dots.needle.67percent")
                        .foregroundStyle(Theme.emerald)
                    Text("Pilotage").font(.system(size: 17, weight: .semibold)).foregroundStyle(Theme.ink)
                    Text("Nouveau")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(Color(uiColor: UIColor(hex: 0x3D3005)))
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Theme.brass, in: .capsule)
                    Spacer()
                    Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.inkTertiary)
                }
                HStack(alignment: .top, spacing: 10) {
                    figure(Formatters.money(payout, currency: company.currency, fractionDigits: 0), "à me verser", Theme.emerald)
                    figure("\(losing)", "chantier(s) en perte", losing > 0 ? Theme.terracotta : Theme.ink)
                    figure("\(overdueCount)", "à relancer", overdueCount > 0 ? Theme.terracotta : Theme.ink)
                }
            }
            .cardSurface()
            .overlay(RoundedRectangle(cornerRadius: Theme.cardRadius).stroke(Theme.brass, lineWidth: 1.5))
        }
        .buttonStyle(PressScaleStyle())
    }

    private func figure(_ value: String, _ label: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.system(size: 20, weight: .bold, design: .rounded)).foregroundStyle(color).lineLimit(1).minimumScaleFactor(0.6)
            Text(label).font(.system(size: 12)).foregroundStyle(Theme.inkSecondary).lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
