import Foundation

/// Product analytics events. Deliberately free of financial amounts, customer
/// names and any other sensitive value — only the fact that an action happened.
nonisolated enum AnalyticsEvent: String, Sendable {
    case signupCompleted = "signup_completed"
    case companyCreated = "company_created"
    case customerCreated = "customer_created"
    case quoteCreated = "quote_created"
    case quoteSent = "quote_sent"
    case quoteConverted = "quote_converted"
    case invoiceCreated = "invoice_created"
    case invoiceSent = "invoice_sent"
    case paymentRecorded = "payment_recorded"
    case bankConnected = "bank_connected"
    case transactionMatched = "transaction_matched"
    case reminderSent = "reminder_sent"
    case accountantInvited = "accountant_invited"
    case aiQuerySent = "ai_query_sent"
    case pdfExported = "pdf_exported"
    case accountingExported = "accounting_exported"
}

nonisolated struct AnalyticsRecord: Sendable, Identifiable {
    let id = UUID()
    let event: AnalyticsEvent
    let properties: [String: String]
    let timestamp: Date
}

/// Buffers events locally. `sink` can be pointed at a real destination later
/// without changing any call site.
nonisolated final class AnalyticsService: @unchecked Sendable {
    static let shared = AnalyticsService()

    private let queue = DispatchQueue(label: "app.rork.pilote.analytics")
    private var buffer: [AnalyticsRecord] = []

    private init() {}

    /// Only non-identifying, non-financial properties should be passed.
    func track(_ event: AnalyticsEvent, properties: [String: String] = [:]) {
        let record = AnalyticsRecord(event: event, properties: properties, timestamp: Date())
        queue.async { [weak self] in
            guard let self else { return }
            self.buffer.append(record)
            if self.buffer.count > 500 { self.buffer.removeFirst(self.buffer.count - 500) }
        }
        #if DEBUG
        print("[Analytics] \(event.rawValue) \(properties)")
        #endif
    }

    func recentEvents(limit: Int = 50) -> [AnalyticsRecord] {
        queue.sync { Array(buffer.suffix(limit).reversed()) }
    }
}
