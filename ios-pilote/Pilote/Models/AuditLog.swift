import Foundation
import SwiftData

nonisolated enum AuditAction: String, Codable, Sendable {
    case companyCreated
    case companyUpdated
    case customerCreated
    case customerUpdated
    case customerDeleted
    case productCreated
    case quoteCreated
    case quoteUpdated
    case quoteSent
    case quoteStatusChanged
    case quoteConverted
    case invoiceCreated
    case invoiceUpdated
    case invoiceSent
    case invoiceCancelled
    case invoiceStatusChanged
    case paymentAdded
    case paymentRemoved
    case reminderCreated
    case reminderSent
    case bankConnectionAdded
    case bankTransactionMatched
    case transactionCategorized
    case memberInvited
    case exportGenerated
    case demoDataLoaded
    case demoDataCleared

    nonisolated var label: String {
        switch self {
        case .companyCreated: "Entreprise créée"
        case .companyUpdated: "Entreprise modifiée"
        case .customerCreated: "Client créé"
        case .customerUpdated: "Client modifié"
        case .customerDeleted: "Client supprimé"
        case .productCreated: "Prestation créée"
        case .quoteCreated: "Devis créé"
        case .quoteUpdated: "Devis modifié"
        case .quoteSent: "Devis envoyé"
        case .quoteStatusChanged: "Statut du devis modifié"
        case .quoteConverted: "Devis transformé en facture"
        case .invoiceCreated: "Facture créée"
        case .invoiceUpdated: "Facture modifiée"
        case .invoiceSent: "Facture envoyée"
        case .invoiceCancelled: "Facture annulée"
        case .invoiceStatusChanged: "Statut de la facture modifié"
        case .paymentAdded: "Paiement enregistré"
        case .paymentRemoved: "Paiement supprimé"
        case .reminderCreated: "Relance préparée"
        case .reminderSent: "Relance envoyée"
        case .bankConnectionAdded: "Connexion bancaire ajoutée"
        case .bankTransactionMatched: "Transaction rapprochée"
        case .transactionCategorized: "Transaction catégorisée"
        case .memberInvited: "Utilisateur invité"
        case .exportGenerated: "Export généré"
        case .demoDataLoaded: "Données de démonstration chargées"
        case .demoDataCleared: "Données de démonstration effacées"
        }
    }

    nonisolated var icon: String {
        switch self {
        case .paymentAdded, .paymentRemoved: "eurosign.circle"
        case .invoiceCreated, .invoiceUpdated, .invoiceSent, .invoiceCancelled, .invoiceStatusChanged: "doc.text"
        case .quoteCreated, .quoteUpdated, .quoteSent, .quoteConverted, .quoteStatusChanged: "doc.plaintext"
        case .customerCreated, .customerUpdated, .customerDeleted, .memberInvited: "person"
        case .bankConnectionAdded, .bankTransactionMatched, .transactionCategorized: "building.columns"
        default: "clock.arrow.circlepath"
        }
    }
}

/// Append-only trail of sensitive operations.
@Model
final class AuditLog {
    var id: UUID = UUID()
    var companyID: UUID = UUID()
    var userID: UUID?
    var userLabel: String = ""
    var actionRaw: String = AuditAction.companyCreated.rawValue
    var entityType: String = ""
    var entityID: UUID?
    var entityLabel: String = ""
    var metadata: String = ""
    var timestamp: Date = Date()

    var action: AuditAction {
        AuditAction(rawValue: actionRaw) ?? .companyUpdated
    }

    init(companyID: UUID, userID: UUID?, userLabel: String, action: AuditAction, entityType: String, entityID: UUID?, entityLabel: String, metadata: String = "") {
        self.id = UUID()
        self.companyID = companyID
        self.userID = userID
        self.userLabel = userLabel
        self.actionRaw = action.rawValue
        self.entityType = entityType
        self.entityID = entityID
        self.entityLabel = entityLabel
        self.metadata = metadata
        self.timestamp = Date()
    }
}
