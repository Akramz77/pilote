import Foundation
import SwiftData

// MARK: - Stock enums

nonisolated enum StockHealth: String, Codable, Sendable {
    case ok
    case low
    case critical

    nonisolated var label: String {
        switch self {
        case .ok: "OK"
        case .low: "Faible"
        case .critical: "Critique"
        }
    }

    nonisolated var tone: StatusTone {
        switch self {
        case .ok: .positive
        case .low: .warning
        case .critical: .danger
        }
    }
}

nonisolated enum StockMovementReason: String, Codable, CaseIterable, Identifiable, Sendable {
    case delivery
    case consumption
    case chantier
    case adjustment

    nonisolated var id: String { rawValue }

    nonisolated var label: String {
        switch self {
        case .delivery: "Réception fournisseur"
        case .consumption: "Consommation interne"
        case .chantier: "Sortie vers chantier"
        case .adjustment: "Ajustement d'inventaire"
        }
    }

    nonisolated var isIncome: Bool { self == .delivery }
}

nonisolated enum StockRequestStatus: String, Codable, CaseIterable, Identifiable, Sendable {
    case pending
    case approved
    case rejected
    case delivered

    nonisolated var id: String { rawValue }

    nonisolated var label: String {
        switch self {
        case .pending: "En attente"
        case .approved: "Validée"
        case .rejected: "Refusée"
        case .delivered: "Livrée"
        }
    }

    nonisolated var tone: StatusTone {
        switch self {
        case .pending: .warning
        case .approved: .info
        case .rejected: .danger
        case .delivered: .positive
        }
    }

    /// The four-step validation ladder shown in the workflow card.
    nonisolated var stepIndex: Int {
        switch self {
        case .pending: 1
        case .approved: 2
        case .delivered: 3
        case .rejected: 1
        }
    }
}

// MARK: - Stock item

@Model
final class StockItem {
    var id: UUID = UUID()
    var companyID: UUID = UUID()
    var name: String = ""
    var unit: String = "u"
    var quantity: Decimal = 0
    /// Reorder threshold: at or below it the item turns "Faible", at half "Critique".
    var thresholdQuantity: Decimal = 0
    var unitPriceHT: Decimal = 0
    var notes: String = ""

    var createdAt: Date = Date()
    var updatedAt: Date = Date()

    @Relationship(deleteRule: .cascade, inverse: \StockMovement.item)
    var movements: [StockMovement]? = []

    var health: StockHealth {
        if quantity <= thresholdQuantity / 2 { return .critical }
        if quantity <= thresholdQuantity { return .low }
        return .ok
    }

    var sortedMovements: [StockMovement] {
        (movements ?? []).sorted { $0.date > $1.date }
    }

    init(companyID: UUID, name: String, unit: String, quantity: Decimal, thresholdQuantity: Decimal, unitPriceHT: Decimal) {
        self.id = UUID()
        self.companyID = companyID
        self.name = name
        self.unit = unit
        self.quantity = quantity
        self.thresholdQuantity = thresholdQuantity
        self.unitPriceHT = unitPriceHT
    }
}

@Model
final class StockMovement {
    var id: UUID = UUID()
    /// Signed: positive adds to stock, negative removes.
    var amount: Decimal = 0
    var reasonRaw: String = StockMovementReason.adjustment.rawValue
    var note: String = ""
    var date: Date = Date()
    var item: StockItem?

    var reason: StockMovementReason {
        get { StockMovementReason(rawValue: reasonRaw) ?? .adjustment }
        set { reasonRaw = newValue.rawValue }
    }

    init(amount: Decimal, reason: StockMovementReason, note: String = "", date: Date = Date()) {
        self.id = UUID()
        self.amount = amount
        self.reason = reason
        self.note = note
        self.date = date
    }
}

// MARK: - Material request (workflow)

@Model
final class StockRequest {
    var id: UUID = UUID()
    var companyID: UUID = UUID()
    var title: String = ""
    /// Free lines, one per row: "2 sacs de ciment", "10 plaques de plâtre"…
    var itemsText: String = ""
    var note: String = ""
    var statusRaw: String = StockRequestStatus.pending.rawValue
    var expectedDate: Date = Date()
    var createdAt: Date = Date()
    var decidedAt: Date?
    var chantierID: UUID?

    var status: StockRequestStatus {
        get { StockRequestStatus(rawValue: statusRaw) ?? .pending }
        set {
            statusRaw = newValue.rawValue
            if newValue == .approved || newValue == .rejected || newValue == .delivered { decidedAt = Date() }
        }
    }

    var lines: [String] {
        itemsText.split(separator: "\n").map(String.init).filter { !$0.isEmpty }
    }

    init(companyID: UUID, title: String, itemsText: String, expectedDate: Date) {
        self.id = UUID()
        self.companyID = companyID
        self.title = title
        self.itemsText = itemsText
        self.expectedDate = expectedDate
        self.createdAt = Date()
    }
}
