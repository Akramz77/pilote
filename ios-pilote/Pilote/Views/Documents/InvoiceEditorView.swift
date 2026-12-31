import SwiftData
import SwiftUI

/// Creates or edits an invoice. A finalised invoice keeps its number and can
/// only be edited while it is still a draft.
struct InvoiceEditorView: View {
    let invoice: Invoice
    let company: Company
    var isNew: Bool = false

    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var customer: Customer?
    @State private var issueDate: Date = Date()
    @State private var dueDate: Date = Date()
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
                    datesCard
                    linesSection
                    TotalsCard(totals: totals, showsVAT: company.chargesVAT, currency: invoice.currency)
                    optionsCard

                    if let errorMessage {
                        InlineErrorView(message: errorMessage)
                    }
                }
                .padding(.horizontal, Theme.hMargin)
                .padding(.bottom, 28)
            }
            .canvasBackground()
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(isNew ? "Nouvelle facture" : "Modifier la facture")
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
                    Button("Terminé") { hideKeyboard() }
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

    // MARK: - Sections

    private var headerCard: some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text("Numéro")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.inkSecondary)
                Text(invoice.number)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(Theme.ink)
            }
            Spacer()
            StatusChip(label: invoice.status.label, tone: invoice.status.tone)
        }
        .cardSurface()
    }

    private var datesCard: some View {
        VStack(spacing: 12) {
            DatePicker("Date d'émission", selection: $issueDate, displayedComponents: .date)
                .datePickerStyle(.compact)
            Divider().background(Theme.separator)
            DatePicker("Échéance", selection: $dueDate, displayedComponents: .date)
                .datePickerStyle(.compact)
            HStack(spacing: 8) {
                ForEach([0, 15, 30, 45], id: \.self) { days in
                    Button {
                        dueDate = Calendar.current.date(byAdding: .day, value: days, to: issueDate) ?? issueDate
                    } label: {
                        Text(days == 0 ? "Immédiat" : "\(days) j")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(Theme.emerald)
                            .frame(maxWidth: .infinity, minHeight: 34)
                            .background(Theme.emeraldTint, in: .capsule)
                    }
                }
            }
        }
        .cardSurface()
        .environment(\.locale, Formatters.locale)
    }

    private var linesSection: some View {
        VStack(spacing: 12) {
            SectionHeaderLabel(title: "Prestations")

            ForEach($lines) { $line in
                LineEditorCard(
                    line: $line,
                    showsVAT: company.chargesVAT,
                    availableRates: company.enabledVATRates,
                    currency: invoice.currency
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
    }

    private var optionsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Notes")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.inkSecondary)
                TextField("Visible sur le document", text: $notes, axis: .vertical)
                    .lineLimit(2...5)
                    .font(.system(size: 15))
            }
            Divider().background(Theme.separator)
            VStack(alignment: .leading, spacing: 6) {
                Text("Conditions de règlement")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.inkSecondary)
                TextField("Mentions de paiement", text: $terms, axis: .vertical)
                    .lineLimit(2...5)
                    .font(.system(size: 15))
            }
            Divider().background(Theme.separator)
            VStack(alignment: .leading, spacing: 6) {
                Text("Pied de page")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.inkSecondary)
                TextField("Mentions légales", text: $footer, axis: .vertical)
                    .lineLimit(1...3)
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
    }

    // MARK: - Persistence

    private func load() {
        guard !didLoad else { return }
        didLoad = true
        customer = invoice.customer
        issueDate = invoice.issueDate
        dueDate = invoice.dueDate
        notes = invoice.notes
        terms = invoice.paymentTermsText.isEmpty ? company.paymentTermsText : invoice.paymentTermsText
        footer = invoice.footerText.isEmpty ? company.documentFooter : invoice.footerText
        template = invoice.template
        lines = invoice.sortedItems.map { EditableLine(item: $0) }
        if lines.isEmpty {
            lines = [EditableLine(vatRate: company.chargesVAT ? company.defaultVATRate : 0)]
        }
    }

    private func save() {
        guard canSave else { return }
        invoice.customer = customer
        invoice.customerNameSnapshot = customer?.displayName ?? invoice.customerNameSnapshot
        invoice.issueDate = issueDate
        invoice.dueDate = dueDate
        invoice.notes = notes
        invoice.paymentTermsText = terms
        invoice.footerText = footer
        invoice.template = template
        invoice.updatedAt = Date()

        for item in invoice.sortedItems { modelContext.delete(item) }
        invoice.items = []
        for (index, line) in lines.enumerated() {
            let item = InvoiceItem(
                position: index,
                itemDescription: line.itemDescription,
                quantity: line.quantity,
                unit: line.unit,
                unitPriceHT: line.unitPriceHT,
                vatRate: company.chargesVAT ? line.vatRate : 0,
                discountPercent: line.discountPercent
            )
            item.invoice = invoice
            modelContext.insert(item)
        }

        InvoiceStatusEngine.refresh(invoice)
        appState.audit(
            isNew ? .invoiceCreated : .invoiceUpdated,
            entityType: "Invoice",
            entityID: invoice.id,
            entityLabel: invoice.number,
            metadata: Formatters.money(totals.totalTTC, currency: invoice.currency)
        )
        do {
            try modelContext.save()
            AnalyticsService.shared.track(isNew ? .invoiceCreated : .invoiceCreated)
            dismiss()
        } catch {
            errorMessage = "La facture n'a pas pu être enregistrée. Réessayez."
            print("[InvoiceEditor] save failed: \(error.localizedDescription)")
        }
    }

    private func cancel() {
        if isNew {
            // Roll back the reserved number so the sequence stays gap-free.
            company.invoiceCounter = max(0, company.invoiceCounter - 1)
            modelContext.delete(invoice)
            try? modelContext.save()
        }
        dismiss()
    }

    private func hideKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}
