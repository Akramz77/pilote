import MessageUI
import SwiftData
import SwiftUI

private enum ReminderChannel: String, CaseIterable, Identifiable {
    case mail = "E-mail", sms = "SMS", whatsapp = "WhatsApp"
    var id: String { rawValue }
}

/// Prepares a payment reminder. Nothing is ever sent without the user's action:
/// the message opens in the mail composer, then the reminder is logged.
struct ReminderComposerView: View {
    let invoice: Invoice
    let company: Company

    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var level: ReminderLevel = .friendly
    @State private var recipient: String = ""
    @State private var subject: String = ""
    @State private var messageBody: String = ""
    @State private var isPresentingMail = false
    @State private var isSharing = false
    @State private var infoMessage: String?
    @State private var channel: ReminderChannel = .mail
    @State private var isFormalNotice = false
    @Query private var allInvoices: [Invoice]
    @Environment(\.openURL) private var openURL

    init(invoice: Invoice, company: Company) {
        self.invoice = invoice
        self.company = company
        let cid = company.id
        _allInvoices = Query(filter: #Predicate<Invoice> { $0.companyID == cid })
    }

    private var risk: ClientRisk {
        let name = invoice.clientLabel
        let id = invoice.customer?.id
        return ClientRiskService.assess(customerInvoices: allInvoices.filter { id != nil ? $0.customer?.id == id : $0.clientLabel == name })
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    summaryCard
                    riskCard

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Niveau de relance")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Theme.inkSecondary)
                        Picker("Niveau", selection: $level) {
                            ForEach(ReminderLevel.allCases) { option in
                                Text(option.label).tag(option)
                            }
                        }
                        .pickerStyle(.segmented)
                        .onChange(of: level) { _, _ in regenerate() }
                    }
                    .cardSurface()

                    Picker("Canal", selection: $channel) {
                        ForEach(ReminderChannel.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: channel) { _, _ in regenerate() }

                    VStack(spacing: 12) {
                        FormTextField(title: "Destinataire", text: $recipient, contentType: .emailAddress, keyboard: .emailAddress)
                        Divider().background(Theme.separator)
                        FormTextField(title: "Objet", text: $subject)
                    }
                    .cardSurface()

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Message")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Theme.inkSecondary)
                        TextEditor(text: $messageBody)
                            .font(.system(size: 15))
                            .frame(minHeight: 240)
                            .scrollContentBackground(.hidden)
                    }
                    .cardSurface()

                    if let infoMessage {
                        InfoNote(text: infoMessage, symbol: "checkmark.circle")
                    }

                    VStack(spacing: 10) {
                        if channel == .mail {
                            Button {
                                sendByMail()
                            } label: {
                                Label("Ouvrir dans Mail", systemImage: "envelope")
                            }
                            .buttonStyle(PrimaryButtonStyle())
                        } else {
                            Button {
                                openMessaging()
                            } label: {
                                Label("Ouvrir \(channel.rawValue)", systemImage: "message")
                            }
                            .buttonStyle(PrimaryButtonStyle())
                        }
                        if invoice.status == .overdue && invoice.daysOverdue >= 15 {
                            Button {
                                prepareFormalNotice()
                            } label: {
                                Label("Rédiger la mise en demeure", systemImage: "doc.text.magnifyingglass")
                            }
                            .buttonStyle(SecondaryButtonStyle(tint: Theme.terracotta))
                        }

                        Button {
                            isSharing = true
                        } label: {
                            Label("Partager le message", systemImage: "square.and.arrow.up")
                        }
                        .buttonStyle(SecondaryButtonStyle())

                        Button {
                            logReminder(markSent: true)
                        } label: {
                            Label("Marquer comme envoyée", systemImage: "checkmark")
                        }
                        .buttonStyle(SecondaryButtonStyle(tint: Theme.inkSecondary))
                    }
                }
                .padding(.horizontal, Theme.hMargin)
                .padding(.bottom, 28)
            }
            .canvasBackground()
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Relance")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fermer") { dismiss() }
                }
            }
            .sheet(isPresented: $isSharing) {
                ShareSheet(items: [subject + "\n\n" + messageBody])
            }
            .sheet(isPresented: $isPresentingMail) {
                MailComposeView(recipients: [recipient], subject: subject, body: messageBody, attachment: pdfAttachment()) { sent in
                    if sent { logReminder(markSent: true) }
                }
            }
            .onAppear(perform: initialize)
        }
    }

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(invoice.clientLabel)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Theme.ink)
            Text("\(invoice.number) · \(Formatters.money(invoice.remainingAmount, currency: invoice.currency)) restant")
                .font(.system(size: 14))
                .foregroundStyle(Theme.inkSecondary)
            if invoice.status == .overdue {
                Text("En retard depuis \(Formatters.plural(max(invoice.daysOverdue, 0), "jour", "jours"))")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Theme.terracotta)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }

    private var riskCard: some View {
        let r = risk
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                StatusChip(label: r.level.label, tone: r.level.tone, compact: true)
                Spacer()
            }
            ForEach(r.reasons, id: \.self) { Text("• \($0)").font(.system(size: 13)).foregroundStyle(Theme.inkSecondary) }
            Text(advice(for: r.level)).font(.system(size: 13, weight: .medium)).foregroundStyle(Theme.ink)
            Text("Analyse faite sur l'appareil, à partir de l'historique de paiement de ce client.").font(.system(size: 11)).foregroundStyle(Theme.inkTertiary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }

    private func advice(for level: ClientRisk.Level) -> String {
        switch level {
        case .low: "Conseil : un message amical par e-mail suffit."
        case .watch: "Conseil : relance par SMS ou WhatsApp, ton plus direct."
        case .high: "Conseil : ton ferme, puis mise en demeure si aucun règlement sous 8 jours."
        }
    }

    private func initialize() {
        level = ReminderTemplates.suggestedLevel(for: invoice)
        switch risk.level {
        case .low: break
        case .watch: channel = invoice.customer?.phone.isEmpty == false ? .sms : .mail
            if level == .friendly { level = .second }
        case .high: channel = invoice.customer?.phone.isEmpty == false ? .whatsapp : .mail
            level = .final
        }
        recipient = invoice.customer?.email ?? ""
        regenerate()
    }

    private func regenerate() {
        let renderContext = ReminderTemplates.context(invoice: invoice, company: company, senderName: appState.currentUser?.displayName ?? company.displayName)
        isFormalNotice = false
        subject = ReminderTemplates.defaultSubject(level: level, invoiceNumber: invoice.number)
        if channel == .mail {
            messageBody = ReminderTemplates.render(ReminderTemplates.defaultBody(level: level), context: renderContext)
        } else {
            messageBody = ReminderTemplates.render(ReminderTemplates.shortBody(level: level), context: renderContext)
        }
    }

    private func prepareFormalNotice() {
        let renderContext = ReminderTemplates.context(invoice: invoice, company: company, senderName: appState.currentUser?.displayName ?? company.displayName)
        level = .final
        channel = .mail
        isFormalNotice = true
        subject = "Mise en demeure de payer — facture \(invoice.number)"
        messageBody = ReminderTemplates.render(ReminderTemplates.formalNoticeBody, context: renderContext)
        infoMessage = "Mise en demeure prête : relisez-la, envoyez-la de préférence en recommandé avec accusé de réception."
    }

    private func openMessaging() {
        let phone = (invoice.customer?.phone ?? "").filter { $0.isNumber || $0 == "+" }
        let encoded = messageBody.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        let urlString: String
        if channel == .whatsapp {
            let digits = phone.hasPrefix("0") ? "33" + phone.dropFirst() : phone.replacingOccurrences(of: "+", with: "")
            urlString = "https://wa.me/\(digits)?text=\(encoded)"
        } else {
            urlString = "sms:\(phone)&body=\(encoded)"
        }
        guard let url = URL(string: urlString) else { return }
        openURL(url)
        infoMessage = "Message ouvert dans \(channel.rawValue). Une fois envoyé, touchez « Marquer comme envoyée »."
    }

    private func sendByMail() {
        guard MFMailComposeViewController.canSendMail() else {
            infoMessage = "Aucun compte Mail n'est configuré sur cet appareil. Utilisez « Partager le message »."
            return
        }
        isPresentingMail = true
    }

    private func pdfAttachment() -> Data? {
        PDFService.render(PDFService.data(for: invoice, company: company))
    }

    private func logReminder(markSent: Bool) {
        let reminder = DocumentService.createReminder(for: invoice, level: level, company: company, user: appState.currentUser, context: modelContext)
        reminder.recipientEmail = recipient
        reminder.subject = subject
        reminder.body = messageBody
        if markSent {
            DocumentService.markReminderSent(reminder, user: appState.currentUser, context: modelContext)
        }
        infoMessage = "Relance enregistrée dans l'historique de la facture."
        dismiss()
    }
}

