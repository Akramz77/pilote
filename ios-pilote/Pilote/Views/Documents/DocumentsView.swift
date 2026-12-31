import SwiftData
import SwiftUI

nonisolated enum DocumentFilter: String, CaseIterable, Identifiable, Sendable {
    case all, draft, sent, paid, overdue

    nonisolated var id: String { rawValue }

    nonisolated var label: String {
        switch self {
        case .all: "Tous"
        case .draft: "Brouillon"
        case .sent: "Envoyé"
        case .paid: "Payé"
        case .overdue: "En retard"
        }
    }

    nonisolated var tone: StatusTone {
        switch self {
        case .all: .positive
        case .draft: .neutral
        case .sent: .info
        case .paid: .positive
        case .overdue: .danger
        }
    }
}

nonisolated enum DocumentSort: String, CaseIterable, Identifiable, Sendable {
    case recent, oldest, amount, dueDate

    nonisolated var id: String { rawValue }

    nonisolated var label: String {
        switch self {
        case .recent: "Plus récents"
        case .oldest: "Plus anciens"
        case .amount: "Montant"
        case .dueDate: "Échéance"
        }
    }
}

struct DocumentsView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        NavigationStack {
            Group {
                if let company = appState.activeCompany {
                    DocumentsContent(company: company)
                } else {
                    ProgressView().tint(Theme.emerald)
                }
            }
            .canvasBackground()
            .navigationTitle("Documents")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

private struct DocumentsContent: View {
    let company: Company

    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext

    @Query private var invoices: [Invoice]
    @Query private var quotes: [Quote]

    @State private var showsInvoices = true
    @State private var searchText = ""
    @State private var filter: DocumentFilter = .all
    @State private var sort: DocumentSort = .recent
    @State private var newInvoice: Invoice?
    @State private var newQuote: Quote?
    @State private var paymentTarget: Invoice?
    @State private var reminderTarget: Invoice?

