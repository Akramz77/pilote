import Foundation
import SwiftData

@Model
final class Invoice {
    var id: UUID = UUID()
    var companyID: UUID = UUID()
    /// Unique per company. Enforced by `NumberingService` and a unique index.
    @Attribute(.unique) var number: String = ""
    var statusRaw: String = InvoiceStatus.draft.rawValue

    var customer: Customer?
    var customerNameSnapshot: String = ""

    var issueDate: Date = Date()
    var dueDate: Date = Date()
    var currency: String = "EUR"

    var notes: String = ""
    var paymentTermsText: String = ""
    var footerText: String = ""
    var templateRaw: String = DocumentTemplate.premium.rawValue

    /// Traceability back to the originating quote; never cleared.
    var sourceQuoteID: UUID?

    /// Optional link to the chantier this invoice belongs to.
    var chantierID: UUID?

    var createdAt: Date = Date()
    var updatedAt: Date = Date()
    var sentAt: Date?
    var paidAt: Date?
    var cancelledAt: Date?
    var lastReminderAt: Date?

    @Relationship(deleteRule: .cascade, inverse: \InvoiceItem.invoice)
    var items: [InvoiceItem]? = []

    @Relationship(deleteRule: .cascade, inverse: \Payment.invoice)
    var payments: [Payment]? = []

    @Relationship(deleteRule: .cascade, inverse: \Reminder.invoice)
    var reminders: [Reminder]? = []

    var status: InvoiceStatus {
        get { InvoiceStatus(rawValue: statusRaw) ?? .draft }
        set { statusRaw = newValue.rawValue }
    }

    var template: DocumentTemplate {
        get { DocumentTemplate(rawValue: templateRaw) ?? .premium }
        set { templateRaw = newValue.rawValue }
    }

    var sortedItems: [InvoiceItem] {
        (items ?? []).sorted { $0.position < $1.position }
    }

    var sortedPayments: [Payment] {
        (payments ?? []).sorted { $0.date > $1.date }
    }

    var sortedReminders: [Reminder] {
        (reminders ?? []).sorted { $0.createdAt > $1.createdAt }
    }

    var totals: DocumentTotals {
        DocumentTotals.aggregate(sortedItems.map(\.math))
    }

    var paidAmount: Decimal {
        (payments ?? []).reduce(Decimal(0)) { $0 + $1.amount }
    }

    var remainingAmount: Decimal {
        max(0, totals.totalTTC - paidAmount)
    }

    var clientLabel: String {
        customer?.displayName ?? (customerNameSnapshot.isEmpty ? "Client non défini" : customerNameSnapshot)
    }

    /// Days past the due date. Negative means it is not due yet.
    var daysOverdue: Int {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: dueDate)
        let today = calendar.startOfDay(for: Date())
        return calendar.dateComponents([.day], from: start, to: today).day ?? 0
    }

    /// Amount still expected from the customer, excluding cancelled documents.
    var outstandingAmount: Decimal {
        guard status != .cancelled, status != .draft else { return 0 }
        return remainingAmount
    }

    init(companyID: UUID, number: String, customer: Customer?, issueDate: Date = Date(), dueDate: Date, currency: String = "EUR") {
        self.id = UUID()
        self.companyID = companyID
        self.number = number
        self.customer = customer
        self.customerNameSnapshot = customer?.displayName ?? ""
        self.issueDate = issueDate
        self.dueDate = dueDate
        self.currency = currency
        self.createdAt = Date()
        self.updatedAt = Date()
        self.items = []
        self.payments = []
        self.reminders = []
    }
}

@Model
final class InvoiceItem {
    var id: UUID = UUID()
    var position: Int = 0
    var itemDescription: String = ""
    var quantity: Decimal = 1
    var unit: String = "unité"
    var unitPriceHT: Decimal = 0
    var vatRate: Decimal = 20
    var discountPercent: Decimal = 0
    var invoice: Invoice?

    var math: LineMath {
        LineMath(quantity: quantity, unitPriceHT: unitPriceHT, vatRate: vatRate, discountPercent: discountPercent)
    }

    init(position: Int, itemDescription: String = "", quantity: Decimal = 1, unit: String = "unité", unitPriceHT: Decimal = 0, vatRate: Decimal = 20, discountPercent: Decimal = 0) {
        self.id = UUID()
        self.position = position
        self.itemDescription = itemDescription
        self.quantity = quantity
        self.unit = unit
        self.unitPriceHT = unitPriceHT
        self.vatRate = vatRate
        self.discountPercent = discountPercent
    }
}
