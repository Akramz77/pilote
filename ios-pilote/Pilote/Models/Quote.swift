import Foundation
import SwiftData

@Model
final class Quote {
    var id: UUID = UUID()
    var companyID: UUID = UUID()
    var number: String = ""
    var statusRaw: String = QuoteStatus.draft.rawValue

    var customer: Customer?
    var customerNameSnapshot: String = ""

    var issueDate: Date = Date()
    var expiryDate: Date = Date()
    var currency: String = "EUR"

    var notes: String = ""
    var paymentTermsText: String = ""
    var footerText: String = ""
    var templateRaw: String = DocumentTemplate.premium.rawValue

    /// Set once the quote has produced an invoice; the quote itself is kept forever.
    var convertedInvoiceID: UUID?

    /// Optional link to the chantier this quote belongs to.
    var chantierID: UUID?

    var createdAt: Date = Date()
    var updatedAt: Date = Date()
    var sentAt: Date?
    var decidedAt: Date?

    @Relationship(deleteRule: .cascade, inverse: \QuoteItem.quote)
    var items: [QuoteItem]? = []

    var status: QuoteStatus {
        get { QuoteStatus(rawValue: statusRaw) ?? .draft }
        set { statusRaw = newValue.rawValue }
    }

    var template: DocumentTemplate {
        get { DocumentTemplate(rawValue: templateRaw) ?? .premium }
        set { templateRaw = newValue.rawValue }
    }

    var sortedItems: [QuoteItem] {
        (items ?? []).sorted { $0.position < $1.position }
    }

    var totals: DocumentTotals {
        DocumentTotals.aggregate(sortedItems.map(\.math))
    }

    var clientLabel: String {
        customer?.displayName ?? (customerNameSnapshot.isEmpty ? "Client non défini" : customerNameSnapshot)
    }

    var isExpired: Bool {
        (status == .sent || status == .draft) && expiryDate < Calendar.current.startOfDay(for: Date())
    }

    init(companyID: UUID, number: String, customer: Customer?, issueDate: Date = Date(), expiryDate: Date, currency: String = "EUR") {
        self.id = UUID()
        self.companyID = companyID
        self.number = number
        self.customer = customer
        self.customerNameSnapshot = customer?.displayName ?? ""
        self.issueDate = issueDate
        self.expiryDate = expiryDate
        self.currency = currency
        self.createdAt = Date()
        self.updatedAt = Date()
        self.items = []
    }
}

@Model
final class QuoteItem {
    var id: UUID = UUID()
    var position: Int = 0
    var itemDescription: String = ""
    var quantity: Decimal = 1
    var unit: String = "unité"
    var unitPriceHT: Decimal = 0
    var vatRate: Decimal = 20
    var discountPercent: Decimal = 0
    var quote: Quote?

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
