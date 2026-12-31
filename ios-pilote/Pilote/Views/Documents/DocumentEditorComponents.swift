import SwiftData
import SwiftUI

/// Editable value type for a document line. Editors work on these and only
/// write to SwiftData on save, so a cancelled edit never leaves partial rows.
struct EditableLine: Identifiable, Equatable {
    var id: UUID = UUID()
    var itemDescription: String = ""
    var quantity: Decimal = 1
    var unit: String = "unité"
    var unitPriceHT: Decimal = 0
    var vatRate: Decimal = 20
    var discountPercent: Decimal = 0

    var math: LineMath {
        LineMath(quantity: quantity, unitPriceHT: unitPriceHT, vatRate: vatRate, discountPercent: discountPercent)
    }

    init(id: UUID = UUID(), itemDescription: String = "", quantity: Decimal = 1, unit: String = "unité", unitPriceHT: Decimal = 0, vatRate: Decimal = 20, discountPercent: Decimal = 0) {
        self.id = id
        self.itemDescription = itemDescription
        self.quantity = quantity
        self.unit = unit
        self.unitPriceHT = unitPriceHT
        self.vatRate = vatRate
        self.discountPercent = discountPercent
    }

    init(item: InvoiceItem) {
        self.init(id: item.id, itemDescription: item.itemDescription, quantity: item.quantity, unit: item.unit, unitPriceHT: item.unitPriceHT, vatRate: item.vatRate, discountPercent: item.discountPercent)
    }

    init(item: QuoteItem) {
        self.init(id: item.id, itemDescription: item.itemDescription, quantity: item.quantity, unit: item.unit, unitPriceHT: item.unitPriceHT, vatRate: item.vatRate, discountPercent: item.discountPercent)
    }

    init(product: Product) {
        self.init(itemDescription: product.name, quantity: 1, unit: product.unit, unitPriceHT: product.unitPriceHT, vatRate: product.vatRate)
    }
}

// MARK: - Line editing

struct LineEditorCard: View {
    @Binding var line: EditableLine
    let showsVAT: Bool
    let availableRates: [Decimal]
    let currency: String
    let onDelete: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                TextField("Désignation", text: $line.itemDescription, axis: .vertical)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(Theme.ink)
                Button(role: .destructive, action: onDelete) {
                    Image(systemName: "trash")
                        .font(.system(size: 14))
                        .foregroundStyle(Theme.terracotta)
                        .frame(width: 32, height: 32)
                }
                .accessibilityLabel("Supprimer la ligne")
            }

            HStack(spacing: 10) {
                DecimalField(title: "Quantité", value: $line.quantity)
                UnitField(unit: $line.unit)
                DecimalField(title: "P.U. HT", value: $line.unitPriceHT)
            }

            HStack(spacing: 10) {
                if showsVAT {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("TVA")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Theme.inkSecondary)
                        Menu {
                            ForEach(availableRates, id: \.self) { rate in
                                Button(Formatters.percent(rate)) { line.vatRate = rate }
                            }
                            Button("0 %") { line.vatRate = 0 }
                        } label: {
                            HStack {
                                Text(Formatters.percent(line.vatRate))
                                    .font(.system(size: 16))
                                    .foregroundStyle(Theme.ink)
                                Image(systemName: "chevron.up.chevron.down")
                                    .font(.system(size: 10))
                                    .foregroundStyle(Theme.inkTertiary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .frame(minHeight: 26)
                        }
                    }
                }
                DecimalField(title: "Remise %", value: $line.discountPercent)
                VStack(alignment: .trailing, spacing: 5) {
                    Text("Total HT")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Theme.inkSecondary)
                    Text(Formatters.money(line.math.netHT, currency: currency, fractionDigits: 2))
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                        .frame(minHeight: 26)
                }
            }
        }
        .cardSurface()
    }
}

struct DecimalField: View {
    let title: String
    @Binding var value: Decimal
    @State private var text: String = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Theme.inkSecondary)
            TextField("0", text: $text)
                .keyboardType(.decimalPad)
                .font(.system(size: 16))
                .foregroundStyle(Theme.ink)
                .focused($isFocused)
                .frame(minHeight: 26)
                .onAppear { text = format(value) }
                .onChange(of: text) { _, newValue in
                    let sanitized = newValue.replacingOccurrences(of: ",", with: ".")
                    value = Decimal(string: sanitized) ?? 0
                }
                .onChange(of: isFocused) { _, focused in
                    if !focused { text = format(value) }
                }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(title)
    }

    private func format(_ decimal: Decimal) -> String {
        decimal == 0 ? "" : Formatters.quantity(decimal)
    }
}

private struct UnitField: View {
    @Binding var unit: String
    private let presets = ["unité", "jour", "heure", "forfait", "mois", "km"]

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("Unité")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Theme.inkSecondary)
            Menu {
                ForEach(presets, id: \.self) { preset in
                    Button(preset) { unit = preset }
                }
            } label: {
                HStack {
                    Text(unit)
                        .font(.system(size: 16))
                        .foregroundStyle(Theme.ink)
                        .lineLimit(1)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 10))
                        .foregroundStyle(Theme.inkTertiary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(minHeight: 26)
            }
        }
    }
}

// MARK: - Totals

struct TotalsCard: View {
    let totals: DocumentTotals
    let showsVAT: Bool
    let currency: String

