import Foundation
import SwiftData

/// V3 — accounting classification. Categories are seeded per company so a user
/// can rename or extend them without affecting other tenants.
@Model
final class AccountingCategory {
    var id: UUID = UUID()
    var companyID: UUID = UUID()
    var name: String = ""
    var parentName: String = ""
    var isIncome: Bool = false
    var systemKey: String = ""
    var keywordsRaw: String = ""
    var createdAt: Date = Date()

    var keywords: [String] {
        get { keywordsRaw.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces).lowercased() } }
        set { keywordsRaw = newValue.joined(separator: ",") }
    }

    init(companyID: UUID, name: String, parentName: String, isIncome: Bool = false, systemKey: String = "", keywords: [String] = []) {
        self.id = UUID()
        self.companyID = companyID
        self.name = name
        self.parentName = parentName
        self.isIncome = isIncome
        self.systemKey = systemKey
        self.keywordsRaw = keywords.joined(separator: ",")
        self.createdAt = Date()
    }
}

/// Records a user correction so future suggestions improve.
@Model
final class CategorizationRule {
    var id: UUID = UUID()
    var companyID: UUID = UUID()
    var matchToken: String = ""
    var categoryID: UUID = UUID()
    var hitCount: Int = 1
    var createdAt: Date = Date()
    var updatedAt: Date = Date()

    init(companyID: UUID, matchToken: String, categoryID: UUID) {
        self.id = UUID()
        self.companyID = companyID
        self.matchToken = matchToken.lowercased()
        self.categoryID = categoryID
        self.createdAt = Date()
        self.updatedAt = Date()
    }
}

/// User-configured administrative deadline. The app never invents official dates.
@Model
final class TaxDeadline {
    var id: UUID = UUID()
    var companyID: UUID = UUID()
    var kindRaw: String = DeadlineKind.vat.rawValue
    var title: String = ""
    var dueDate: Date = Date()
    var noteText: String = ""
    var confidenceRaw: String = InformationConfidence.userDefined.rawValue
    var reminderDaysBefore: Int = 7
    var isDone: Bool = false
    var createdAt: Date = Date()

    var kind: DeadlineKind {
        get { DeadlineKind(rawValue: kindRaw) ?? .other }
        set { kindRaw = newValue.rawValue }
    }

    var confidence: InformationConfidence {
        get { InformationConfidence(rawValue: confidenceRaw) ?? .userDefined }
        set { confidenceRaw = newValue.rawValue }
    }

    init(companyID: UUID, kind: DeadlineKind, title: String, dueDate: Date, confidence: InformationConfidence = .userDefined, reminderDaysBefore: Int = 7, noteText: String = "") {
        self.id = UUID()
        self.companyID = companyID
        self.kindRaw = kind.rawValue
        self.title = title
        self.dueDate = dueDate
        self.confidenceRaw = confidence.rawValue
        self.reminderDaysBefore = reminderDaysBefore
        self.noteText = noteText
        self.createdAt = Date()
    }
}

/// In-app notification feed; mirrors the push payloads that a server would send.
@Model
final class AppNotification {
    var id: UUID = UUID()
    var companyID: UUID = UUID()
    var title: String = ""
    var bodyText: String = ""
    var symbol: String = "bell"
    var categoryKey: String = ""
    var relatedEntityID: UUID?
    var createdAt: Date = Date()
    var readAt: Date?

    var isRead: Bool { readAt != nil }

    init(companyID: UUID, title: String, bodyText: String, symbol: String, categoryKey: String, relatedEntityID: UUID? = nil) {
        self.id = UUID()
        self.companyID = companyID
        self.title = title
        self.bodyText = bodyText
        self.symbol = symbol
        self.categoryKey = categoryKey
        self.relatedEntityID = relatedEntityID
        self.createdAt = Date()
    }
}

// MARK: - AI assistant

@Model
final class AIConversation {
    var id: UUID = UUID()
    var companyID: UUID = UUID()
    var title: String = "Nouvelle conversation"
    var createdAt: Date = Date()
    var updatedAt: Date = Date()

    @Relationship(deleteRule: .cascade, inverse: \AIMessage.conversation)
    var messages: [AIMessage]? = []

    var sortedMessages: [AIMessage] {
        (messages ?? []).sorted { $0.createdAt < $1.createdAt }
    }

    init(companyID: UUID, title: String = "Nouvelle conversation") {
        self.id = UUID()
        self.companyID = companyID
        self.title = title
        self.createdAt = Date()
        self.updatedAt = Date()
        self.messages = []
    }
}

@Model
final class AIMessage {
    var id: UUID = UUID()
    var roleRaw: String = "assistant"
    var text: String = ""
    /// JSON payload describing metric cards, chart series or a pending action.
    var payload: String = ""
    var createdAt: Date = Date()
    var conversation: AIConversation?

    var role: AIRole {
        get { AIRole(rawValue: roleRaw) ?? .assistant }
        set { roleRaw = newValue.rawValue }
    }

    init(role: AIRole, text: String, payload: String = "") {
        self.id = UUID()
        self.roleRaw = role.rawValue
        self.text = text
        self.payload = payload
        self.createdAt = Date()
    }
}

nonisolated enum AIRole: String, Codable, Sendable {
    case user
    case assistant
}
