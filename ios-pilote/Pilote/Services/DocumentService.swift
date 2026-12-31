import Foundation
import SwiftData

/// Business operations on quotes, invoices, payments and reminders.
/// Every mutation writes an audit entry and keeps statuses consistent.
@MainActor
enum DocumentService {

    // MARK: - Creation

    static func makeInvoice(company: Company, customer: Customer?, context: ModelContext) -> Invoice {
        let due = Calendar.current.date(byAdding: .day, value: company.defaultPaymentTermDays, to: Date()) ?? Date()
        let invoice = Invoice(
            companyID: company.id,
            number: NumberingService.nextInvoiceNumber(for: company, context: context),
            customer: customer,
            dueDate: due,
            currency: company.currency
        )
        invoice.paymentTermsText = company.paymentTermsText
        invoice.footerText = company.documentFooter
        invoice.template = company.defaultTemplate
        context.insert(invoice)
        return invoice
    }

    static func makeQuote(company: Company, customer: Customer?, context: ModelContext) -> Quote {
        let expiry = Calendar.current.date(byAdding: .day, value: 30, to: Date()) ?? Date()
        let quote = Quote(
            companyID: company.id,
            number: NumberingService.nextQuoteNumber(for: company, context: context),
            customer: customer,
            expiryDate: expiry,
            currency: company.currency
        )
        quote.paymentTermsText = "Bon pour accord : date, signature et mention « Bon pour accord »."
        quote.footerText = company.documentFooter
        quote.template = company.defaultTemplate
        context.insert(quote)
        return quote
    }

    // MARK: - Quote → invoice

    nonisolated enum ConversionError: LocalizedError, Sendable {
        case alreadyConverted
        case noItems

        nonisolated var errorDescription: String? {
            switch self {
            case .alreadyConverted: "Ce devis a déjà été transformé en facture."
            case .noItems: "Ajoutez au moins une ligne avant de transformer ce devis."
            }
        }
    }

    /// One-tap conversion. The quote is never deleted: it is marked `converted`
    /// and both documents keep a reference to each other.
    static func convert(quote: Quote, company: Company, user: UserAccount?, context: ModelContext) throws -> Invoice {
        guard quote.convertedInvoiceID == nil, quote.status != .converted else { throw ConversionError.alreadyConverted }
        guard !quote.sortedItems.isEmpty else { throw ConversionError.noItems }

        let due = Calendar.current.date(byAdding: .day, value: company.defaultPaymentTermDays, to: Date()) ?? Date()
        let invoice = Invoice(
            companyID: company.id,
            number: NumberingService.nextInvoiceNumber(for: company, context: context),
            customer: quote.customer,
            issueDate: Date(),
            dueDate: due,
            currency: quote.currency
        )
        invoice.customerNameSnapshot = quote.customerNameSnapshot
        invoice.notes = quote.notes
        invoice.paymentTermsText = company.paymentTermsText
        invoice.footerText = quote.footerText
        invoice.template = quote.template
        invoice.sourceQuoteID = quote.id
        context.insert(invoice)

        for item in quote.sortedItems {
            let copy = InvoiceItem(
                position: item.position,
                itemDescription: item.itemDescription,
                quantity: item.quantity,
                unit: item.unit,
                unitPriceHT: item.unitPriceHT,
                vatRate: item.vatRate,
                discountPercent: item.discountPercent
            )
            copy.invoice = invoice
            context.insert(copy)
        }

        quote.status = .converted
        quote.convertedInvoiceID = invoice.id
        quote.updatedAt = Date()

        AuditService.record(.quoteConverted, companyID: company.id, user: user, entityType: "Quote", entityID: quote.id, entityLabel: quote.number, metadata: "→ \(invoice.number)", context: context)
        AuditService.record(.invoiceCreated, companyID: company.id, user: user, entityType: "Invoice", entityID: invoice.id, entityLabel: invoice.number, metadata: "issu du devis \(quote.number)", context: context)
        try context.save()
        AnalyticsService.shared.track(.quoteConverted)
        AnalyticsService.shared.track(.invoiceCreated)
        return invoice
    }

    // MARK: - Duplication

    static func duplicate(invoice: Invoice, company: Company, user: UserAccount?, context: ModelContext) -> Invoice {
        let copy = makeInvoice(company: company, customer: invoice.customer, context: context)
        copy.notes = invoice.notes
        copy.paymentTermsText = invoice.paymentTermsText
        copy.footerText = invoice.footerText
        copy.template = invoice.template
        for item in invoice.sortedItems {
            let line = InvoiceItem(position: item.position, itemDescription: item.itemDescription, quantity: item.quantity, unit: item.unit, unitPriceHT: item.unitPriceHT, vatRate: item.vatRate, discountPercent: item.discountPercent)
            line.invoice = copy
            context.insert(line)
        }
        AuditService.record(.invoiceCreated, companyID: company.id, user: user, entityType: "Invoice", entityID: copy.id, entityLabel: copy.number, metadata: "duplication de \(invoice.number)", context: context)
        try? context.save()
        return copy
    }

    static func duplicate(quote: Quote, company: Company, user: UserAccount?, context: ModelContext) -> Quote {
        let copy = makeQuote(company: company, customer: quote.customer, context: context)
        copy.notes = quote.notes
        copy.paymentTermsText = quote.paymentTermsText
        copy.footerText = quote.footerText
        copy.template = quote.template
        for item in quote.sortedItems {
            let line = QuoteItem(position: item.position, itemDescription: item.itemDescription, quantity: item.quantity, unit: item.unit, unitPriceHT: item.unitPriceHT, vatRate: item.vatRate, discountPercent: item.discountPercent)
            line.quote = copy
            context.insert(line)
        }
        AuditService.record(.quoteCreated, companyID: company.id, user: user, entityType: "Quote", entityID: copy.id, entityLabel: copy.number, metadata: "duplication de \(quote.number)", context: context)
        try? context.save()
        return copy
    }

