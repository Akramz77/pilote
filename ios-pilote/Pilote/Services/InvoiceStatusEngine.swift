import Foundation
import SwiftData

/// Single source of truth for invoice state transitions.
/// Status is always derived from real data (payments + due date), never set ad hoc.
nonisolated enum InvoiceStatusEngine {
    /// Recomputes the status of one invoice. Returns true when it changed.
    @discardableResult
    static func refresh(_ invoice: Invoice) -> Bool {
        let previous = invoice.status
        guard previous != .cancelled, previous != .draft else { return false }

        let total = invoice.totals.totalTTC
        let paid = invoice.paidAmount
        let isOverdue = invoice.dueDate < Calendar.current.startOfDay(for: Date())

        let next: InvoiceStatus
        if total > 0, paid >= total {
            next = .paid
        } else if paid > 0 {
            next = isOverdue ? .overdue : .partiallyPaid
        } else {
            next = isOverdue ? .overdue : .sent
        }

        if next != previous {
            invoice.status = next
            invoice.paidAt = next == .paid ? (invoice.paidAt ?? Date()) : nil
            invoice.updatedAt = Date()
            return true
        }
        return false
    }

    /// Sweeps every invoice of a company. Called on launch and on foreground.
    static func refreshAll(companyID: UUID, context: ModelContext) {
        let descriptor = FetchDescriptor<Invoice>(predicate: #Predicate { $0.companyID == companyID })
        guard let invoices = try? context.fetch(descriptor) else { return }
        var changed = false
        for invoice in invoices where refresh(invoice) { changed = true }
        if changed { try? context.save() }
    }

    /// Human-readable explanation of where an invoice stands.
    static func summary(for invoice: Invoice) -> String {
        switch invoice.status {
        case .draft: "Brouillon — non envoyée"
        case .sent: "Envoyée · échéance le \(Formatters.dayMonthYear(invoice.dueDate))"
        case .partiallyPaid: "Payée partiellement · reste \(Formatters.money(invoice.remainingAmount, currency: invoice.currency))"
        case .paid: "Réglée intégralement"
        case .overdue: "En retard depuis \(Formatters.plural(max(invoice.daysOverdue, 0), "jour", "jours"))"
        case .cancelled: "Annulée"
        }
    }
}

/// Keeps quote statuses honest (expiry) without ever touching converted quotes.
nonisolated enum QuoteStatusEngine {
    @discardableResult
    static func refresh(_ quote: Quote) -> Bool {
        guard quote.status == .sent else { return false }
        if quote.expiryDate < Calendar.current.startOfDay(for: Date()) {
            quote.status = .expired
            quote.updatedAt = Date()
            return true
        }
        return false
    }

    static func refreshAll(companyID: UUID, context: ModelContext) {
        let descriptor = FetchDescriptor<Quote>(predicate: #Predicate { $0.companyID == companyID })
        guard let quotes = try? context.fetch(descriptor) else { return }
        var changed = false
        for quote in quotes where refresh(quote) { changed = true }
        if changed { try? context.save() }
    }
}
