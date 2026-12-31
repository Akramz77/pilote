import Foundation
import SwiftData

@Model
final class Payment {
    var id: UUID = UUID()
    var companyID: UUID = UUID()
    var amount: Decimal = 0
    var date: Date = Date()
    var methodRaw: String = PaymentMethod.transfer.rawValue
    var reference: String = ""
    var note: String = ""
    /// Populated when the payment originates from a reconciled bank transaction (V2).
    var bankTransactionID: UUID?
    var createdAt: Date = Date()

    var invoice: Invoice?

    var method: PaymentMethod {
        get { PaymentMethod(rawValue: methodRaw) ?? .transfer }
        set { methodRaw = newValue.rawValue }
    }

    var isAutomatic: Bool { bankTransactionID != nil }

    init(companyID: UUID, amount: Decimal, date: Date = Date(), method: PaymentMethod = .transfer, reference: String = "", note: String = "", bankTransactionID: UUID? = nil) {
        self.id = UUID()
        self.companyID = companyID
        self.amount = amount
        self.date = date
        self.methodRaw = method.rawValue
        self.reference = reference
        self.note = note
        self.bankTransactionID = bankTransactionID
        self.createdAt = Date()
    }
}

@Model
final class Reminder {
    var id: UUID = UUID()
    var companyID: UUID = UUID()
    var levelRaw: String = ReminderLevel.friendly.rawValue
    var statusRaw: String = ReminderStatus.draft.rawValue
    var recipientEmail: String = ""
    var subject: String = ""
    var body: String = ""
    var createdAt: Date = Date()
    var sentAt: Date?
    var failureReason: String?

    var invoice: Invoice?

    var level: ReminderLevel {
        get { ReminderLevel(rawValue: levelRaw) ?? .friendly }
        set { levelRaw = newValue.rawValue }
    }

    var status: ReminderStatus {
        get { ReminderStatus(rawValue: statusRaw) ?? .draft }
        set { statusRaw = newValue.rawValue }
    }

    init(companyID: UUID, level: ReminderLevel, recipientEmail: String, subject: String, body: String) {
        self.id = UUID()
        self.companyID = companyID
        self.levelRaw = level.rawValue
        self.recipientEmail = recipientEmail
        self.subject = subject
        self.body = body
        self.createdAt = Date()
    }
}