    // MARK: - Status transitions

    static func markSent(invoice: Invoice, user: UserAccount?, context: ModelContext) {
        guard invoice.status == .draft else { return }
        invoice.status = .sent
        invoice.sentAt = Date()
        invoice.updatedAt = Date()
        InvoiceStatusEngine.refresh(invoice)
        AuditService.record(.invoiceSent, companyID: invoice.companyID, user: user, entityType: "Invoice", entityID: invoice.id, entityLabel: invoice.number, context: context)
        NotificationService.shared.scheduleDueReminder(for: invoice, context: context)
        try? context.save()
        AnalyticsService.shared.track(.invoiceSent)
    }

    static func cancel(invoice: Invoice, user: UserAccount?, context: ModelContext) {
        invoice.status = .cancelled
        invoice.cancelledAt = Date()
        invoice.updatedAt = Date()
        AuditService.record(.invoiceCancelled, companyID: invoice.companyID, user: user, entityType: "Invoice", entityID: invoice.id, entityLabel: invoice.number, context: context)
        try? context.save()
    }

    static func setStatus(_ status: QuoteStatus, quote: Quote, user: UserAccount?, context: ModelContext) {
        guard quote.status != .converted else { return }
        quote.status = status
        quote.updatedAt = Date()
        if status == .sent { quote.sentAt = Date() }
        if status == .accepted || status == .refused { quote.decidedAt = Date() }
        AuditService.record(status == .sent ? .quoteSent : .quoteStatusChanged, companyID: quote.companyID, user: user, entityType: "Quote", entityID: quote.id, entityLabel: quote.number, metadata: status.label, context: context)
        try? context.save()
        if status == .sent { AnalyticsService.shared.track(.quoteSent) }
    }

    // MARK: - Payments

    @discardableResult
    static func addPayment(
        to invoice: Invoice,
        amount: Decimal,
        date: Date,
        method: PaymentMethod,
        reference: String,
        note: String,
        bankTransactionID: UUID? = nil,
        user: UserAccount?,
        context: ModelContext
    ) -> Payment {
        let payment = Payment(companyID: invoice.companyID, amount: amount, date: date, method: method, reference: reference, note: note, bankTransactionID: bankTransactionID)
        payment.invoice = invoice
        context.insert(payment)
        if invoice.status == .draft {
            invoice.status = .sent
            invoice.sentAt = invoice.sentAt ?? Date()
        }
        InvoiceStatusEngine.refresh(invoice)
        invoice.updatedAt = Date()

        AuditService.record(
            .paymentAdded,
            companyID: invoice.companyID,
            user: user,
            entityType: "Payment",
            entityID: payment.id,
            entityLabel: invoice.number,
            metadata: "\(Formatters.money(amount, currency: invoice.currency)) · \(method.label)",
            context: context
        )
        NotificationService.shared.post(
            title: "Paiement enregistré",
            body: "\(Formatters.money(amount, currency: invoice.currency)) de \(invoice.clientLabel)",
            symbol: "eurosign.circle.fill",
            category: .paymentReceived,
            companyID: invoice.companyID,
            relatedEntityID: invoice.id,
            context: context
        )
        try? context.save()
        AnalyticsService.shared.track(.paymentRecorded)
        return payment
    }

    static func removePayment(_ payment: Payment, user: UserAccount?, context: ModelContext) {
        let invoice = payment.invoice
        let label = invoice?.number ?? ""
        let amount = payment.amount
        let companyID = payment.companyID
        context.delete(payment)
        if let invoice {
            invoice.payments?.removeAll { $0.id == payment.id }
            InvoiceStatusEngine.refresh(invoice)
        }
        AuditService.record(.paymentRemoved, companyID: companyID, user: user, entityType: "Payment", entityID: payment.id, entityLabel: label, metadata: Formatters.money(amount), context: context)
        try? context.save()
    }

    // MARK: - Reminders

    @discardableResult
    static func createReminder(for invoice: Invoice, level: ReminderLevel, company: Company, user: UserAccount?, context: ModelContext) -> Reminder {
        let renderContext = ReminderTemplates.context(invoice: invoice, company: company, senderName: user?.displayName ?? company.displayName)
        let reminder = Reminder(
            companyID: invoice.companyID,
            level: level,
            recipientEmail: invoice.customer?.email ?? "",
            subject: ReminderTemplates.defaultSubject(level: level, invoiceNumber: invoice.number),
            body: ReminderTemplates.render(ReminderTemplates.defaultBody(level: level), context: renderContext)
        )
        reminder.invoice = invoice
        context.insert(reminder)
        AuditService.record(.reminderCreated, companyID: invoice.companyID, user: user, entityType: "Reminder", entityID: reminder.id, entityLabel: invoice.number, metadata: level.label, context: context)
        try? context.save()
        return reminder
    }

    /// Marks a reminder as sent. The actual delivery happens through the mail
    /// composer (V1) or a server-side mailer once configured.
    static func markReminderSent(_ reminder: Reminder, user: UserAccount?, context: ModelContext) {
        reminder.status = .sent
        reminder.sentAt = Date()
        reminder.invoice?.lastReminderAt = Date()
        AuditService.record(.reminderSent, companyID: reminder.companyID, user: user, entityType: "Reminder", entityID: reminder.id, entityLabel: reminder.invoice?.number ?? "", metadata: reminder.level.label, context: context)
        try? context.save()
        AnalyticsService.shared.track(.reminderSent)
    }
}
