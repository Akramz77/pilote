import SwiftUI

// MARK: - Business

nonisolated enum BusinessType: String, Codable, CaseIterable, Identifiable, Sendable {
    case microEntreprise
    case entrepriseIndividuelle
    case sasu
    case sas
    case eurl
    case sarl
    case autre

    nonisolated var id: String { rawValue }

    nonisolated var label: String {
        switch self {
        case .microEntreprise: "Micro-entreprise"
        case .entrepriseIndividuelle: "Entreprise individuelle"
        case .sasu: "SASU"
        case .sas: "SAS"
        case .eurl: "EURL"
        case .sarl: "SARL"
        case .autre: "Autre"
        }
    }
}

nonisolated enum VATMode: String, Codable, CaseIterable, Sendable {
    case charged
    case notCharged
    case undecided

    nonisolated var label: String {
        switch self {
        case .charged: "Oui, je facture la TVA"
        case .notCharged: "Non, je ne facture pas la TVA"
        case .undecided: "Je ne sais pas encore"
        }
    }
}

nonisolated enum CustomerKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case individual
    case business

    nonisolated var id: String { rawValue }

    nonisolated var label: String {
        switch self {
        case .individual: "Particulier"
        case .business: "Entreprise"
        }
    }

    nonisolated var icon: String {
        switch self {
        case .individual: "person"
        case .business: "building.2"
        }
    }
}

// MARK: - Documents

nonisolated enum QuoteStatus: String, Codable, CaseIterable, Identifiable, Sendable {
    case draft
    case sent
    case accepted
    case refused
    case expired
    case converted

    nonisolated var id: String { rawValue }

    nonisolated var label: String {
        switch self {
        case .draft: "Brouillon"
        case .sent: "Envoyé"
        case .accepted: "Accepté"
        case .refused: "Refusé"
        case .expired: "Expiré"
        case .converted: "Transformé"
        }
    }

    nonisolated var tone: StatusTone {
        switch self {
        case .draft: .neutral
        case .sent: .info
        case .accepted: .positive
        case .refused: .danger
        case .expired: .warning
        case .converted: .positive
        }
    }

    /// A converted or refused quote is final and must not be edited.
    nonisolated var isLocked: Bool {
        self == .converted || self == .refused
    }
}

nonisolated enum InvoiceStatus: String, Codable, CaseIterable, Identifiable, Sendable {
    case draft
    case sent
    case partiallyPaid
    case paid
    case overdue
    case cancelled

    nonisolated var id: String { rawValue }

    nonisolated var label: String {
        switch self {
        case .draft: "Brouillon"
        case .sent: "Envoyée"
        case .partiallyPaid: "Partiel"
        case .paid: "Payée"
        case .overdue: "En retard"
        case .cancelled: "Annulée"
        }
    }

    nonisolated var tone: StatusTone {
        switch self {
        case .draft: .neutral
        case .sent: .info
        case .partiallyPaid: .warning
        case .paid: .positive
        case .overdue: .danger
        case .cancelled: .neutral
        }
    }

    /// Finalised invoices keep their number and line items immutable.
    nonisolated var isFinalized: Bool {
        self != .draft
    }
}

nonisolated enum StatusTone: Sendable {
    case neutral, info, positive, warning, danger

    var foreground: Color {
        switch self {
        case .neutral: Theme.inkSecondary
        case .info: Theme.azure
        case .positive: Theme.emerald
        case .warning: Theme.brass
        case .danger: Theme.terracotta
        }
    }

    var background: Color {
        switch self {
        case .neutral: Theme.slateTint
        case .info: Theme.azureTint
        case .positive: Theme.emeraldTint
        case .warning: Theme.brassTint
        case .danger: Theme.terracottaTint
        }
    }
}

// MARK: - Payments

