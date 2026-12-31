import SwiftData
import SwiftUI

struct InvoiceDetailView: View {
    let invoice: Invoice
    let company: Company

    @Environment(AppState.self) private var appState
    @State private var preSendReport: PreSendReport?
    @Environment(\.modelContext) private var modelContext

    @State private var isEditing = false
    @State private var isRecordingPayment = false
    @State private var isComposingReminder = false
    @State private var pdfData: Data?
    @State private var isCancelConfirmationPresented = false

    private var totals: DocumentTotals { invoice.totals }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                headerCard
                itemsCard
                totalsCard
                paymentsCard
                if !invoice.sortedReminders.isEmpty { remindersCard }
                if let quoteNumber = sourceQuoteNumber { sourceQuoteCard(quoteNumber) }
                actionsSection
            }
            .padding(.horizontal, Theme.hMargin)
            .padding(.bottom, 32)
        }
        .canvasBackground()
        .navigationTitle("Facture")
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
                    if invoice.status == .draft {
                        Button {
                            isEditing = true
                        } label: {
                            Label("Modifier", systemImage: "pencil")
                        }
                        Button {
                            requestSend()
                        } label: {
                            Label("Marquer comme envoyée", systemImage: "paperplane")
                        }
                    }
                    Button {
                        isComposingReminder = true
                    } label: {
                        Label("Préparer une relance", systemImage: "bell")
                    }
                    if invoice.status != .cancelled && invoice.status != .paid {
                        Button(role: .destructive) {
                            isCancelConfirmationPresented = true
                        } label: {
                            Label("Annuler la facture", systemImage: "xmark.circle")
                        }
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .accessibilityLabel("Actions")
            }
        }
        .sheet(isPresented: $isEditing) {
            InvoiceEditorView(invoice: invoice, company: company)
        }
        .sheet(isPresented: $isRecordingPayment) {
            PaymentEditorView(invoice: invoice)
        }
        .sheet(isPresented: $isComposingReminder) {
            ReminderComposerView(invoice: invoice, company: company)
        }
        .sheet(item: Binding(
            get: { pdfData.map { PDFPayload(data: $0) } },
            set: { if $0 == nil { pdfData = nil } }
        )) { payload in
            DocumentPDFScreen(title: invoice.number, fileName: invoice.number, pdfData: payload.data)
        }
        .confirmationDialog("Annuler cette facture ?", isPresented: $isCancelConfirmationPresented, titleVisibility: .visible) {
            Button("Annuler la facture", role: .destructive) {
                DocumentService.cancel(invoice: invoice, user: appState.currentUser, context: modelContext)
            }
            Button("Revenir", role: .cancel) {}
        } message: {
            Text("La facture restera visible dans votre historique mais ne sera plus comptée dans vos encaissements attendus.")
        }
    }

    // MARK: - Sections

    private var headerCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(invoice.clientLabel)
                        .font(.system(size: 24, weight: .bold))
                        .foregroundStyle(Theme.ink)
                    Text(invoice.number)
                        .font(.system(size: 14))
                        .foregroundStyle(Theme.inkSecondary)
                }
                Spacer()
                StatusChip(label: invoice.status.label, tone: invoice.status.tone)
            }

            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: "calendar")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.inkTertiary)
                    Text("Émise le \(Formatters.dayMonthYear(invoice.issueDate))")
                        .font(.system(size: 14))
                        .foregroundStyle(Theme.inkSecondary)
                    Spacer()
                }
                HStack(spacing: 8) {
                    Image(systemName: "calendar.badge.clock")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.inkTertiary)
                    Text("Échéance le \(Formatters.dayMonthYear(invoice.dueDate))")
                        .font(.system(size: 14))
                        .foregroundStyle(Theme.inkSecondary)
                    Spacer()
                    if invoice.status == .overdue {
                        Text("En retard depuis \(Formatters.plural(max(invoice.daysOverdue, 0), "jour", "jours"))")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(Theme.terracotta)
                    }
                }
            }
        }
        .cardSurface(padding: 18)
    }

    private var itemsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeaderLabel(title: "Prestations")
            ForEach(invoice.sortedItems) { item in
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(item.itemDescription.isEmpty ? "Prestation" : item.itemDescription)
                            .font(.system(size: 16, weight: .medium))
                            .foregroundStyle(Theme.ink)
                        Text("\(Formatters.quantity(item.quantity)) × \(Formatters.money(item.unitPriceHT, currency: invoice.currency, fractionDigits: 2))" + (item.discountPercent > 0 ? " · remise \(Formatters.percent(item.discountPercent))" : ""))
                            .font(.system(size: 13))
                            .foregroundStyle(Theme.inkSecondary)
                    }
                    Spacer(minLength: 10)
                    Text(Formatters.money(item.math.netHT, currency: invoice.currency, fractionDigits: 2))
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                }
                .accessibilityElement(children: .combine)
                if item.id != invoice.sortedItems.last?.id {
                    Divider().background(Theme.separator)
                }
            }
            if invoice.sortedItems.isEmpty {
                Text("Aucune ligne. Modifiez la facture pour en ajouter.")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.inkSecondary)
            }
            if !invoice.notes.isEmpty {
                Divider().background(Theme.separator)
                Text(invoice.notes)
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.inkSecondary)
            }
        }
        .cardSurface(padding: 18)
    }

    private var totalsCard: some View {
        TotalsCard(totals: totals, showsVAT: company.chargesVAT, currency: invoice.currency)
    }

    private var paymentsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeaderLabel(title: "Paiements")

            if invoice.sortedPayments.isEmpty {
                Text("Aucun règlement enregistré pour l'instant.")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.inkSecondary)
            } else {
                ForEach(invoice.sortedPayments) { payment in
                    HStack(spacing: 12) {
                        Image(systemName: payment.method.icon)
                            .font(.system(size: 14))
                            .foregroundStyle(Theme.emerald)
                            .frame(width: 34, height: 34)
                            .background(Theme.emeraldTint, in: .circle)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(payment.method.label) · \(Formatters.shortDate(payment.date))")
                                .font(.system(size: 15, weight: .medium))
                                .foregroundStyle(Theme.ink)
                            if !payment.reference.isEmpty {
                                Text(payment.reference)
                                    .font(.system(size: 12))
                                    .foregroundStyle(Theme.inkTertiary)
                            }
                        }
                        Spacer()
                        Text(Formatters.money(payment.amount, currency: invoice.currency))
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(Theme.ink)
                    }
                    .contextMenu {
                        Button(role: .destructive) {
                            DocumentService.removePayment(payment, user: appState.currentUser, context: modelContext)
                        } label: {
                            Label("Supprimer ce paiement", systemImage: "trash")
                        }
                    }
                }
            }

            Divider().background(Theme.separator)
            HStack(spacing: 12) {
                Image(systemName: invoice.remainingAmount > 0 ? "creditcard" : "checkmark.seal")
                    .font(.system(size: 14))
                    .foregroundStyle(invoice.remainingAmount > 0 ? Theme.terracotta : Theme.emerald)
                    .frame(width: 34, height: 34)
                    .background(invoice.remainingAmount > 0 ? Theme.terracottaTint : Theme.emeraldTint, in: .circle)
                Text(invoice.remainingAmount > 0 ? "Reste à payer" : "Réglée intégralement")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                Spacer()
                Text(Formatters.money(invoice.remainingAmount, currency: invoice.currency))
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(invoice.remainingAmount > 0 ? Theme.terracotta : Theme.emerald)
            }
        }
        .cardSurface(padding: 18)
    }

    private var remindersCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeaderLabel(title: "Relances")
            ForEach(invoice.sortedReminders) { reminder in
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(reminder.level.label)
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(Theme.ink)
                        Text(reminder.sentAt.map { "Envoyée le \(Formatters.dayMonthYear($0))" } ?? "Préparée le \(Formatters.dayMonthYear(reminder.createdAt))")
                            .font(.system(size: 12))
                            .foregroundStyle(Theme.inkSecondary)
                    }
                    Spacer()
                    StatusChip(label: reminder.status.label, tone: reminder.status == .sent ? .positive : .neutral, compact: true)
                }
            }
        }
        .cardSurface(padding: 18)
    }

    private func sourceQuoteCard(_ number: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "arrow.triangle.branch")
                .foregroundStyle(Theme.azure)
            Text("Issue du devis \(number)")
                .font(.system(size: 14))
                .foregroundStyle(Theme.inkSecondary)
            Spacer()
        }
        .cardSurface(padding: 14)
    }

    private var actionsSection: some View {
        VStack(spacing: 10) {
            if invoice.status == .draft {
                Button("Marquer comme envoyée") {
                    requestSend()
                }
                .buttonStyle(PrimaryButtonStyle())
            }
            if invoice.outstandingAmount > 0 {
                Button("Enregistrer un paiement") { isRecordingPayment = true }
                    .buttonStyle(PrimaryButtonStyle())
            }
            Button {
                isComposingReminder = true
            } label: {
                Label("Envoyer une relance", systemImage: "paperplane")
            }
            .buttonStyle(SecondaryButtonStyle())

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
                DocumentService.markSent(invoice: invoice, user: appState.currentUser, context: modelContext)
            }
        }
    }

    private func requestSend() {
        let lines = invoice.sortedItems.map { PreSendLine(description: $0.itemDescription, quantity: $0.quantity, unitPriceHT: $0.unitPriceHT, vatRate: $0.vatRate) }
        let report = PreSendCheckService.check(company: company, customer: invoice.customer, clientName: invoice.clientLabel, lines: lines, paymentTerms: invoice.paymentTermsText, isInvoice: true)
        if report.issues.isEmpty {
            DocumentService.markSent(invoice: invoice, user: appState.currentUser, context: modelContext)
        } else {
            preSendReport = report
        }
    }

    private var sourceQuoteNumber: String? {
        guard let id = invoice.sourceQuoteID else { return nil }
        let descriptor = FetchDescriptor<Quote>(predicate: #Predicate { $0.id == id })
        return (try? modelContext.fetch(descriptor).first)?.number
    }

    private func preparePDF() {
        pdfData = PDFService.render(PDFService.data(for: invoice, company: company))
        AnalyticsService.shared.track(.pdfExported)
    }
}

/// Small identifiable wrapper so PDF data can drive a `sheet(item:)`.
struct PDFPayload: Identifiable {
    let id = UUID()
    let data: Data
}