    init(company: Company) {
        self.company = company
        let id = company.id
        _invoices = Query(filter: #Predicate<Invoice> { $0.companyID == id }, sort: \.issueDate, order: .reverse)
        _quotes = Query(filter: #Predicate<Quote> { $0.companyID == id }, sort: \.issueDate, order: .reverse)
    }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            ScrollView {
                VStack(spacing: 14) {
                    Picker("Type", selection: $showsInvoices) {
                        Text("Devis").tag(false)
                        Text("Factures").tag(true)
                    }
                    .pickerStyle(.segmented)

                    filterChips

                    if showsInvoices {
                        invoiceList
                    } else {
                        quoteList
                    }
                }
                .padding(.horizontal, Theme.hMargin)
                .padding(.bottom, 96)
            }
            .searchable(text: $searchText, prompt: "Rechercher un document, un client…")

            Button(action: createDocument) {
                Image(systemName: "plus")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 60, height: 60)
                    .background(Theme.emerald, in: .circle)
                    .shadow(color: Theme.emerald.opacity(0.35), radius: 14, y: 6)
            }
            .padding(.trailing, Theme.hMargin)
            .padding(.bottom, 18)
            .accessibilityLabel(showsInvoices ? "Créer une facture" : "Créer un devis")
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Picker("Trier par", selection: $sort) {
                        ForEach(DocumentSort.allCases) { option in
                            Text(option.label).tag(option)
                        }
                    }
                } label: {
                    Image(systemName: "arrow.up.arrow.down")
                }
                .accessibilityLabel("Trier")
            }
        }
        .sheet(item: $newInvoice) { invoice in
            InvoiceEditorView(invoice: invoice, company: company, isNew: true)
        }
        .sheet(item: $newQuote) { quote in
            QuoteEditorView(quote: quote, company: company, isNew: true)
        }
        .sheet(item: $paymentTarget) { invoice in
            PaymentEditorView(invoice: invoice)
        }
        .sheet(item: $reminderTarget) { invoice in
            ReminderComposerView(invoice: invoice, company: company)
        }
        .navigationDestination(for: Invoice.self) { invoice in
            InvoiceDetailView(invoice: invoice, company: company)
        }
        .navigationDestination(for: Quote.self) { quote in
            QuoteDetailView(quote: quote, company: company)
        }
    }

    // MARK: - Sections

    private var filterChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(DocumentFilter.allCases) { option in
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) { filter = option }
                    } label: {
                        Text(option.label)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(filter == option ? .white : option.tone.foreground)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 9)
                            .background(filter == option ? Theme.emerald : Theme.surface, in: .capsule)
                    }
                    .accessibilityAddTraits(filter == option ? [.isSelected] : [])
                }
            }
            .padding(.vertical, 2)
        }
        .scrollClipDisabled()
    }

    @ViewBuilder
    private var invoiceList: some View {
        if filteredInvoices.isEmpty {
            invoiceEmptyState
        } else {
            LazyVStack(spacing: 12) {
                ForEach(filteredInvoices) { invoice in
                    invoiceRow(invoice)
                }
            }
        }
    }

    private var invoiceEmptyState: some View {
        let isSearching = !searchText.isEmpty
        return EmptyStateView(
            symbol: "doc.text",
            title: isSearching ? "Aucun résultat" : "Aucune facture",
            message: isSearching
                ? "Essayez un autre nom de client ou un autre numéro."
                : "Créez votre première facture en moins d'une minute.",
            actionLabel: isSearching ? nil : "Créer une facture",
            action: isSearching ? nil : { createDocument() }
        )
    }

    private func invoiceRow(_ invoice: Invoice) -> some View {
        NavigationLink(value: invoice) {
            InvoiceRowCard(invoice: invoice)
        }
        .buttonStyle(.plain)
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            if invoice.outstandingAmount > 0 {
                Button {
                    paymentTarget = invoice
                } label: {
                    Label("Paiement", systemImage: "eurosign.circle")
                }
                .tint(Theme.emerald)
            }
            if invoice.status == .overdue {
                Button {
                    reminderTarget = invoice
                } label: {
                    Label("Relancer", systemImage: "paperplane")
                }
                .tint(Theme.brass)
            }
        }
        .swipeActions(edge: .leading, allowsFullSwipe: false) {
            Button {
                duplicate(invoice)
            } label: {
                Label("Dupliquer", systemImage: "doc.on.doc")
            }
            .tint(Theme.azure)
        }
        .contextMenu {
            if invoice.status == .draft {
                Button("Marquer comme envoyée") {
                    DocumentService.markSent(invoice: invoice, user: appState.currentUser, context: modelContext)
                }
            }
            if invoice.outstandingAmount > 0 {
                Button("Enregistrer un paiement") { paymentTarget = invoice }
            }
            Button("Dupliquer") { duplicate(invoice) }
        }
    }

    @ViewBuilder
    private var quoteList: some View {
        if filteredQuotes.isEmpty {
            quoteEmptyState
        } else {
            LazyVStack(spacing: 12) {
                ForEach(filteredQuotes) { quote in
                    quoteRow(quote)
                }
            }
        }
    }

    private var quoteEmptyState: some View {
        let isSearching = !searchText.isEmpty
        return EmptyStateView(
            symbol: "doc.plaintext",
            title: isSearching ? "Aucun résultat" : "Aucun devis",
            message: isSearching
                ? "Essayez un autre nom de client ou un autre numéro."
                : "Un devis accepté se transforme en facture en un seul geste.",
            actionLabel: isSearching ? nil : "Créer un devis",
            action: isSearching ? nil : { createDocument() }
        )
    }

    private func quoteRow(_ quote: Quote) -> some View {
        NavigationLink(value: quote) {
            QuoteRowCard(quote: quote)
        }
        .buttonStyle(.plain)
        .swipeActions(edge: .leading, allowsFullSwipe: false) {
            Button {
                duplicate(quote)
            } label: {
                Label("Dupliquer", systemImage: "doc.on.doc")
            }
            .tint(Theme.azure)
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            if quote.status == .draft {
                Button {
                    DocumentService.setStatus(.sent, quote: quote, user: appState.currentUser, context: modelContext)
                } label: {
                    Label("Envoyer", systemImage: "paperplane")
                }
                .tint(Theme.emerald)
            }
        }
    }

    private func duplicate(_ invoice: Invoice) {
        newInvoice = DocumentService.duplicate(invoice: invoice, company: company, user: appState.currentUser, context: modelContext)
    }

    private func duplicate(_ quote: Quote) {
        newQuote = DocumentService.duplicate(quote: quote, company: company, user: appState.currentUser, context: modelContext)
    }

    // MARK: - Filtering

    private var filteredInvoices: [Invoice] {
        var result = invoices.filter { invoice in
            switch filter {
            case .all: true
            case .draft: invoice.status == .draft
            case .sent: invoice.status == .sent || invoice.status == .partiallyPaid
            case .paid: invoice.status == .paid
            case .overdue: invoice.status == .overdue
            }
        }
        if !searchText.isEmpty {
            let needle = MatchingEngine.normalize(searchText)
            result = result.filter {
                MatchingEngine.normalize($0.clientLabel).contains(needle) || MatchingEngine.normalize($0.number).contains(needle)
            }
        }
        switch sort {
        case .recent: return result.sorted { $0.issueDate > $1.issueDate }
        case .oldest: return result.sorted { $0.issueDate < $1.issueDate }
        case .amount: return result.sorted { $0.totals.totalTTC > $1.totals.totalTTC }
        case .dueDate: return result.sorted { $0.dueDate < $1.dueDate }
        }
    }

    private var filteredQuotes: [Quote] {
        var result = quotes.filter { quote in
            switch filter {
            case .all: true
            case .draft: quote.status == .draft
            case .sent: quote.status == .sent
            case .paid: quote.status == .accepted || quote.status == .converted
            case .overdue: quote.status == .expired || quote.status == .refused
            }
        }
        if !searchText.isEmpty {
            let needle = MatchingEngine.normalize(searchText)
            result = result.filter {
                MatchingEngine.normalize($0.clientLabel).contains(needle) || MatchingEngine.normalize($0.number).contains(needle)
            }
        }
        switch sort {
        case .recent: return result.sorted { $0.issueDate > $1.issueDate }
        case .oldest: return result.sorted { $0.issueDate < $1.issueDate }
        case .amount: return result.sorted { $0.totals.totalTTC > $1.totals.totalTTC }
        case .dueDate: return result.sorted { $0.expiryDate < $1.expiryDate }
        }
    }

    private func createDocument() {
        if showsInvoices {
            newInvoice = DocumentService.makeInvoice(company: company, customer: nil, context: modelContext)
        } else {
            newQuote = DocumentService.makeQuote(company: company, customer: nil, context: modelContext)
        }
    }
}
