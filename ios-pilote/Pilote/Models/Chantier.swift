import Foundation
import SwiftData

// MARK: - Chantier enums

nonisolated enum ChantierStatus: String, Codable, CaseIterable, Identifiable, Sendable {
    case preparation
    case inProgress
    case paused
    case done

    nonisolated var id: String { rawValue }

    nonisolated var label: String {
        switch self {
        case .preparation: "En préparation"
        case .inProgress: "En cours"
        case .paused: "En pause"
        case .done: "Terminé"
        }
    }

    nonisolated var tone: StatusTone {
        switch self {
        case .preparation: .info
        case .inProgress: .positive
        case .paused: .warning
        case .done: .neutral
        }
    }

    nonisolated var symbol: String {
        switch self {
        case .preparation: "hammer"
        case .inProgress: "hammer.fill"
        case .paused: "pause.circle"
        case .done: "checkmark.seal"
        }
    }
}

nonisolated enum LotStatus: String, Codable, CaseIterable, Sendable {
    case upcoming
    case inProgress
    case done

    nonisolated var label: String {
        switch self {
        case .upcoming: "À venir"
        case .inProgress: "En cours"
        case .done: "Terminé"
        }
    }

    nonisolated var tone: StatusTone {
        switch self {
        case .upcoming: .neutral
        case .inProgress: .info
        case .done: .positive
        }
    }
}

/// Qualifies what the photo analysis flags. Always advisory: the user decides.
nonisolated enum AIRiskLevel: String, Codable, Sendable {
    case low
    case watch
    case high

    nonisolated var label: String {
        switch self {
        case .low: "Risque faible"
        case .watch: "À surveiller"
        case .high: "Risque élevé"
        }
    }

    nonisolated var tone: StatusTone {
        switch self {
        case .low: .positive
        case .watch: .warning
        case .high: .danger
        }
    }
}

// MARK: - Chantier

@Model
final class Chantier {
    var id: UUID = UUID()
    var companyID: UUID = UUID()
    var name: String = ""
    var statusRaw: String = ChantierStatus.inProgress.rawValue

    var customer: Customer?
    var customerNameSnapshot: String = ""

    var address: String = ""
    var city: String = ""
    var budgetHT: Decimal = 0
    var notes: String = ""

    var startDate: Date = Date()
    var plannedEndDate: Date = Date()

    var createdAt: Date = Date()
    var updatedAt: Date = Date()

    @Relationship(deleteRule: .cascade, inverse: \ChantierLot.chantier)
    var lots: [ChantierLot]? = []

    @Relationship(deleteRule: .cascade, inverse: \ChantierPhoto.chantier)
    var photos: [ChantierPhoto]? = []

    var status: ChantierStatus {
        get { ChantierStatus(rawValue: statusRaw) ?? .inProgress }
        set { statusRaw = newValue.rawValue; updatedAt = Date() }
    }

    var sortedLots: [ChantierLot] {
        (lots ?? []).sorted { $0.position < $1.position }
    }

    /// Mean completion across declared lots. Zero when no lots exist yet.
    var globalProgress: Int {
        let lotList = sortedLots
        guard !lotList.isEmpty else { return 0 }
        return lotList.map(\.progressPercent).reduce(0, +) / lotList.count
    }

    /// Whole days between today and the planned end. Negative = late.
    var daysUntilPlannedEnd: Int {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let target = calendar.startOfDay(for: plannedEndDate)
        return calendar.dateComponents([.day], from: today, to: target).day ?? 0
    }

    var scheduleLabel: String {
        let days = daysUntilPlannedEnd
        if status == .done { return "Chantier réceptionné" }
        if days < 0 { return "Retard de \(Formatters.plural(-days, "jour", "jours"))" }
        if days == 0 { return "Fin prévue aujourd'hui" }
        return "J − \(days)"
    }

    var placeLabel: String {
        [address, city].filter { !$0.isEmpty }.joined(separator: ", ")
    }

    var clientLabel: String {
        customer?.displayName ?? (customerNameSnapshot.isEmpty ? "Client non défini" : customerNameSnapshot)
    }

    init(companyID: UUID, name: String, customer: Customer?, startDate: Date = Date(), plannedEndDate: Date) {
        self.id = UUID()
        self.companyID = companyID
        self.name = name
        self.customer = customer
        self.customerNameSnapshot = customer?.displayName ?? ""
        self.startDate = startDate
        self.plannedEndDate = plannedEndDate
        self.createdAt = Date()
        self.updatedAt = Date()
        self.lots = []
        self.photos = []
    }
}

// MARK: - Lot

@Model
final class ChantierLot {
    var id: UUID = UUID()
    var position: Int = 0
    var name: String = ""
    var progressPercent: Int = 0
    var statusRaw: String = LotStatus.upcoming.rawValue
    var chantier: Chantier?

    var status: LotStatus {
        get { LotStatus(rawValue: statusRaw) ?? .upcoming }
        set { statusRaw = newValue.rawValue }
    }

    init(position: Int, name: String) {
        self.id = UUID()
        self.position = position
        self.name = name
    }
}

// MARK: - Photo journal with AI analysis

@Model
final class ChantierPhoto {
    var id: UUID = UUID()
    var imageData: Data = Data()
    var caption: String = ""
    var takenAt: Date = Date()

    /// Filled by on-device user or by AI analysis; always advisory.
    var aiProgressPercent: Int?
    var aiRiskRaw: String?
    var aiWatchPointsText: String = ""
    var aiNextStep: String = ""
    var analyzedAt: Date?

    var chantier: Chantier?

    var risk: AIRiskLevel? {
        aiRiskRaw.flatMap(AIRiskLevel.init(rawValue:))
    }

    var watchPoints: [String] {
        aiWatchPointsText.split(separator: "\n").map(String.init).filter { !$0.isEmpty }
    }

    init(imageData: Data, caption: String) {
        self.id = UUID()
        self.imageData = imageData
        self.caption = caption
        self.takenAt = Date()
    }
}
