import SwiftData
import SwiftUI

/// Conversational assistant. Every answer is computed from the authenticated
/// user's own rows, and any financial action requires an explicit confirmation.
struct AssistantView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        NavigationStack {
            Group {
                if let company = appState.activeCompany {
                    AssistantContent(company: company)
                } else {
                    ProgressView().tint(Theme.emerald)
                }
            }
            .canvasBackground()
            .navigationTitle("Assistant")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

private struct AssistantContent: View {
    let company: Company

    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext

    @Query private var conversations: [AIConversation]
    @Query private var invoices: [Invoice]
    @Query private var quotes: [Quote]
    @Query private var payments: [Payment]
    @Query private var customers: [Customer]
    @Query private var transactions: [BankTransaction]

    @State private var draft: String = ""
    @State private var isThinking = false
    @State private var pendingAction: AssistantPayload.Action?
    @State private var confirmationMessage: String?
    @FocusState private var isInputFocused: Bool

    private let engine = LocalAssistantEngine()

    init(company: Company) {
        self.company = company
        let id = company.id
        _conversations = Query(filter: #Predicate<AIConversation> { $0.companyID == id }, sort: \.updatedAt, order: .reverse)
        _invoices = Query(filter: #Predicate<Invoice> { $0.companyID == id })
        _quotes = Query(filter: #Predicate<Quote> { $0.companyID == id })
        _payments = Query(filter: #Predicate<Payment> { $0.companyID == id })
        _customers = Query(filter: #Predicate<Customer> { $0.companyID == id })
        _transactions = Query(filter: #Predicate<BankTransaction> { $0.companyID == id })
    }

    private var conversation: AIConversation? { conversations.first }
    private var messages: [AIMessage] { conversation?.sortedMessages ?? [] }

    var body: some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        if messages.isEmpty {
                            introCard
                            suggestionGrid
                        } else {
                            ForEach(messages) { message in
                                MessageBubble(message: message) { action in
                                    pendingAction = action
                                }
                                .id(message.id)
                            }
                            if isThinking {
                                ThinkingBubble()
                            }
                            suggestionGrid
                        }
                        if let confirmationMessage {
                            InfoNote(text: confirmationMessage, symbol: "checkmark.circle")
                        }
                    }
                    .padding(.horizontal, Theme.hMargin)
                    .padding(.vertical, 16)
                }
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: messages.count) { _, _ in
                    guard let last = messages.last else { return }
                    withAnimation { proxy.scrollTo(last.id, anchor: .bottom) }
                }
            }

            inputBar
        }
        .alert(
            "Confirmer l'action",
            isPresented: Binding(get: { pendingAction != nil }, set: { if !$0 { pendingAction = nil } }),
            presenting: pendingAction
        ) { action in
            Button(action.label) { perform(action) }
            Button("Annuler", role: .cancel) { pendingAction = nil }
        } message: { action in
            Text(confirmationText(for: action))
        }
    }

    // MARK: - Sections