    var body: some View {
        VStack(spacing: 10) {
            if totals.discount > 0 {
                DetailRow(label: "Remises", value: "− \(Formatters.money(totals.discount, currency: currency, fractionDigits: 2))")
            }
            DetailRow(label: "Total HT", value: Formatters.money(totals.netHT, currency: currency, fractionDigits: 2))
            if showsVAT {
                ForEach(totals.vatByRate.sorted(by: { $0.key > $1.key }), id: \.key) { rate, amount in
                    DetailRow(label: "TVA \(Formatters.percent(rate))", value: Formatters.money(amount, currency: currency, fractionDigits: 2))
                }
            } else {
                Text("TVA non applicable, art. 293 B du CGI")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.inkTertiary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            Divider().background(Theme.separator)
            DetailRow(
                label: showsVAT ? "Total TTC" : "Total",
                value: Formatters.money(totals.totalTTC, currency: currency, fractionDigits: 2),
                isProminent: true
            )
        }
        .cardSurface()
    }
}

// MARK: - Customer selection

struct CustomerPickerField: View {
    let company: Company
    @Binding var selection: Customer?

    @State private var isPresenting = false

    var body: some View {
        Button {
            isPresenting = true
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    Circle().fill(Theme.emeraldTint).frame(width: 40, height: 40)
                    Image(systemName: "person")
                        .font(.system(size: 15))
                        .foregroundStyle(Theme.emerald)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("Client")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Theme.inkSecondary)
                    Text(selection?.displayName ?? "Sélectionner un client")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(selection == nil ? Theme.inkTertiary : Theme.ink)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.inkTertiary)
            }
        }
        .buttonStyle(.plain)
        .cardSurface()
        .sheet(isPresented: $isPresenting) {
            CustomerPickerSheet(company: company, selection: $selection)
        }
    }
}

private struct CustomerPickerSheet: View {
    let company: Company
    @Binding var selection: Customer?

    @Environment(\.dismiss) private var dismiss
    @Query private var customers: [Customer]
    @State private var search = ""
    @State private var isCreating = false

    init(company: Company, selection: Binding<Customer?>) {
        self.company = company
        _selection = selection
        let id = company.id
        _customers = Query(filter: #Predicate<Customer> { $0.companyID == id && $0.isArchived == false }, sort: \.name)
    }

    private var filtered: [Customer] {
        guard !search.isEmpty else { return customers }
        let needle = MatchingEngine.normalize(search)
        return customers.filter { MatchingEngine.normalize($0.displayName).contains(needle) }
    }

    var body: some View {
        NavigationStack {
            Group {
                if customers.isEmpty {
                    EmptyStateView(
                        symbol: "person.badge.plus",
                        title: "Aucun client",
                        message: "Ajoutez un client pour lui adresser vos documents.",
                        actionLabel: "Nouveau client",
                        action: { isCreating = true }
                    )
                } else {
                    List {
                        ForEach(filtered) { customer in
                            Button {
                                selection = customer
                                dismiss()
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(customer.displayName)
                                            .font(.system(size: 16, weight: .medium))
                                            .foregroundStyle(Theme.ink)
                                        if !customer.secondaryLine.isEmpty {
                                            Text(customer.secondaryLine)
                                                .font(.system(size: 13))
                                                .foregroundStyle(Theme.inkSecondary)
                                        }
                                    }
                                    Spacer()
                                    if selection?.id == customer.id {
                                        Image(systemName: "checkmark").foregroundStyle(Theme.emerald)
                                    }
                                }
                            }
                        }
                    }
                    .searchable(text: $search, prompt: "Rechercher un client")
                }
            }
            .navigationTitle("Clients")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fermer") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        isCreating = true
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel("Nouveau client")
                }
            }
            .sheet(isPresented: $isCreating) {
                CustomerEditorView(customer: nil, company: company) { created in
                    selection = created
                    dismiss()
                }
            }
        }
    }
}

// MARK: - Product catalogue insert

struct ProductPickerSheet: View {
    let company: Company
    let onPick: (Product) -> Void

    @Environment(\.dismiss) private var dismiss
    @Query private var products: [Product]

    init(company: Company, onPick: @escaping (Product) -> Void) {
        self.company = company
        self.onPick = onPick
        let id = company.id
        _products = Query(filter: #Predicate<Product> { $0.companyID == id }, sort: \.name)
    }

    var body: some View {
        NavigationStack {
            Group {
                if products.isEmpty {
                    EmptyStateView(
                        symbol: "shippingbox",
                        title: "Aucune prestation enregistrée",
                        message: "Enregistrez vos prestations récurrentes dans Plus › Produits & services pour les insérer en un geste."
                    )
                } else {
                    List(products) { product in
                        Button {
                            onPick(product)
                            dismiss()
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(product.name)
                                        .font(.system(size: 16, weight: .medium))
                                        .foregroundStyle(Theme.ink)
                                    Text("\(Formatters.money(product.unitPriceHT)) HT · \(product.unit)")
                                        .font(.system(size: 13))
                                        .foregroundStyle(Theme.inkSecondary)
                                }
                                Spacer()
                                Image(systemName: "plus.circle").foregroundStyle(Theme.emerald)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Prestations")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fermer") { dismiss() }
                }
            }
        }
    }
}
