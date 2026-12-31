import SwiftData
import SwiftUI

nonisolated enum CustomerFilter: String, CaseIterable, Identifiable, Sendable {
    case all, individuals, businesses, active, late

    nonisolated var id: String { rawValue }

    nonisolated var label: String {
        switch self {
        case .all: "Tous"
        case .individuals: "Particuliers"
        case .businesses: "Entreprises"
        case .active: "Actifs"
        case .late: "En retard"
        }
    }
}

struct CustomersView: View {
    let company: Company

    @Environment(\.modelContext) private var modelContext
    @Query private var customers: [Customer]
    @Query private var invoices: [Invoice]

    @State private var search = ""
    @State private var filter: CustomerFilter = .all
    @State private var isCreating = false

    init(company: Company) {
        self.company = company
        let id = company.id
        _customers = Query(filter: #Predicate<Customer> { $0.companyID == id && $0.isArchived == false }, sort: \.name)
        _invoices = Query(filter: #Predicate<Invoice> { $0.companyID == id })
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(CustomerFilter.allCases) { option in
                            Button {
                                withAnimation(.easeInOut(duration: 0.2)) { filter = option }
                            } label: {
                                Text(option.label)
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(filter == option ? .white : Theme.ink)
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 9)
                                    .background(filter == option ? Theme.emerald : Theme.surface, in: .capsule)
                            }
                            .accessibilityAddTraits(filter == option ? [.isSelected] : [])
                        }
                    }
                }
                .scrollClipDisabled()

                if filtered.isEmpty {
                    EmptyStateView(
                        symbol: "person.2",
                        title: search.isEmpty ? "Aucun client" : "Aucun résultat",
                        message: search.isEmpty
                            ? "Ajoutez vos clients pour créer des devis et factures en quelques secondes."
                            : "Essayez un autre nom.",
                        actionLabel: search.isEmpty ? "Nouveau client" : nil,
                        action: search.isEmpty ? { isCreating = true } : nil
                    )
                } else {
                    LazyVStack(spacing: 12) {
                        ForEach(filtered) { customer in
                            NavigationLink(value: customer) {
                                CustomerRow(customer: customer, summary: summary(for: customer))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(.horizontal, Theme.hMargin)
            .padding(.bottom, 24)
        }
        .canvasBackground()
        .searchable(text: $search, prompt: "Rechercher un client")
        .navigationTitle("Clients")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { isCreating = true } label: { Image(systemName: "plus") }
                    .accessibilityLabel("Nouveau client")
            }
        }
        .sheet(isPresented: $isCreating) {
            CustomerEditorView(customer: nil, company: company)
        }
        .navigationDestination(for: Customer.self) { customer in
            CustomerDetailView(customer: customer, company: company)
        }
    }

    private var filtered: [Customer] {
        var result = customers
        switch filter {
        case .all: break
        case .individuals: result = result.filter { $0.kind == .individual }
        case .businesses: result = result.filter { $0.kind == .business }
        case .active: result = result.filter { customer in invoices.contains { $0.customer?.id == customer.id } }
        case .late: result = result.filter { customer in invoices.contains { $0.customer?.id == customer.id && $0.status == .overdue } }
        }
        if !search.isEmpty {
            let needle = MatchingEngine.normalize(search)
            result = result.filter { MatchingEngine.normalize($0.displayName).contains(needle) || MatchingEngine.normalize($0.email).contains(needle) }
        }
        return result
    }

    private func summary(for customer: Customer) -> CustomerSummary {
        CustomerSummary(customer: customer, invoices: invoices.filter { $0.customer?.id == customer.id })
    }
}

struct CustomerSummary {
    var invoiced: Decimal = 0
    var collected: Decimal = 0
    var outstanding: Decimal = 0
    var overdueCount: Int = 0
    var invoiceCount: Int = 0

    init(customer: Customer, invoices: [Invoice]) {
        for invoice in invoices where invoice.status != .cancelled {
            invoiceCount += 1
            if invoice.status != .draft {
                invoiced += invoice.totals.totalTTC
                collected += invoice.paidAmount
                outstanding += invoice.outstandingAmount
                if invoice.status == .overdue { overdueCount += 1 }
            }
        }
    }
}

private struct CustomerRow: View {
    let customer: Customer
    let summary: CustomerSummary

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(customer.kind == .business ? Theme.emeraldTint : Theme.brassTint)
                    .frame(width: 46, height: 46)
                Text(customer.initials.isEmpty ? "?" : customer.initials)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(customer.kind == .business ? Theme.emerald : Theme.brass)
            }
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                Text(customer.displayName)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                Text(summary.invoiceCount == 0 ? "Aucun document" : "\(Formatters.plural(summary.invoiceCount, "facture", "factures")) · \(Formatters.money(summary.invoiced))")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.inkSecondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)

            if summary.overdueCount > 0 {
                StatusChip(label: "En retard", tone: .danger, compact: true)
            } else if summary.outstanding > 0 {
                Text(Formatters.money(summary.outstanding))
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.emerald)
            }
            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.inkTertiary)
        }
        .cardSurface()
        .accessibilityElement(children: .combine)
    }
}