    private var introCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: "sparkles")
                    .font(.system(size: 16))
                    .foregroundStyle(Theme.emerald)
                    .frame(width: 36, height: 36)
                    .background(Theme.emeraldTint, in: .circle)
                Text("Votre copilote financier")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(Theme.ink)
            }
            Text("Posez une question sur vos factures, vos encaissements ou vos clients. Les réponses sont calculées à partir de vos données, jamais inventées.")
                .font(.system(size: 14))
                .foregroundStyle(Theme.inkSecondary)
            Text("Aucun document ne part sans votre validation.")
                .font(.system(size: 12))
                .foregroundStyle(Theme.inkTertiary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }

    private var suggestionGrid: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(LocalAssistantEngine.suggestions, id: \.self) { suggestion in
                    Button {
                        send(suggestion)
                    } label: {
                        Text(suggestion)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(Theme.emerald)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                            .background(Theme.emeraldTint, in: .capsule)
                    }
                }
            }
            .padding(.vertical, 2)
        }
        .scrollClipDisabled()
    }

    private var inputBar: some View {
        HStack(spacing: 10) {
            TextField("Posez votre question…", text: $draft, axis: .vertical)
                .lineLimit(1...4)
                .font(.system(size: 16))
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(Theme.surface, in: .capsule)
                .overlay(Capsule().stroke(Theme.separator, lineWidth: 1))
                .focused($isInputFocused)
                .submitLabel(.send)
                .onSubmit { send(draft) }

            Button {
                send(draft)
            } label: {
                Image(systemName: "arrow.up")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 46, height: 46)
                    .background(draft.trimmingCharacters(in: .whitespaces).isEmpty ? Theme.emerald.opacity(0.4) : Theme.emerald, in: .circle)
            }
            .disabled(draft.trimmingCharacters(in: .whitespaces).isEmpty)
            .accessibilityLabel("Envoyer la question")
        }
        .padding(.horizontal, Theme.hMargin)
        .padding(.vertical, 10)
        .background(Theme.canvas)
    }

    // MARK: - Conversation

    private func send(_ text: String) {
        let question = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty else { return }
        draft = ""
        confirmationMessage = nil
        isInputFocused = false

        let target = conversation ?? {
            let created = AIConversation(companyID: company.id, title: String(question.prefix(40)))
            modelContext.insert(created)
            return created
        }()

        let userMessage = AIMessage(role: .user, text: question)
        userMessage.conversation = target
        modelContext.insert(userMessage)
        target.updatedAt = Date()
        try? modelContext.save()
        AnalyticsService.shared.track(.aiQuerySent)

        isThinking = true
        Task {
            // A short delay keeps the interaction legible; the work itself is local.
            try? await Task.sleep(for: .milliseconds(320))
            let response = engine.answer(question: question, context: buildContext())
            let payload = AssistantPayload(response: response)
            let assistantMessage = AIMessage(role: .assistant, text: response.text, payload: payload.isEmpty ? "" : payload.encoded())
            assistantMessage.conversation = target
            modelContext.insert(assistantMessage)
            target.updatedAt = Date()
            try? modelContext.save()
            isThinking = false
        }
    }

    private func buildContext() -> AssistantContext {
        AssistantContext(
            companyName: company.displayName,
            currency: company.currency,
            invoices: invoices.map {
                AssistantContext.InvoiceSnapshot(
                    id: $0.id,
                    number: $0.number,
                    client: $0.clientLabel,
                    total: $0.totals.totalTTC,
                    remaining: $0.remainingAmount,
                    status: $0.status,
                    issueDate: $0.issueDate,
                    dueDate: $0.dueDate,
                    daysOverdue: $0.daysOverdue,
                    paidDate: $0.paidAt,
                    customerEmail: $0.customer?.email ?? ""
                )
            },
            quotes: quotes.map {
                AssistantContext.QuoteSnapshot(id: $0.id, number: $0.number, client: $0.clientLabel, total: $0.totals.totalTTC, status: $0.status, issueDate: $0.issueDate)
            },
            payments: payments.map { AssistantContext.PaymentSnapshot(amount: $0.amount, date: $0.date) },
            customers: customers.map { AssistantContext.CustomerSnapshot(id: $0.id, name: $0.displayName) },
            expenses: transactions.filter { $0.amount < 0 }.map {
                AssistantContext.ExpenseSnapshot(label: $0.label, amount: abs($0.amount), date: $0.date, category: $0.label)
            },
            bankingEnabled: FeatureFlags.shared.bankingEnabled
        )
    }

    private func confirmationText(for action: AssistantPayload.Action) -> String {
        switch action.kind {
        case "reminders":
            "\(action.invoiceIDs.count) relance(s) seront préparées dans vos factures. Rien ne sera envoyé automatiquement."
        case "quote":
            "Un devis de \(Formatters.money(Decimal(action.amount ?? 0))) HT sera créé pour \(action.customerName ?? "ce client")."
        case "convert":
            "Le devis \(action.quoteNumber ?? "") sera transformé en facture. Le devis d'origine sera conservé."
        default:
            "Confirmez-vous cette action ?"
        }
    }

    private func perform(_ action: AssistantPayload.Action) {
        defer { pendingAction = nil }
        switch action.kind {
        case "reminders":
            var count = 0
            for id in action.invoiceIDs {
                guard let invoice = invoices.first(where: { $0.id == id }) else { continue }
                DocumentService.createReminder(
                    for: invoice,
                    level: ReminderTemplates.suggestedLevel(for: invoice),
                    company: company,
                    user: appState.currentUser,
                    context: modelContext
                )
                count += 1
            }
            confirmationMessage = "\(count) relance(s) préparées. Ouvrez chaque facture pour les envoyer."
        case "quote":
            guard let customerID = action.customerID,
                  let customer = customers.first(where: { $0.id == customerID }) else { return }
            let quote = DocumentService.makeQuote(company: company, customer: customer, context: modelContext)
            let item = QuoteItem(
                position: 0,
                itemDescription: "Prestation",
                quantity: 1,
                unit: "forfait",
                unitPriceHT: Decimal(action.amount ?? 0),
                vatRate: company.chargesVAT ? company.defaultVATRate : 0
            )
            item.quote = quote
            modelContext.insert(item)
            appState.audit(.quoteCreated, entityType: "Quote", entityID: quote.id, entityLabel: quote.number, metadata: "créé via l'assistant")
            try? modelContext.save()
            confirmationMessage = "Devis \(quote.number) créé en brouillon pour \(customer.displayName)."
        case "convert":
            guard let quoteID = action.quoteID, let quote = quotes.first(where: { $0.id == quoteID }) else { return }
            do {
                let invoice = try DocumentService.convert(quote: quote, company: company, user: appState.currentUser, context: modelContext)
                confirmationMessage = "Facture \(invoice.number) créée à partir du devis \(quote.number)."
            } catch {
                confirmationMessage = error.localizedDescription
            }
        default:
            break
        }
    }
}

