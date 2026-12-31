import SwiftData
import SwiftUI

struct QuoteDetailView: View {
    let quote: Quote
    let company: Company

    @Environment(AppState.self) private var appState
    @State private var preSendReport: PreSendReport?
    @Environment(\.modelContext) private var modelContext

    @State private var isEditing = false
    @State private var pdfData: Data?
    @State private var convertedInvoice: Invoice?
    @State private var isConfirmingConversion = false
    @State private var errorMessage: String?

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                headerCard
                itemsCard
                TotalsCard(totals: quote.totals, showsVAT: company.chargesVAT, currency: quote.currency)
                statusCard
                actions
                if let errorMessage {
                    InlineErrorView(message: errorMessage)
                }
            }
            .padding(.horizontal, Theme.hMargin)
            .padding(.bottom, 32)
        }
        .canvasBackground()
        .navigationTitle("Devis")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        preparePDF()
                    } label: {
                        Label("Aperçu PDF", systemImage: "doc.richtext")
                    }
                    if !quote.status.isLocked {
                        Button {
                            isEditing = true
                        } label: {
                            Label("Modifier", systemImage: "pencil")
                        }
                    }
                    Button {
                        DocumentService.setStatus(.accepted, quote: quote, user: appState.currentUser, context: modelContext)
                    } label: {
                        Label("Marquer comme accepté", systemImage: "checkmark.circle")
                    }
                    Button {
                        DocumentService.setStatus(.refused, quote: quote, user: appState.currentUser, context: modelContext)
                    } label: {
                        Label("Marquer comme refusé", systemImage: "xmark.circle")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .accessibilityLabel("Actions")
            }
        }
        .sheet(isPresented: $isEditing) {
            QuoteEditorView(quote: quote, company: company)
        }
        .sheet(item: $convertedInvoice) { invoice in
            NavigationStack {
                InvoiceDetailView(invoice: invoice, company: company)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Fermer") { convertedInvoice = nil }
                        }
                    }
            }
        }
        .sheet(item: Binding(
            get: { pdfData.map { PDFPayload(data: $0) } },
            set: { if $0 == nil { pdfData = nil } }
        )) { payload in
            DocumentPDFScreen(title: quote.number, fileName: quote.number, pdfData: payload.data)
        }
        .confirmationDialog("Transformer ce devis en facture ?", isPresented: $isConfirmingConversion, titleVisibility: .visible) {
            Button("Transformer en facture") { convert() }
            Button("Annuler", role: .cancel) {}
        } message: {
            Text("Une nouvelle facture sera créée avec les mêmes lignes. Le devis \(quote.number) sera conservé et marqué comme transformé.")
        }
    }

    private var headerCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(quote.clientLabel)
                        .font(.system(size: 24, weight: .bold))
                        .foregroundStyle(Theme.ink)
                    Text(quote.number)
                        .font(.system(size: 14))
                        .foregroundStyle(Theme.inkSecondary)
                }
                Spacer()
                StatusChip(label: quote.status.label, tone: quote.status.tone)
            }
            HStack(spacing: 8) {
                Image(systemName: "calendar")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.inkTertiary)
                Text("Émis le \(Formatters.dayMonthYear(quote.issueDate)) · valable jusqu'au \(Formatters.dayMonthYear(quote.expiryDate))")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.inkSecondary)
                Spacer()
            }
        }
        .cardSurface(padding: 18)
    }

    private var itemsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeaderLabel(title: "Prestations")
            ForEach(quote.sortedItems) { item in
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(item.itemDescription.isEmpty ? "Prestation" : item.itemDescription)
                            .font(.system(size: 16, weight: .medium))
                            .foregroundStyle(Theme.ink)
                        Text("\(Formatters.quantity(item.quantity)) × \(Formatters.money(item.unitPriceHT, currency: quote.currency, fractionDigits: 2))")
                            .font(.system(size: 13))
                            .foregroundStyle(Theme.inkSecondary)
                    }
                    Spacer(minLength: 10)
                    Text(Formatters.money(item.math.netHT, currency: quote.currency, fractionDigits: 2))
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                }
                if item.id != quote.sortedItems.last?.id {
                    Divider().background(Theme.separator)
                }
            }
            if quote.sortedItems.isEmpty {
                Text("Aucune ligne. Modifiez le devis pour en ajouter.")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.inkSecondary)
            }
            if !quote.notes.isEmpty {
                Divider().background(Theme.separator)
                Text(quote.notes)
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.inkSecondary)
            }
        }
        .cardSurface(padding: 18)
    }

    private var statusCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Suivi")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.inkSecondary)
            if let converted = convertedInvoiceNumber {
                Label("Transformé en facture \(converted)", systemImage: "arrow.triangle.branch")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.emerald)
            } else if quote.isExpired {
                Label("Ce devis a dépassé sa date de validité.", systemImage: "clock.badge.exclamationmark")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.brass)
            } else if let sent = quote.sentAt {
                Label("Envoyé le \(Formatters.dayMonthYear(sent))", systemImage: "paperplane")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.inkSecondary)
            } else {
                Label("Brouillon — pas encore envoyé", systemImage: "pencil")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.inkSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface(padding: 16)
    }

    private var actions: some View {
        VStack(spacing: 10) {
            if quote.status != .converted {
                Button("Transformer en facture") { isConfirmingConversion = true }
                    .buttonStyle(PrimaryButtonStyle())
            }
            if quote.status == .draft {
                Button {
                    requestSend()
                } label: {
                    Label("Marquer comme envoyé", systemImage: "paperplane")
                }
                .buttonStyle(SecondaryButtonStyle())
            }
            Button {
                preparePDF()
            } label: {
                Label("Aperçu du PDF", systemImage: "doc.richtext")
            }
            .buttonStyle(SecondaryButtonStyle(tint: Theme.inkSecondary))
        }
        .padding(.top, 4)
        .sheet(item: $preSendReport) { report in
            PreSendSheet(report: report, company: company) {
                DocumentService.setStatus(.sent, quote: quote, user: appState.currentUser, context: modelContext)
            }
        }
    }

    private func requestSend() {
        let lines = quote.sortedItems.map { PreSendLine(description: $0.itemDescription, quantity: $0.quantity, unitPriceHT: $0.unitPriceHT, vatRate: $0.vatRate) }
        let report = PreSendCheckService.check(company: company, customer: quote.customer, clientName: quote.clientLabel, lines: lines, paymentTerms: nil, isInvoice: false)
        if report.issues.isEmpty {
            DocumentService.setStatus(.sent, quote: quote, user: appState.currentUser, context: modelContext)
        } else {
            preSendReport = report
        }
    }

    private var convertedInvoiceNumber: String? {
        guard let id = quote.convertedInvoiceID else { return nil }
        let descriptor = FetchDescriptor<Invoice>(predicate: #Predicate { $0.id == id })
        return (try? modelContext.fetch(descriptor).first)?.number
    }

    private func convert() {
        do {
            convertedInvoice = try DocumentService.convert(quote: quote, company: company, user: appState.currentUser, context: modelContext)
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func preparePDF() {
        pdfData = PDFService.render(PDFService.data(for: quote, company: company))
        AnalyticsService.shared.track(.pdfExported)
    }
}
