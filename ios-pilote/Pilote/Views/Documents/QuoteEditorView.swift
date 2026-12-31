import SwiftData
import SwiftUI

struct QuoteEditorView: View {
    let quote: Quote
    let company: Company
    var isNew: Bool = false

    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var customer: Customer?
    @State private var issueDate: Date = Date()
    @State private var expiryDate: Date = Date()
    @State private var lines: [EditableLine] = []
    @State private var notes: String = ""
    @State private var terms: String = ""
    @State private var footer: String = ""
    @State private var template: DocumentTemplate = .premium
    @State private var isPickingProduct = false
    @State private var errorMessage: String?
    @State private var didLoad = false

    private var totals: DocumentTotals {
        DocumentTotals.aggregate(lines.map(\.math))
    }

    private var canSave: Bool {
        customer != nil && !lines.isEmpty && lines.allSatisfy { !$0.itemDescription.trimmingCharacters(in: .whitespaces).isEmpty }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    headerCard
                    CustomerPickerField(company: company, selection: $customer)

                    VStack(spacing: 12) {
                        DatePicker("Date d'émission", selection: $issueDate, displayedComponents: .date)
                        Divider().background(Theme.separator)
                        DatePicker("Valable jusqu'au", selection: $expiryDate, displayedComponents: .date)
                    }
                    .cardSurface()
                    .environment(\.locale, Formatters.locale)

                    VStack(spacing: 12) {
                        SectionHeaderLabel(title: "Prestations")
                        ForEach($lines) { $line in
                            LineEditorCard(
                                line: $line,
                                showsVAT: company.chargesVAT,
                                availableRates: company.enabledVATRates,
                                currency: quote.currency
                            ) {
                                withAnimation { lines.removeAll { $0.id == line.id } }
                            }
                        }
                        HStack(spacing: 10) {
                            Button {
                                withAnimation {
                                    lines.append(EditableLine(vatRate: company.chargesVAT ? company.defaultVATRate : 0))
                                }
                            } label: {
                                Label("Ligne", systemImage: "plus")
                                    .font(.system(size: 14, weight: .semibold))
                                    .frame(maxWidth: .infinity, minHeight: 44)
                            }
                            .buttonStyle(SecondaryButtonStyle())

                            Button {
                                isPickingProduct = true
                            } label: {
                                Label("Catalogue", systemImage: "shippingbox")
                                    .font(.system(size: 14, weight: .semibold))
                                    .frame(maxWidth: .infinity, minHeight: 44)
                            }
                            .buttonStyle(SecondaryButtonStyle(tint: Theme.azure))
                        }
                    }

                    TotalsCard(totals: totals, showsVAT: company.chargesVAT, currency: quote.currency)

                    VStack(alignment: .leading, spacing: 14) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Notes")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(Theme.inkSecondary)
                            TextField("Visible sur le devis", text: $notes, axis: .vertical)
                                .lineLimit(2...5)
                                .font(.system(size: 15))
                        }
                        Divider().background(Theme.separator)
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Conditions")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(Theme.inkSecondary)
                            TextField("Conditions d'acceptation", text: $terms, axis: .vertical)
                                .lineLimit(2...5)
                                .font(.system(size: 15))
                        }
                        Divider().background(Theme.separator)
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Modèle de document")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(Theme.inkSecondary)
                            Picker("Modèle", selection: $template) {
                                ForEach(DocumentTemplate.allCases) { option in
                                    Text(option.label).tag(option)
                                }
                            }
                            .pickerStyle(.segmented)
                        }
                    }
                    .cardSurface()

                    if let errorMessage {
                        InlineErrorView(message: errorMessage)
                    }
                }
                .padding(.horizontal, Theme.hMargin)
                .padding(.bottom, 28)
            }
            .canvasBackground()
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(isNew ? "Nouveau devis" : "Modifier le devis")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { cancel() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer") { save() }
                        .fontWeight(.semibold)
                        .disabled(!canSave)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Terminé") {
                        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                    }
                }
            }
            .sheet(isPresented: $isPickingProduct) {
                ProductPickerSheet(company: company) { product in
                    lines.append(EditableLine(product: product))
                }
            }
            .onAppear(perform: load)
        }
    }

    private var headerCard: some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text("Numéro")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.inkSecondary)
                Text(quote.number)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(Theme.ink)
            }
            Spacer()
            StatusChip(label: quote.status.label, tone: quote.status.tone)
        }
        .cardSurface()
    }

    private func load() {
        guard !didLoad else { return }
        didLoad = true
        customer = quote.customer
        issueDate = quote.issueDate
        expiryDate = quote.expiryDate
        notes = quote.notes
        terms = quote.paymentTermsText
        footer = quote.footerText.isEmpty ? company.documentFooter : quote.footerText
        template = quote.template
        lines = quote.sortedItems.map { EditableLine(item: $0) }
        if lines.isEmpty {
            lines = [EditableLine(vatRate: company.chargesVAT ? company.defaultVATRate : 0)]
        }
    }

    private func save() {
        guard canSave else { return }
        quote.customer = customer
        quote.customerNameSnapshot = customer?.displayName ?? quote.customerNameSnapshot
        quote.issueDate = issueDate
        quote.expiryDate = expiryDate
        quote.notes = notes
        quote.paymentTermsText = terms
        quote.footerText = footer
        quote.template = template
        quote.updatedAt = Date()

        for item in quote.sortedItems { modelContext.delete(item) }
        quote.items = []
        for (index, line) in lines.enumerated() {
            let item = QuoteItem(
                position: index,
                itemDescription: line.itemDescription,
                quantity: line.quantity,
                unit: line.unit,
                unitPriceHT: line.unitPriceHT,
                vatRate: company.chargesVAT ? line.vatRate : 0,
                discountPercent: line.discountPercent
            )
            item.quote = quote
            modelContext.insert(item)
        }

        appState.audit(
            isNew ? .quoteCreated : .quoteUpdated,
            entityType: "Quote",
            entityID: quote.id,
            entityLabel: quote.number,
            metadata: Formatters.money(totals.totalTTC, currency: quote.currency)
        )
        do {
            try modelContext.save()
            AnalyticsService.shared.track(.quoteCreated)
            dismiss()
        } catch {
            errorMessage = "Le devis n'a pas pu être enregistré. Réessayez."
            print("[QuoteEditor] save failed: \(error.localizedDescription)")
        }
    }

    private func cancel() {
        if isNew {
            company.quoteCounter = max(0, company.quoteCounter - 1)
            modelContext.delete(quote)
            try? modelContext.save()
        }
        dismiss()
    }
}
