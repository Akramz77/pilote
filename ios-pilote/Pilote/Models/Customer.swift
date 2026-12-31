import Foundation
import SwiftData

@Model
final class Customer {
    var id: UUID = UUID()
    var companyID: UUID = UUID()
    var kindRaw: String = CustomerKind.business.rawValue

    var name: String = ""
    var companyName: String = ""
    var email: String = ""
    var phone: String = ""
    var addressLine: String = ""
    var postalCode: String = ""
    var city: String = ""
    var country: String = "France"
    var siren: String = ""
    var siret: String = ""
    var vatNumber: String = ""
    var ibanMasked: String = ""
    var notes: String = ""
    var isArchived: Bool = false
    var createdAt: Date = Date()

    var kind: CustomerKind {
        get { CustomerKind(rawValue: kindRaw) ?? .business }
        set { kindRaw = newValue.rawValue }
    }

    /// Primary label used everywhere in the UI.
    var displayName: String {
        if kind == .business {
            return companyName.isEmpty ? name : companyName
        }
        return name.isEmpty ? companyName : name
    }

    var secondaryLine: String {
        if kind == .business, !name.isEmpty, !companyName.isEmpty { return name }
        return email
    }

    var fullAddress: String {
        [addressLine, [postalCode, city].filter { !$0.isEmpty }.joined(separator: " "), country]
            .filter { !$0.isEmpty }
            .joined(separator: "\n")
    }

    var initials: String {
        let source = displayName.split(separator: " ").prefix(2)
        let letters = source.compactMap { $0.first }.map(String.init)
        return letters.joined().uppercased()
    }

    init(companyID: UUID, name: String = "", companyName: String = "", kind: CustomerKind = .business) {
        self.id = UUID()
        self.companyID = companyID
        self.name = name
        self.companyName = companyName
        self.kindRaw = kind.rawValue
        self.createdAt = Date()
    }
}

/// Reusable catalogue entry inserted into quotes and invoices in one tap.
@Model
final class Product {
    var id: UUID = UUID()
    var companyID: UUID = UUID()
    var name: String = ""
    var details: String = ""
    var unit: String = "unité"
    var unitPriceHT: Decimal = 0
    var vatRate: Decimal = 20
    var createdAt: Date = Date()

    init(companyID: UUID, name: String, unitPriceHT: Decimal, unit: String = "unité", vatRate: Decimal = 20, details: String = "") {
        self.id = UUID()
        self.companyID = companyID
        self.name = name
        self.unitPriceHT = unitPriceHT
        self.unit = unit
        self.vatRate = vatRate
        self.details = details
        self.createdAt = Date()
    }
}