/// Native mail composer wrapper with the invoice PDF attached.
struct MailComposeView: UIViewControllerRepresentable {
    let recipients: [String]
    let subject: String
    let body: String
    var attachment: Data?
    var onFinish: (Bool) -> Void

    func makeUIViewController(context: Context) -> MFMailComposeViewController {
        let controller = MFMailComposeViewController()
        controller.mailComposeDelegate = context.coordinator
        controller.setToRecipients(recipients.filter { !$0.isEmpty })
        controller.setSubject(subject)
        controller.setMessageBody(body, isHTML: false)
        if let attachment {
            controller.addAttachmentData(attachment, mimeType: "application/pdf", fileName: "facture.pdf")
        }
        return controller
    }

    func updateUIViewController(_ uiViewController: MFMailComposeViewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(onFinish: onFinish) }

    final class Coordinator: NSObject, MFMailComposeViewControllerDelegate {
        private let onFinish: (Bool) -> Void

        init(onFinish: @escaping (Bool) -> Void) {
            self.onFinish = onFinish
        }

        nonisolated func mailComposeController(_ controller: MFMailComposeViewController, didFinishWith result: MFMailComposeResult, error: Error?) {
            let sent = result == .sent
            Task { @MainActor in
                controller.dismiss(animated: true)
                self.onFinish(sent)
            }
        }
    }
}
