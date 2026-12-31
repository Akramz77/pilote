import SwiftData
import SwiftUI

/// Reusable catalogue of services inserted into documents in one tap.
struct ProductsView: View {
    let company: Company

    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext
    @Query private var products: [Product]

    @State private var editing: Product?
    @State private var isCreating = false

    init(company: Company) {
        self.company = company
        let id = company.id
        _products = Query(filter: #Predicate<Product> { $0.companyID == id }, sort: \.name)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                if products.isEmpty {
                    EmptyStateView(
                        symbol: "shippingbox",
                        title: "Aucune prestation",
                        message: "Enregistrez vos prestations récurrentes pour les insérer instantanément dans vos devis et factures.",
                        actionLabel: "Ajouter une prestation",
                        action: { isCreating = true }
                    )
                } else {
                    ForEach(products) { product in
                        Button {
                            editing = product
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(product.name)
                                        .font(.system(size: 16, weight: .semibold))
                                        .foregroundStyle(Theme.ink)
                                    Text("\(Formatters.money(product.unitPriceHT)) HT · \(product.unit)")
                                        .font(.system(size: 13))
                                        .foregroundStyle(Theme.inkSecondary)
                                }
                                Spacer()
                                Text(Formatters.percent(product.vatRate))
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundStyle(Theme.inkTertiary)
                            }
                            .cardSurface()
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button(role: .destructive) {
                                modelContext.delete(product)
                                appState.save()
                            } label: {
                                Label("Supprimer", systemImage: "trash")
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, Theme.hMargin)
            .padding(.bottom, 28)
        }
        .canvasBackground()
        .navigationTitle("Produits & services")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { isCreating = true } label: { Image(systemName: "plus") }
                    .accessibilityLabel("Ajouter une prestation")
            }
        }
        .sheet(isPresented: $isCreating) {
            ProductEditorView(product: nil, company: company)
        }
        .sheet(item: $editing) { product in
            ProductEditorView(product: product, company: company)
        }
    }
}

private struct ProductEditorView: View {
    let product: Product?
    let company: Company

    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var details = ""
    @State private var unit = "jour"
    @State private var price: Decimal = 0
    @State private var vatRate: Decimal = 20

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    VStack(spacing: 14) {
                        FormTextField(title: "Nom", text: $name)
                        FormTextField(title: "Description", text: $details)
                    }
                    .cardSurface()

                    VStack(spacing: 14) {
                        HStack(spacing: 12) {
                            DecimalField(title: "Prix unitaire HT", value: $price)
                            FormTextField(title: "Unité", text: $unit)
                        }
                        if company.chargesVAT {
                            DecimalField(title: "TVA %", value: $vatRate)
                        }
                    }
                    .cardSurface()
                }
                .padding(.horizontal, Theme.hMargin)
                .padding(.bottom, 28)
            }
            .canvasBackground()
            .navigationTitle(product == nil ? "Nouvelle prestation" : "Modifier")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer") { save() }
                        .fontWeight(.semibold)
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear {
                guard let product else {
                    vatRate = company.chargesVAT ? company.defaultVATRate : 0
                    return
                }
                name = product.name
                details = product.details
                unit = product.unit
                price = product.unitPriceHT
                vatRate = product.vatRate
            }
        }
    }

    private func save() {
        let target = product ?? Product(companyID: company.id, name: name, unitPriceHT: price)
        target.name = name
        target.details = details
        target.unit = unit
        target.unitPriceHT = price
        target.vatRate = company.chargesVAT ? vatRate : 0
        if product == nil {
            modelContext.insert(target)
            appState.audit(.productCreated, entityType: "Product", entityID: target.id, entityLabel: target.name)
        }
        appState.save()
        dismiss()
    }
}
