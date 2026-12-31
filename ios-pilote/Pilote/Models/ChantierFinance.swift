import Foundation
import SwiftData

nonisolated enum ExpenseCategory: String, Codable, CaseIterable, Identifiable, Sendable {
    case materials, rental, subcontracting, fuel, other

    nonisolated var id: String { rawValue }
    nonisolated var label: String {
        switch self {
        case .materials: "Matériaux"
        case .rental: "Location"
        case .subcontracting: "Sous-traitance"
        case .fuel: "Carburant"
        case .other: "Autre"
        }
    }
}

/// A cost attached to a chantier, typically a material receipt photographed on site.
@Model
final class ChantierExpense {
    var id: UUID = UUID()
    var companyID: UUID = UUID()
    var chantierID: UUID = UUID()
    var label: String = ""
    var amountHT: Decimal = 0
    var date: Date = Date()
    var categoryRaw: String = ExpenseCategory.materials.rawValue
    @Attribute(.externalStorage) var receiptData: Data?

    var category: ExpenseCategory {
        get { ExpenseCategory(rawValue: categoryRaw) ?? .other }
        set { categoryRaw = newValue.rawValue }
    }

    init(companyID: UUID, chantierID: UUID, label: String, amountHT: Decimal, date: Date, category: ExpenseCategory, receiptData: Data?) {
        self.id = UUID()
        self.companyID = companyID
        self.chantierID = chantierID
        self.label = label
        self.amountHT = amountHT
        self.date = date
        self.categoryRaw = category.rawValue
        self.receiptData = receiptData
    }
}

@Model
final class ChantierTimeEntry {
    var id: UUID = UUID()
    var companyID: UUID = UUID()
    var chantierID: UUID = UUID()
    var date: Date = Date()
    var hours: Double = 0
    var note: String = ""

    init(companyID: UUID, chantierID: UUID, date: Date, hours: Double, note: String) {
        self.id = UUID()
        self.companyID = companyID
        self.chantierID = chantierID
        self.date = date
        self.hours = hours
        self.note = note
    }
}

/// An extra requested by the client, signed on the artisan's phone.
@Model
final class ChantierAmendment {
    var id: UUID = UUID()
    var companyID: UUID = UUID()
    var chantierID: UUID = UUID()
    var number: String = ""
    var title: String = ""
    var details: String = ""
    var amountHT: Decimal = 0
    var vatRate: Decimal = 20
    var createdAt: Date = Date()
    var signedAt: Date?
    var signerName: String = ""
    @Attribute(.externalStorage) var signatureData: Data?

    var isSigned: Bool { signedAt != nil }
    var amountTTC: Decimal { (amountHT + amountHT * vatRate / 100).rounded(2) }

    init(companyID: UUID, chantierID: UUID, number: String, title: String, details: String, amountHT: Decimal, vatRate: Decimal) {
        self.id = UUID()
        self.companyID = companyID
        self.chantierID = chantierID
        self.number = number
        self.title = title
        self.details = details
        self.amountHT = amountHT
        self.vatRate = vatRate
        self.createdAt = Date()
    }
}
