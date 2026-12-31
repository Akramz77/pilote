import SwiftData
import SwiftUI

/// One search field across customers, quotes, invoices, payments and, once
/// banking is enabled, bank transactions.
struct GlobalSearchView: View {
    let company: Company

    @Environment(\.dismiss) private var dismiss
    @Query private var customers: [Customer]
    @Query private var invoices: [Invoice]
    @Query private var quotes: [Quote]
    @Query private var payments: [Payment]
    @Query private var transactions: [BankTransaction]

    @State private var query = ""

    init(company: Company) {
        self.company = company
        let id = company.id
        _customers = Query(filter: #Predicate<Customer> { $0.companyID == id }, sort: \.name)
        _invoices = Query(filter: #Predicate<Invoice> { $0.companyID == id }, sort: \.issueDate, order: .reverse)
        _quotes = Query(filter: #Predicate<Quote> { $0.companyID == id }, sort: \.issueDate, order: .reverse)
        _payments = Query(filter: #Predicate<Payment> { $0.companyID == id }, sort: \.date, order: .reverse)
        _transactions = Query(filter: #Predicate<BankTransaction> { $0.companyID == id }, sort: \.date, order: .reverse)
    }

    private var needle: String { MatchingEngine.normalize(query) }

    private var matchedCustomers: [Customer] {
        guard !needle.isEmpty else { return [] }
        return customers.filter {
            MatchingEngine.normalize($0.displayName).contains(needle) || MatchingEngine.normalize($0.email).contains(needle)
        }
    }

    private var matchedInvoices: [Invoice] {
        guard !needle.isEmpty else { return [] }
        return invoices.filter {
            MatchingEngine.normalize($0.clientLabel).contains(needle) || MatchingEngine.normalize($0.number).contains(needle)
        }
    }

    private var matchedQuotes: [Quote] {
        guard !needle.isEmpty else { return [] }
        return quotes.filter {
            MatchingEngine.normalize($0.clientLabel).contains(needle) || MatchingEngine.normalize($0.number).contains(needle)
        }
    }

    private var matchedPayments: [Payment] {
        guard !needle.isEmpty else { return [] }
        return payments.filter {
            MatchingEngine.normalize($0.reference).contains(needle)
                || MatchingEngine.normalize($0.invoice?.clientLabel ?? "").contains(needle)
                || MatchingEngine.normalize($0.invoice?.number ?? "").contains(needle)
        }
    }

    private var matchedTransactions: [BankTransaction] {
        guard !needle.isEmpty, FeatureFlags.shared.bankingEnabled else { return [] }
        return transactions.filter {
            MatchingEngine.normalize($0.label).contains(needle) || MatchingEngine.normalize($0.counterparty).contains(needle)
        }
    }

    private var hasResults: Bool {
        !(matchedCustomers.isEmpty && matchedInvoices.isEmpty && matchedQuotes.isEmpty && matchedPayments.isEmpty && matchedTransactions.isEmpty)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    if query.isEmpty {
                        EmptyStateView(
                            symbol: "magnifyingglass",
                            title: "Rechercher",
                            message: "Un nom de client, un numéro de document ou une référence de paiement."
                        )
                    } else if !hasResults {
                        EmptyStateView(
                            symbol: "questionmark.folder",
                            title: "Aucun résultat",
                            message: "Aucune donnée ne correspond à « \(query) »."
                        )
                    } else {
                        if !matchedCustomers.isEmpty {
                            section(title: "Clients") {
                                ForEach(matchedCustomers.prefix(5)) { customer in
                                    NavigationLink {
                                        CustomerDetailView(customer: customer, company: company)
                                    } label: {
                                        resultRow(icon: "person", title: customer.displayName, subtitle: customer.email.isEmpty ? customer.kind.label : customer.email, trailing: nil)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        if !matchedInvoices.isEmpty {
                            section(title: "Factures") {
                                ForEach(matchedInvoices.prefix(6)) { invoice in
                                    NavigationLink {
                                        InvoiceDetailView(invoice: invoice, company: company)
                                    } label: {
                                        resultRow(
                                            icon: "doc.text",
                                            title: "\(invoice.number) · \(invoice.clientLabel)",
                                            subtitle: InvoiceStatusEngine.summary(for: invoice),
                                            trailing: Formatters.money(invoice.totals.totalTTC, currency: invoice.currency)
                                        )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        if !matchedQuotes.isEmpty {
                            section(title: "Devis") {
                                ForEach(matchedQuotes.prefix(6)) { quote in
                                    NavigationLink {
                                        QuoteDetailView(quote: quote, company: company)
                                    } label: {
                                        resultRow(
                                            icon: "doc.plaintext",
                                            title: "\(quote.number) · \(quote.clientLabel)",
                                            subtitle: quote.status.label,
                                            trailing: Formatters.money(quote.totals.totalTTC, currency: quote.currency)
                                        )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        if !matchedPayments.isEmpty {
                            section(title: "Paiements") {
                                ForEach(matchedPayments.prefix(5)) { payment in
                                    resultRow(
                                        icon: payment.method.icon,
                                        title: payment.invoice?.clientLabel ?? payment.reference,
                                        subtitle: "\(payment.method.label) · \(Formatters.dayMonthYear(payment.date))",
                                        trailing: Formatters.money(payment.amount)
                                    )
                                }
                            }
                        }
                        if !matchedTransactions.isEmpty {
                            section(title: "Transactions") {
                                ForEach(matchedTransactions.prefix(5)) { transaction in
                                    resultRow(
                                        icon: "building.columns",
                                        title: transaction.counterparty.isEmpty ? transaction.label : transaction.counterparty,
                                        subtitle: Formatters.dayMonthYear(transaction.date),
                                        trailing: Formatters.money(transaction.amount, currency: transaction.currency)
                                    )
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, Theme.hMargin)
                .padding(.bottom, 24)
            }
            .canvasBackground()
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Client, facture, devis, paiement…")
            .navigationTitle("Recherche")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fermer") { dismiss() }
                }
            }
        }
    }

    @ViewBuilder
    private func section<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeaderLabel(title: title)
            VStack(spacing: 10) { content() }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func resultRow(icon: String, title: String, subtitle: String, trailing: String?) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 14))
                .foregroundStyle(Theme.emerald)
                .frame(width: 34, height: 34)
                .background(Theme.emeraldTint, in: .circle)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                Text(subtitle)
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.inkSecondary)
                    .lineLimit(1)
            }
            Spacer()
            if let trailing {
                Text(trailing)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.ink)
            }
        }
        .cardSurface(padding: 14)
        .accessibilityElement(children: .combine)
    }
}
