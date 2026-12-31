import Foundation
import SwiftData

/// The tenant root. Every other business entity carries `companyID` so that a
/// server-side deployment can enforce row level security on the same boundary.
@Model
final class Company {
    var id: UUID = UUID()
    var ownerUserID: UUID = UUID()

    // Identity
    var tradeName: String = ""
    var legalName: String = ""
    var businessTypeRaw: String = BusinessType.microEntreprise.rawValue
    var siren: String = ""
    var siret: String = ""
    var vatNumber: String = ""

    // Contact
    var addressLine: String = ""
    var postalCode: String = ""
    var city: String = ""
    var country: String = "France"
    var email: String = ""
    var phone: String = ""
    var website: String = ""

    @Attribute(.externalStorage) var logoData: Data?

    // Fiscal configuration
    var vatModeRaw: String = VATMode.undecided.rawValue
    var defaultVATRate: Decimal = 20
    var enabledVATRatesRaw: String = "20,10,5.5,2.1"

    // Invoicing preferences
    var defaultPaymentTermDays: Int = 30
    var currency: String = "EUR"
    var invoicePrefix: String = "F"
    var quotePrefix: String = "D"
    var numberPadding: Int = 4
    var invoiceCounter: Int = 0
    var quoteCounter: Int = 0
    var numberingYear: Int = Calendar.current.component(.year, from: Date())
    var defaultTemplateRaw: String = DocumentTemplate.premium.rawValue

    // Payment details printed on documents
    var bankName: String = ""
    var iban: String = ""
    var bic: String = ""
    var paymentTermsText: String = "Paiement par virement bancaire. Pénalités de retard : 3 fois le taux d'intérêt légal. Indemnité forfaitaire pour frais de recouvrement : 40 €."
    var documentFooter: String = ""

    // Lifecycle
    var isDemo: Bool = false
    var createdAt: Date = Date()
    var onboardingCompletedAt: Date?

    var businessType: BusinessType {
        get { BusinessType(rawValue: businessTypeRaw) ?? .microEntreprise }
        set { businessTypeRaw = newValue.rawValue }
    }

    var vatMode: VATMode {
        get { VATMode(rawValue: vatModeRaw) ?? .undecided }
        set { vatModeRaw = newValue.rawValue }
    }

    var defaultTemplate: DocumentTemplate {
        get { DocumentTemplate(rawValue: defaultTemplateRaw) ?? .premium }
        set { defaultTemplateRaw = newValue.rawValue }
    }

    var enabledVATRates: [Decimal] {
        get {
            enabledVATRatesRaw
                .split(separator: ",")
                .compactMap { Decimal(string: String($0)) }
        }
        set {
            enabledVATRatesRaw = newValue.map { "\($0)" }.joined(separator: ",")
        }
    }

    var chargesVAT: Bool { vatMode == .charged }

    var displayName: String { tradeName.isEmpty ? legalName : tradeName }

    var fullAddress: String {
        [addressLine, [postalCode, city].filter { !$0.isEmpty }.joined(separator: " "), country]
            .filter { !$0.isEmpty }
            .joined(separator: "\n")
    }

    init(ownerUserID: UUID, tradeName: String = "", isDemo: Bool = false) {
        self.id = UUID()
        self.ownerUserID = ownerUserID
        self.tradeName = tradeName
        self.isDemo = isDemo
        self.createdAt = Date()
    }
}

/// Membership + role assignment, the basis for the accountant portal (V3).
@Model
final class CompanyMember {
    var id: UUID = UUID()
    var companyID: UUID = UUID()
    var userID: UUID?
    var email: String = ""
    var displayName: String = ""
    var roleRaw: String = MemberRole.member.rawValue
    var invitedAt: Date = Date()
    var acceptedAt: Date?

    var role: MemberRole {
        get { MemberRole(rawValue: roleRaw) ?? .member }
        set { roleRaw = newValue.rawValue }
    }

    var isPending: Bool { acceptedAt == nil }

    init(companyID: UUID, email: String, displayName: String, role: MemberRole, userID: UUID? = nil, acceptedAt: Date? = nil) {
        self.id = UUID()
        self.companyID = companyID
        self.email = email
        self.displayName = displayName
        self.roleRaw = role.rawValue
        self.userID = userID
        self.invitedAt = Date()
        self.acceptedAt = acceptedAt
    }
}