nonisolated enum PaymentMethod: String, Codable, CaseIterable, Identifiable, Sendable {
    case transfer
    case card
    case cash
    case check
    case paypal
    case other

    nonisolated var id: String { rawValue }

    nonisolated var label: String {
        switch self {
        case .transfer: "Virement"
        case .card: "Carte"
        case .cash: "Espèces"
        case .check: "Chèque"
        case .paypal: "PayPal"
        case .other: "Autre"
        }
    }

    nonisolated var icon: String {
        switch self {
        case .transfer: "arrow.left.arrow.right"
        case .card: "creditcard"
        case .cash: "banknote"
        case .check: "doc.text"
        case .paypal: "globe"
        case .other: "ellipsis.circle"
        }
    }
}

nonisolated enum ReminderLevel: String, Codable, CaseIterable, Identifiable, Sendable {
    case friendly
    case second
    case final

    nonisolated var id: String { rawValue }

    nonisolated var label: String {
        switch self {
        case .friendly: "Relance amicale"
        case .second: "Deuxième relance"
        case .final: "Relance finale"
        }
    }
}

nonisolated enum ReminderStatus: String, Codable, Sendable {
    case draft
    case queued
    case sent
    case failed

    nonisolated var label: String {
        switch self {
        case .draft: "Brouillon"
        case .queued: "En attente d'envoi"
        case .sent: "Envoyée"
        case .failed: "Échec"
        }
    }
}

// MARK: - Team

nonisolated enum MemberRole: String, Codable, CaseIterable, Identifiable, Sendable {
    case owner
    case admin
    case accountant
    case member

    nonisolated var id: String { rawValue }

    nonisolated var label: String {
        switch self {
        case .owner: "Propriétaire"
        case .admin: "Administrateur"
        case .accountant: "Comptable"
        case .member: "Collaborateur"
        }
    }

    nonisolated var canEditDocuments: Bool { self == .owner || self == .admin || self == .member }
    nonisolated var canManageBanking: Bool { self == .owner || self == .admin }
    nonisolated var canExportAccounting: Bool { true }
    nonisolated var canDeleteCompany: Bool { self == .owner }
    nonisolated var canManageSubscription: Bool { self == .owner }
}

// MARK: - Documents / PDF

nonisolated enum DocumentTemplate: String, Codable, CaseIterable, Identifiable, Sendable {
    case minimal
    case classic
    case premium

    nonisolated var id: String { rawValue }

    nonisolated var label: String {
        switch self {
        case .minimal: "Minimal"
        case .classic: "Classique"
        case .premium: "Premium"
        }
    }

    nonisolated var summary: String {
        switch self {
        case .minimal: "Épuré, sans couleur, très lisible."
        case .classic: "Structure traditionnelle avec en-tête encadré."
        case .premium: "Bandeau coloré et typographie affirmée."
        }
    }
}

// MARK: - Banking / accounting (V2 / V3)

nonisolated enum BankConnectionStatus: String, Codable, Sendable {
    case pendingConfiguration
    case active
    case requiresAction
    case revoked

    nonisolated var label: String {
        switch self {
        case .pendingConfiguration: "À configurer"
        case .active: "Connectée"
        case .requiresAction: "Action requise"
        case .revoked: "Révoquée"
        }
    }
}

nonisolated enum MatchDecision: String, Codable, Sendable {
    case suggested
    case confirmed
    case ignored

    nonisolated var label: String {
        switch self {
        case .suggested: "À vérifier"
        case .confirmed: "Rapprochée"
        case .ignored: "Ignorée"
        }
    }
}

nonisolated enum DeadlineKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case vat
    case urssaf
    case cfe
    case corporateTax
    case other

    nonisolated var id: String { rawValue }

    nonisolated var label: String {
        switch self {
        case .vat: "TVA"
        case .urssaf: "URSSAF"
        case .cfe: "CFE"
        case .corporateTax: "Impôt sur les sociétés"
        case .other: "Autre échéance"
        }
    }
}

/// Distinguishes what the app *knows* from what it *estimates*, as required for
/// any administrative or fiscal information shown to the user.
nonisolated enum InformationConfidence: String, Codable, Sendable {
    case userDefined
    case estimate
    case official

    nonisolated var label: String {
        switch self {
        case .userDefined: "Rappel personnel"
        case .estimate: "Estimation"
        case .official: "Information officielle"
        }
    }
}
