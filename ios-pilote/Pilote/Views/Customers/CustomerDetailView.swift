import SwiftData
import SwiftUI

struct CustomerDetailView: View {
    let customer: Customer
    let company: Company

    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext

    @Query private var invoices: [Invoice]
    @Query private var quotes: [Quote]

    @State private var isEditing = false
    @State private var newInvoice: Invoice?
    @State private var newQuote: Quote?

    init(customer: Customer, company: Company) {
        self.customer = customer
        self.company = company
        let id = company.id
        _invoices = Query(filter: #Predicate<Invoice> { $0.companyID == id }, sort: \.issueDate, order: .reverse)
        _quotes = Query(filter: #Predicate<Quote> { $0.companyID == id }, sort: \.issueDate, order: .reverse)
    }

    private var customerInvoices: [Invoice] {
        invoices.filter { $0.customer?.id == customer.id }
    }

    private var customerQuotes: [Quote] {
        quotes.filter { $0.customer?.id == customer.id }
    }

    private var summary: CustomerSummary {
        CustomerSummary(customer: customer, invoices: customerInvoices)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                identityCard
                statsCard
                contactCard
                if !customerInvoices.isEmpty { invoicesSection }
                if !customerQuotes.isEmpty { quotesSection }
                if customerInvoices.isEmpty && customerQuotes.isEmpty {
                    EmptyStateView(
                        symbol: "doc.badge.plus",
                        title: "Aucun document",
                        message: "Créez un devis ou une facture pour \(customer.displayName)."
                    )
                    .cardSurface()
                }
                actions
            }
            .padding(.horizontal, Theme.hMargin)
            .padding(.bottom, 32)
        }
        .canvasBackground()
        .navigationTitle(customer.displayName)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Modifier") { isEditing = true }
            }
        }
        .sheet(isPresented: $isEditing) {
            CustomerEditorView(customer: customer, company: company)
        }
        .sheet(item: $newInvoice) { invoice in
            InvoiceEditorView(invoice: invoice, company: company, isNew: true)
        }
        .sheet(item: $newQuote) { quote in
            QuoteEditorView(quote: quote, company: company, isNew: true)
        }
        .navigationDestination(for: Invoice.self) { invoice in
            InvoiceDetailView(invoice: invoice, company: company)
        }
        .navigationDestination(for: Quote.self) { quote in
            QuoteDetailView(quote: quote, company: company)
        }
    }

    private var identityCard: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(customer.kind == .business ? Theme.emeraldTint : Theme.brassTint)
                    .frame(width: 58, height: 58)
                Text(customer.initials.isEmpty ? "?" : customer.initials)
                    .font(.system(size: 19, weight: .bold))
                    .foregroundStyle(customer.kind == .business ? Theme.emerald : Theme.brass)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(customer.displayName)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(Theme.ink)
                Text(customer.kind.label)
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.inkSecondary)
            }
            Spacer()
        }
        .cardSurface(padding: 18)
    }

    private var statsCard: some View {
        HStack(spacing: 10) {
            MetricTile(title: "Facturé", value: Formatters.money(summary.invoiced), symbol: "doc.text", tone: .info)
            MetricTile(title: "Encaissé", value: Formatters.money(summary.collected), symbol: "checkmark.seal", tone: .positive)
            MetricTile(title: "En attente", value: Formatters.money(summary.outstanding), symbol: "clock", tone: summary.overdueCount > 0 ? .danger : .warning)
        }
    }

    private var contactCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !customer.email.isEmpty {
                ContactLine(symbol: "envelope", value: customer.email)
            }
            if !customer.phone.isEmpty {
                ContactLine(symbol: "phone", value: customer.phone)
            }
            if !customer.fullAddress.isEmpty {
                ContactLine(symbol: "mappin.and.ellipse", value: customer.fullAddress)
            }
            if !customer.siret.isEmpty {
                ContactLine(symbol: "number", value: "SIRET \(customer.siret)")
            }
            if !customer.vatNumber.isEmpty {
                ContactLine(symbol: "percent", value: "TVA \(customer.vatNumber)")
            }
            if !customer.notes.isEmpty {
                Divider().background(Theme.separator)
                Text(customer.notes)
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.inkSecondary)
            }
            if customer.email.isEmpty && customer.phone.isEmpty && customer.fullAddress.isEmpty {
                Text("Aucune coordonnée renseignée.")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.inkTertiary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface(padding: 18)
    }

    private var invoicesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeaderLabel(title: "Factures")
            ForEach(customerInvoices) { invoice in
                NavigationLink(value: invoice) {
                    InvoiceRowCard(invoice: invoice)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var quotesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeaderLabel(title: "Devis")
            ForEach(customerQuotes) { quote in
                NavigationLink(value: quote) {
                    QuoteRowCard(quote: quote)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var actions: some View {
        VStack(spacing: 10) {
            Button("Créer une facture") {
                newInvoice = DocumentService.makeInvoice(company: company, customer: customer, context: modelContext)
            }
            .buttonStyle(PrimaryButtonStyle())

            Button("Créer un devis") {
                newQuote = DocumentService.makeQuote(company: company, customer: customer, context: modelContext)
            }
            .buttonStyle(SecondaryButtonStyle())
        }
        .padding(.top, 4)
    }
}

private struct ContactLine: View {
    let symbol: String
    let value: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 13))
                .foregroundStyle(Theme.inkTertiary)
                .frame(width: 20)
            Text(value)
                .font(.system(size: 15))
                .foregroundStyle(Theme.ink)
            Spacer()
        }
        .accessibilityElement(children: .combine)
    }
}
