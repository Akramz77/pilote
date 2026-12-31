import Foundation

// MARK: - Response model

nonisolated struct AssistantMetric: Sendable, Identifiable {
    nonisolated var id: String { title }
    let title: String
    let value: String
    let caption: String?
    let tone: StatusTone
}

nonisolated struct AssistantDocumentRef: Sendable, Identifiable {
    let id: UUID
    let title: String
    let subtitle: String
    let amount: String
    let statusLabel: String
    let tone: StatusTone
    let isInvoice: Bool
}

nonisolated struct AssistantBar: Sendable, Identifiable {
    nonisolated var id: String { label }
    let label: String
    let value: Decimal
}

/// A financial or destructive operation the assistant proposes.
/// It is never executed without an explicit confirmation from the user.
nonisolated enum AssistantAction: Sendable, Equatable {
    case prepareReminders(invoiceIDs: [UUID], confirmLabel: String)
    case createQuote(customerID: UUID, customerName: String, amountHT: Decimal, confirmLabel: String)
    case convertQuote(quoteID: UUID, number: String, confirmLabel: String)

    nonisolated var confirmLabel: String {
        switch self {
        case .prepareReminders(_, let label), .createQuote(_, _, _, let label), .convertQuote(_, _, let label):
            label
        }
    }
}

nonisolated struct AssistantResponse: Sendable {
    var text: String
    var metrics: [AssistantMetric] = []
    var documents: [AssistantDocumentRef] = []
    var bars: [AssistantBar] = []
    var action: AssistantAction?
    var disclaimer: String?
}

/// Read-only snapshot of the data the assistant is allowed to reason about.
/// Building it explicitly guarantees the assistant can never see data outside
/// the authenticated user's company.
nonisolated struct AssistantContext: Sendable {
    let companyName: String
    let currency: String
    let invoices: [InvoiceSnapshot]
    let quotes: [QuoteSnapshot]
    let payments: [PaymentSnapshot]
    let customers: [CustomerSnapshot]
    let expenses: [ExpenseSnapshot]
    let bankingEnabled: Bool

    nonisolated struct InvoiceSnapshot: Sendable {
        let id: UUID
        let number: String
        let client: String
        let total: Decimal
        let remaining: Decimal
        let status: InvoiceStatus
        let issueDate: Date
        let dueDate: Date
        let daysOverdue: Int
        let paidDate: Date?
        let customerEmail: String
    }

    nonisolated struct QuoteSnapshot: Sendable {
        let id: UUID
        let number: String
        let client: String
        let total: Decimal
        let status: QuoteStatus
        let issueDate: Date
    }

    nonisolated struct PaymentSnapshot: Sendable {
        let amount: Decimal
        let date: Date
    }

    nonisolated struct CustomerSnapshot: Sendable {
        let id: UUID
        let name: String
    }

    nonisolated struct ExpenseSnapshot: Sendable {
        let label: String
        let amount: Decimal
        let date: Date
        let category: String
    }
}

nonisolated protocol AssistantProviding: Sendable {
    func answer(question: String, context: AssistantContext) -> AssistantResponse
}

