import Foundation
import SwiftData

/// Business operations on chantiers, lots, photos and their link to documents.
/// Every mutation keeps the audit trail and touch dates consistent.
@MainActor
enum ChantierService {

    // MARK: - Creation

    static func makeChantier(
        company: Company,
        name: String,
        customer: Customer?,
        startDate: Date,
        plannedEndDate: Date,
        budgetHT: Decimal,
        lotNames: [String],
        context: ModelContext
    ) -> Chantier {
        let chantier = Chantier(
            companyID: company.id,
            name: name,
            customer: customer,
            startDate: startDate,
            plannedEndDate: plannedEndDate
        )
        chantier.budgetHT = budgetHT
        chantier.lots = []
        chantier.photos = []
        context.insert(chantier)
        for (index, lotName) in lotNames.enumerated() where !lotName.isEmpty {
            chantier.lots?.append(ChantierLot(position: index, name: lotName))
        }
        return chantier
    }

    // MARK: - Lots

    static func addLot(named name: String, to chantier: Chantier) {
        let position = chantier.sortedLots.map(\.position).max().map { $0 + 1 } ?? 0
        chantier.lots?.append(ChantierLot(position: position, name: name))
        chantier.updatedAt = Date()
    }

    static func setProgress(_ percent: Int, for lot: ChantierLot) {
        let clamped = max(0, min(100, percent))
        lot.progressPercent = clamped
        lot.status = clamped >= 100 ? .done : (clamped > 0 ? .inProgress : .upcoming)
        lot.chantier?.updatedAt = Date()
    }

    // MARK: - Photos

    static func registerPhoto(_ photo: ChantierPhoto, in chantier: Chantier) {
        photo.chantier = chantier
        chantier.photos?.append(photo)
        chantier.updatedAt = Date()
    }

    /// Applies an AI analysis result to a photo. Values are advisory only and
    /// never overwrite user-declared lot progress automatically.
    static func apply(_ analysis: SitePhotoAnalysis, to photo: ChantierPhoto) {
        photo.aiProgressPercent = analysis.estimatedProgress
        photo.aiRiskRaw = analysis.riskLevel.rawValue
        photo.aiWatchPointsText = analysis.watchPoints.joined(separator: "\n")
        photo.aiNextStep = analysis.nextStep
        photo.analyzedAt = Date()
    }

    // MARK: - Document linking

    static func link(invoice: Invoice, to chantier: Chantier) {
        invoice.chantierID = chantier.id
        invoice.updatedAt = Date()
    }

    static func link(quote: Quote, to chantier: Chantier) {
        quote.chantierID = chantier.id
        quote.updatedAt = Date()
    }
}