// MARK: - Bubbles

private struct MessageBubble: View {
    let message: AIMessage
    let onAction: (AssistantPayload.Action) -> Void

    private var payload: AssistantPayload? {
        AssistantPayload.decoded(message.payload)
    }

    var body: some View {
        if message.role == .user {
            HStack {
                Spacer(minLength: 40)
                Text(message.text)
                    .font(.system(size: 15))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 11)
                    .background(Theme.emerald, in: .rect(cornerRadius: 18))
            }
        } else {
            VStack(alignment: .leading, spacing: 12) {
                Text(message.text)
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)

                if let payload {
                    if !payload.metrics.isEmpty {
                        HStack(spacing: 10) {
                            ForEach(payload.metrics, id: \.title) { metric in
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(metric.title)
                                        .font(.system(size: 11, weight: .medium))
                                        .foregroundStyle(Theme.inkSecondary)
                                    Text(metric.value)
                                        .font(.system(size: 17, weight: .bold))
                                        .foregroundStyle(AssistantPayload.decode(metric.tone).foreground)
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.7)
                                    if let caption = metric.caption {
                                        Text(caption)
                                            .font(.system(size: 11))
                                            .foregroundStyle(Theme.inkTertiary)
                                    }
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(12)
                                .background(AssistantPayload.decode(metric.tone).background, in: .rect(cornerRadius: 14))
                            }
                        }
                    }

                    if !payload.bars.isEmpty {
                        VStack(spacing: 8) {
                            ForEach(payload.bars, id: \.label) { bar in
                                BarRow(label: bar.label, value: bar.value, maximum: payload.bars.map(\.value).max() ?? 1)
                            }
                        }
                    }

                    if !payload.documents.isEmpty {
                        VStack(spacing: 8) {
                            ForEach(payload.documents, id: \.id) { document in
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(document.title)
                                            .font(.system(size: 14, weight: .medium))
                                            .foregroundStyle(Theme.ink)
                                        Text(document.subtitle)
                                            .font(.system(size: 12))
                                            .foregroundStyle(Theme.inkSecondary)
                                    }
                                    Spacer()
                                    VStack(alignment: .trailing, spacing: 4) {
                                        Text(document.amount)
                                            .font(.system(size: 14, weight: .semibold))
                                            .foregroundStyle(Theme.ink)
                                        StatusChip(label: document.statusLabel, tone: AssistantPayload.decode(document.tone), compact: true)
                                    }
                                }
                                .padding(.vertical, 6)
                                if document.id != payload.documents.last?.id {
                                    Divider().background(Theme.separator)
                                }
                            }
                        }
                    }

                    if let disclaimer = payload.disclaimer {
                        Text(disclaimer)
                            .font(.system(size: 11))
                            .foregroundStyle(Theme.inkTertiary)
                    }

                    if let action = payload.action {
                        Button {
                            onAction(action)
                        } label: {
                            Text(action.label)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .background(Theme.emerald, in: .rect(cornerRadius: 12))
                        }
                    }
                }
            }
            .cardSurface()
        }
    }
}

private struct BarRow: View {
    let label: String
    let value: Double
    let maximum: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(label)
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.inkSecondary)
                    .lineLimit(1)
                Spacer()
                Text(Formatters.money(Decimal(value)))
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.ink)
            }
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.slateTint)
                    Capsule()
                        .fill(Theme.emerald)
                        .frame(width: maximum > 0 ? geometry.size.width * CGFloat(value / maximum) : 0)
                }
            }
            .frame(height: 8)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct ThinkingBubble: View {
    @State private var phase = 0

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<3, id: \.self) { index in
                Circle()
                    .fill(Theme.emerald.opacity(phase == index ? 0.9 : 0.3))
                    .frame(width: 7, height: 7)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(Theme.surface, in: .rect(cornerRadius: 18))
        .onAppear {
            withAnimation(.easeInOut(duration: 0.45).repeatForever()) { phase = 2 }
        }
        .accessibilityLabel("L'assistant analyse vos données")
    }
}