/// V1/V3 assistant. Fully local and deterministic: every number it returns is
/// computed from the user's own rows, so it can never hallucinate an amount.
/// A hosted language model can be added later behind the same protocol.
nonisolated struct LocalAssistantEngine: AssistantProviding {
    nonisolated static let suggestions: [String] = [
        "Qui me doit de l'argent ?",
        "Quelles factures sont en retard ?",
        "Combien dois-je encaisser cette semaine ?",
        "Combien ai-je facturé ce mois-ci ?",
        "Compare les deux derniers mois",
        "Quels clients paient le plus tard ?",
        "Pourquoi ma trésorerie baisse ?",
        "Prépare les relances de mes clients en retard"
    ]

    nonisolated func answer(question: String, context: AssistantContext) -> AssistantResponse {
        let query = MatchingEngine.normalize(question)

        if query.isEmpty {
            return AssistantResponse(text: "Posez-moi une question sur vos factures, vos encaissements ou votre trésorerie.")
        }
        if contains(query, ["transforme", "convertis"]), let quote = findQuote(in: query, context: context) {
            return convertQuoteResponse(quote)
        }
        if contains(query, ["cree un devis", "creer un devis", "nouveau devis", "fais un devis"]) {
            return createQuoteResponse(query: query, context: context)
        }
        if contains(query, ["relance", "relances", "relancer"]) {
            return remindersResponse(context: context)
        }
        if contains(query, ["doit de l argent", "me doit", "qui doit", "impaye", "impayes"]) {
            return owedResponse(context: context)
        }
        if contains(query, ["retard", "en retard", "overdue"]) {
            return overdueResponse(context: context)
        }
        if contains(query, ["cette semaine", "semaine"]) {
            return weekResponse(context: context)
        }
        if contains(query, ["compare", "comparaison", "versus"]) {
            return compareResponse(context: context)
        }
        if contains(query, ["paient le plus tard", "plus tard", "delai", "delais", "retard de paiement"]) {
            return slowPayersResponse(context: context)
        }
        if contains(query, ["tresorerie", "cash", "solde", "baisse"]) {
            return treasuryResponse(context: context)
        }
        if contains(query, ["depense", "depenses", "sorties", "charges"]) {
            return expensesResponse(context: context)
        }
        if contains(query, ["facture ce mois", "facturé ce mois", "facture ce mois ci", "chiffre d affaires", "ca du mois", "combien ai je facture"]) {
            return revenueResponse(context: context)
        }
        if contains(query, ["client", "clients"]) {
            return topClientsResponse(context: context)
        }
        return fallbackResponse(context: context)
    }

    // MARK: - Intents

    private func owedResponse(_ unused: Void = ()) -> AssistantResponse { AssistantResponse(text: "") }

    private func owedResponse(context: AssistantContext) -> AssistantResponse {
        let open = context.invoices.filter { $0.remaining > 0 && $0.status != .draft && $0.status != .cancelled }
        guard !open.isEmpty else {
            return AssistantResponse(text: "Bonne nouvelle : aucune facture n'est en attente de règlement.")
        }
        let total = open.reduce(Decimal(0)) { $0 + $1.remaining }
        let byClient = Dictionary(grouping: open, by: \.client)
            .map { (name: $0.key, amount: $0.value.reduce(Decimal(0)) { $0 + $1.remaining }) }
            .sorted { $0.amount > $1.amount }

        return AssistantResponse(
            text: "\(Formatters.plural(byClient.count, "client vous doit", "clients vous doivent")) au total \(Formatters.money(total, currency: context.currency)).",
            metrics: [
                AssistantMetric(title: "En attente", value: Formatters.money(total, currency: context.currency), caption: "\(open.count) factures", tone: .warning)
            ],
            documents: open.sorted { $0.dueDate < $1.dueDate }.prefix(5).map(documentRef),
            bars: byClient.prefix(5).map { AssistantBar(label: $0.name, value: $0.amount) }
        )
    }

    private func overdueResponse(context: AssistantContext) -> AssistantResponse {
        let overdue = context.invoices.filter { $0.status == .overdue }
        guard !overdue.isEmpty else {
            return AssistantResponse(text: "Aucune facture n'est en retard aujourd'hui.")
        }
        let total = overdue.reduce(Decimal(0)) { $0 + $1.remaining }
        return AssistantResponse(
            text: "\(Formatters.plural(overdue.count, "facture est en retard", "factures sont en retard")), pour \(Formatters.money(total, currency: context.currency)).",
            metrics: [
                AssistantMetric(title: "En retard", value: Formatters.money(total, currency: context.currency), caption: "\(overdue.count) factures", tone: .danger),
                AssistantMetric(title: "Retard moyen", value: "\(Int(overdue.map { Double($0.daysOverdue) }.reduce(0, +) / Double(overdue.count))) j", caption: nil, tone: .warning)
            ],
            documents: overdue.sorted { $0.daysOverdue > $1.daysOverdue }.prefix(5).map(documentRef),
            action: .prepareReminders(invoiceIDs: overdue.map(\.id), confirmLabel: "Préparer \(overdue.count) relances")
        )
    }

    private func weekResponse(context: AssistantContext) -> AssistantResponse {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let end = calendar.date(byAdding: .day, value: 7, to: today) ?? today
        let due = context.invoices.filter { $0.remaining > 0 && $0.status != .draft && $0.status != .cancelled && $0.dueDate <= end }
        let total = due.reduce(Decimal(0)) { $0 + $1.remaining }
        guard !due.isEmpty else {
            return AssistantResponse(text: "Rien n'arrive à échéance dans les 7 prochains jours.")
        }
        return AssistantResponse(
            text: "Vous devriez encaisser \(Formatters.money(total, currency: context.currency)) d'ici le \(Formatters.dayMonthYear(end)).",
            metrics: [AssistantMetric(title: "À encaisser sous 7 jours", value: Formatters.money(total, currency: context.currency), caption: "\(due.count) factures", tone: .positive)],
            documents: due.sorted { $0.dueDate < $1.dueDate }.prefix(5).map(documentRef)
        )
    }

    private func revenueResponse(context: AssistantContext) -> AssistantResponse {
        let calendar = Calendar.current
        guard let month = calendar.dateInterval(of: .month, for: Date()) else {
            return fallbackResponse(context: context)
        }
        let invoiced = context.invoices
            .filter { $0.status != .draft && $0.status != .cancelled && month.contains($0.issueDate) }
            .reduce(Decimal(0)) { $0 + $1.total }
        let collected = context.payments.filter { month.contains($0.date) }.reduce(Decimal(0)) { $0 + $1.amount }
        return AssistantResponse(
            text: "En \(Formatters.monthYear(Date())), vous avez facturé \(Formatters.money(invoiced, currency: context.currency)) et encaissé \(Formatters.money(collected, currency: context.currency)).",
            metrics: [
                AssistantMetric(title: "Facturé", value: Formatters.money(invoiced, currency: context.currency), caption: Formatters.monthYear(Date()), tone: .info),
                AssistantMetric(title: "Encaissé", value: Formatters.money(collected, currency: context.currency), caption: Formatters.monthYear(Date()), tone: .positive)
            ]
        )
    }

    private func compareResponse(context: AssistantContext) -> AssistantResponse {
        let calendar = Calendar.current
        guard let thisMonth = calendar.dateInterval(of: .month, for: Date()),
              let previousDate = calendar.date(byAdding: .month, value: -1, to: Date()),
              let previousMonth = calendar.dateInterval(of: .month, for: previousDate) else {
            return fallbackResponse(context: context)
        }
        let current = context.payments.filter { thisMonth.contains($0.date) }.reduce(Decimal(0)) { $0 + $1.amount }
        let previous = context.payments.filter { previousMonth.contains($0.date) }.reduce(Decimal(0)) { $0 + $1.amount }
        let delta = previous > 0 ? ((current - previous) / previous * 100).rounded(1) : nil
        let sentence: String
        if let delta {
            sentence = "Vous avez encaissé \(Formatters.money(current, currency: context.currency)) en \(Formatters.monthYear(Date())) contre \(Formatters.money(previous, currency: context.currency)) le mois précédent, soit \(Formatters.signedPercent(delta))."
        } else {
            sentence = "Vous avez encaissé \(Formatters.money(current, currency: context.currency)) en \(Formatters.monthYear(Date())). Le mois précédent ne comporte aucun encaissement enregistré."
        }
        return AssistantResponse(
            text: sentence,
            bars: [
                AssistantBar(label: Formatters.monthYear(previousDate), value: previous),
                AssistantBar(label: Formatters.monthYear(Date()), value: current)
            ]
        )
    }

    private func slowPayersResponse(context: AssistantContext) -> AssistantResponse {
        var buckets: [String: [Int]] = [:]
        let calendar = Calendar.current
        for invoice in context.invoices {
            guard let paid = invoice.paidDate,
                  let days = calendar.dateComponents([.day], from: invoice.issueDate, to: paid).day else { continue }
            buckets[invoice.client, default: []].append(days)
        }
        guard !buckets.isEmpty else {
            return AssistantResponse(text: "Je n'ai pas encore assez de factures réglées pour calculer un délai de paiement fiable.")
        }
        let ranked = buckets
            .map { (name: $0.key, days: Int((Double($0.value.reduce(0, +)) / Double($0.value.count)).rounded())) }
            .sorted { $0.days > $1.days }
        let average = Int((Double(ranked.map(\.days).reduce(0, +)) / Double(ranked.count)).rounded())
        return AssistantResponse(
            text: "Votre délai moyen de paiement est de \(average) jours. \(ranked[0].name) est le plus lent avec \(ranked[0].days) jours en moyenne.",
            metrics: [AssistantMetric(title: "Délai moyen", value: "\(average) jours", caption: nil, tone: .info)],
            bars: ranked.prefix(5).map { AssistantBar(label: $0.name, value: Decimal($0.days)) }
        )
    }

    private func treasuryResponse(context: AssistantContext) -> AssistantResponse {
        let calendar = Calendar.current
        let collected = context.payments.reduce(Decimal(0)) { $0 + $1.amount }
        let outstanding = context.invoices.filter { $0.remaining > 0 && $0.status != .draft && $0.status != .cancelled }
        let expected = outstanding.reduce(Decimal(0)) { $0 + $1.remaining }
        let late = outstanding.filter { $0.status == .overdue }.reduce(Decimal(0)) { $0 + $1.remaining }

        var explanation = "Vous avez encaissé \(Formatters.money(collected, currency: context.currency)) au total et \(Formatters.money(expected, currency: context.currency)) restent attendus."
        if late > 0 {
            explanation += " La principale cause de tension est \(Formatters.money(late, currency: context.currency)) de factures en retard."
        }
        if !context.bankingEnabled {
            explanation += " Vos dépenses ne sont pas encore suivies : connectez votre banque pour un solde complet."
        }
        let thisMonth = calendar.dateInterval(of: .month, for: Date())
        return AssistantResponse(
            text: explanation,
            metrics: [
                AssistantMetric(title: "Encaissé ce mois", value: Formatters.money(context.payments.filter { thisMonth?.contains($0.date) ?? false }.reduce(Decimal(0)) { $0 + $1.amount }, currency: context.currency), caption: nil, tone: .positive),
                AssistantMetric(title: "Attendu", value: Formatters.money(expected, currency: context.currency), caption: "\(outstanding.count) factures", tone: .warning)
            ],
            disclaimer: context.bankingEnabled ? nil : "Estimation basée sur vos factures et paiements enregistrés."
        )
    }

    private func expensesResponse(context: AssistantContext) -> AssistantResponse {
        guard context.bankingEnabled, !context.expenses.isEmpty else {
            return AssistantResponse(
                text: "Je ne connais pas encore vos dépenses. Elles apparaîtront ici dès que votre compte bancaire sera connecté.",
                disclaimer: "Aucune donnée de dépense n'est disponible sur cette version."
            )
        }
        let grouped = Dictionary(grouping: context.expenses, by: \.category)
            .map { (name: $0.key, amount: $0.value.reduce(Decimal(0)) { $0 + $1.amount }) }
            .sorted { $0.amount > $1.amount }
        let total = grouped.reduce(Decimal(0)) { $0 + $1.amount }
        return AssistantResponse(
            text: "Vos dépenses suivies s'élèvent à \(Formatters.money(total, currency: context.currency)). Le poste principal est « \(grouped[0].name) ».",
            bars: grouped.prefix(6).map { AssistantBar(label: $0.name, value: $0.amount) }
        )
    }

    private func topClientsResponse(context: AssistantContext) -> AssistantResponse {
        let billed = context.invoices.filter { $0.status != .draft && $0.status != .cancelled }
        guard !billed.isEmpty else {
            return AssistantResponse(text: "Aucune facture n'a encore été émise, je ne peux pas classer vos clients.")
        }
        let grouped = Dictionary(grouping: billed, by: \.client)
            .map { (name: $0.key, amount: $0.value.reduce(Decimal(0)) { $0 + $1.total }) }
            .sorted { $0.amount > $1.amount }
        let total = grouped.reduce(Decimal(0)) { $0 + $1.amount }
        let share = total > 0 ? (grouped[0].amount / total * 100).rounded(0) : 0
        return AssistantResponse(
            text: "\(grouped[0].name) représente \(Formatters.percent(share)) de votre chiffre d'affaires facturé.",
            bars: grouped.prefix(5).map { AssistantBar(label: $0.name, value: $0.amount) }
        )
    }

    private func remindersResponse(context: AssistantContext) -> AssistantResponse {
        let overdue = context.invoices.filter { $0.status == .overdue }
        guard !overdue.isEmpty else {
            return AssistantResponse(text: "Aucune relance n'est nécessaire : rien n'est en retard.")
        }
        let total = overdue.reduce(Decimal(0)) { $0 + $1.remaining }
        return AssistantResponse(
            text: "\(Formatters.plural(overdue.count, "client doit", "clients doivent")) être relancés pour \(Formatters.money(total, currency: context.currency)). Je peux préparer les messages : rien ne partira sans votre validation.",
            documents: overdue.prefix(5).map(documentRef),
            action: .prepareReminders(invoiceIDs: overdue.map(\.id), confirmLabel: "Préparer les relances")
        )
    }

    private func createQuoteResponse(query: String, context: AssistantContext) -> AssistantResponse {
        let amount = extractAmount(from: query)
        let customer = context.customers.first { MatchingEngine.normalize($0.name).split(separator: " ").allSatisfy { query.contains($0) } && !$0.name.isEmpty }
            ?? context.customers.first { query.contains(MatchingEngine.normalize($0.name)) }

        guard let customer else {
            return AssistantResponse(text: "Pour créer un devis, précisez le client. Par exemple : « Crée un devis de 2 500 € pour Studio Nova ».")
        }
        guard let amount, amount > 0 else {
            return AssistantResponse(text: "Indiquez aussi un montant, par exemple : « Crée un devis de 2 500 € pour \(customer.name) ».")
        }
        return AssistantResponse(
            text: "J'ai préparé un devis de \(Formatters.money(amount, currency: context.currency)) HT pour \(customer.name). Souhaitez-vous le créer ?",
            metrics: [AssistantMetric(title: "Devis proposé", value: Formatters.money(amount, currency: context.currency), caption: customer.name, tone: .info)],
            action: .createQuote(customerID: customer.id, customerName: customer.name, amountHT: amount, confirmLabel: "Créer le devis")
        )
    }

    private func convertQuoteResponse(_ quote: AssistantContext.QuoteSnapshot) -> AssistantResponse {
        guard quote.status != .converted else {
            return AssistantResponse(text: "Le devis \(quote.number) a déjà été transformé en facture.")
        }
        return AssistantResponse(
            text: "Je peux transformer le devis \(quote.number) (\(quote.client), \(Formatters.money(quote.total))) en facture. Le devis d'origine sera conservé.",
            action: .convertQuote(quoteID: quote.id, number: quote.number, confirmLabel: "Transformer en facture")
        )
    }

    private func fallbackResponse(context: AssistantContext) -> AssistantResponse {
        let outstanding = context.invoices.filter { $0.remaining > 0 && $0.status != .draft && $0.status != .cancelled }
        let expected = outstanding.reduce(Decimal(0)) { $0 + $1.remaining }
        return AssistantResponse(
            text: "Je n'ai pas compris la question, mais voici où vous en êtes : \(Formatters.money(expected, currency: context.currency)) restent à encaisser sur \(outstanding.count) factures. Essayez par exemple « Quelles factures sont en retard ? ».",
            metrics: [AssistantMetric(title: "À encaisser", value: Formatters.money(expected, currency: context.currency), caption: "\(outstanding.count) factures", tone: .warning)]
        )
    }

    // MARK: - Helpers

    private func documentRef(_ invoice: AssistantContext.InvoiceSnapshot) -> AssistantDocumentRef {
        AssistantDocumentRef(
            id: invoice.id,
            title: invoice.client,
            subtitle: "\(invoice.number) · échéance \(Formatters.shortDate(invoice.dueDate))",
            amount: Formatters.money(invoice.remaining > 0 ? invoice.remaining : invoice.total),
            statusLabel: invoice.status.label,
            tone: invoice.status.tone,
            isInvoice: true
        )
    }

    private func contains(_ query: String, _ needles: [String]) -> Bool {
        needles.contains { query.contains(MatchingEngine.normalize($0)) }
    }

    private func findQuote(in query: String, context: AssistantContext) -> AssistantContext.QuoteSnapshot? {
        context.quotes.first { query.contains(MatchingEngine.normalize($0.number)) }
    }

    /// Reads the first monetary amount from a French sentence ("2 500 €", "2500").
    private func extractAmount(from query: String) -> Decimal? {
        let pattern = #"(\d[\d ]*(?:[.,]\d{1,2})?)"#
        guard let match = query.range(of: pattern, options: .regularExpression) else { return nil }
        let raw = query[match]
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: ",", with: ".")
        return Decimal(string: raw)
    }
}
