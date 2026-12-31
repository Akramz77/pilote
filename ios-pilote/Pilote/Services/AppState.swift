import Foundation
import Observation
import SwiftData

/// Session + tenant scope. Every screen reads the active company from here, so
/// data isolation always follows a single, auditable boundary.
@Observable
final class AppState {
    private(set) var currentUser: UserAccount?
    private(set) var activeCompany: Company?
    var isBootstrapping: Bool = true
    var lastErrorMessage: String?

    private var context: ModelContext?
    private let auth: any AuthServing = LocalAuthService.shared
    private let activeCompanyKey = "session.active_company_id"

    var isAuthenticated: Bool { currentUser != nil }
    var needsOnboarding: Bool { activeCompany?.onboardingCompletedAt == nil }
    var isDemoMode: Bool { activeCompany?.isDemo ?? false }

    var role: MemberRole {
        guard let company = activeCompany, let user = currentUser else { return .member }
        if company.ownerUserID == user.id { return .owner }
        let companyID = company.id
        let userID = user.id
        let descriptor = FetchDescriptor<CompanyMember>(predicate: #Predicate { $0.companyID == companyID && $0.userID == userID })
        return (try? context?.fetch(descriptor).first)??.role ?? .member
    }

    // MARK: - Bootstrap

    func bootstrap(context: ModelContext) {
        self.context = context
        currentUser = auth.restoreSession(context: context)
        if let user = currentUser {
            activeCompany = resolveCompany(for: user)
        }
        if let company = activeCompany { DemoDataService.upgradeDemoIfNeeded(company: company, context: context) }
        refreshDerivedState()
        isBootstrapping = false
    }

    /// Recomputes invoice/quote statuses. Cheap enough to run on every foreground.
    func refreshDerivedState() {
        guard let context, let company = activeCompany else { return }
        InvoiceStatusEngine.refreshAll(companyID: company.id, context: context)
        QuoteStatusEngine.refreshAll(companyID: company.id, context: context)
    }

    // MARK: - Authentication

    func signUp(email: String, password: String, firstName: String, lastName: String) throws {
        guard let context else { return }
        let user = try auth.signUp(email: email, password: password, firstName: firstName, lastName: lastName, context: context)
        currentUser = user
        activeCompany = resolveCompany(for: user)
    }

    func signIn(email: String, password: String) throws {
        guard let context else { return }
        let user = try auth.signIn(email: email, password: password, context: context)
        currentUser = user
        activeCompany = resolveCompany(for: user)
        refreshDerivedState()
    }

    func signOut() {
        auth.signOut()
        currentUser = nil
        activeCompany = nil
        UserDefaults.standard.removeObject(forKey: activeCompanyKey)
    }

    // MARK: - Company

    /// Creates the production company for a user, or returns the existing one.
    @discardableResult
    private func resolveCompany(for user: UserAccount) -> Company? {
        guard let context else { return nil }
        if let raw = UserDefaults.standard.string(forKey: activeCompanyKey),
           let id = UUID(uuidString: raw),
           let stored = try? context.fetch(FetchDescriptor<Company>(predicate: #Predicate { $0.id == id })).first,
           stored.ownerUserID == user.id {
            return stored
        }
        let userID = user.id
        let descriptor = FetchDescriptor<Company>(
            predicate: #Predicate { $0.ownerUserID == userID && $0.isDemo == false },
            sortBy: [SortDescriptor(\.createdAt)]
        )
        if let existing = try? context.fetch(descriptor).first {
            setActiveCompany(existing)
            return existing
        }
        let company = Company(ownerUserID: user.id)
        company.email = user.email
        context.insert(company)
        context.insert(CompanyMember(companyID: company.id, email: user.email, displayName: user.displayName, role: .owner, userID: user.id, acceptedAt: Date()))
        CategorizationService.seedCategoriesIfNeeded(companyID: company.id, context: context)
        AuditService.record(.companyCreated, companyID: company.id, user: user, entityType: "Company", entityID: company.id, entityLabel: "Nouvelle entreprise", context: context)
        try? context.save()
        AnalyticsService.shared.track(.companyCreated)
        setActiveCompany(company)
        return company
    }

    func setActiveCompany(_ company: Company) {
        activeCompany = company
        UserDefaults.standard.set(company.id.uuidString, forKey: activeCompanyKey)
        refreshDerivedState()
    }

    func completeOnboarding() {
        guard let context, let company = activeCompany, let user = currentUser else { return }
        company.onboardingCompletedAt = Date()
        AuditService.record(.companyUpdated, companyID: company.id, user: user, entityType: "Company", entityID: company.id, entityLabel: company.displayName, metadata: "onboarding terminé", context: context)
        try? context.save()
    }

    // MARK: - Demo mode

    func enterDemoMode() {
        guard let context, let user = currentUser else { return }
        let demo = DemoDataService.createDemoCompany(owner: user, context: context)
        setActiveCompany(demo)
    }

    /// Explores the full app without a real account: signs into (or creates) a
    /// dedicated throwaway local account, then activates the demo company.
    @discardableResult
    func enterDemoFromWelcome() -> Bool {
        guard let context else { return false }
        let demoEmail = "demo@pilote.app"
        let user: UserAccount
        if let existing = LocalAuthService.shared.findUser(email: demoEmail, context: context) {
            user = existing
        } else {
            let disposablePassword = "demo-\(UUID().uuidString)"
            guard let created = try? auth.signUp(
                email: demoEmail,
                password: disposablePassword,
                firstName: "Visiteur",
                lastName: "Démo",
                context: context
            ) else { return false }
            user = created
        }
        currentUser = user
        enterDemoMode()
        return true
    }

    func leaveDemoMode(deleteData: Bool) {
        guard let context, let user = currentUser else { return }
        if deleteData { DemoDataService.deleteDemoCompany(context: context) }
        let userID = user.id
        let descriptor = FetchDescriptor<Company>(predicate: #Predicate { $0.ownerUserID == userID && $0.isDemo == false })
        if let production = try? context.fetch(descriptor).first {
            setActiveCompany(production)
        } else {
            activeCompany = resolveCompany(for: user)
        }
    }

    // MARK: - Persistence helper

    func save() {
        guard let context else { return }
        do {
            try context.save()
            lastErrorMessage = nil
        } catch {
            lastErrorMessage = "Les modifications n'ont pas pu être enregistrées."
            print("[AppState] save failed: \(error.localizedDescription)")
        }
    }

    func audit(_ action: AuditAction, entityType: String, entityID: UUID?, entityLabel: String, metadata: String = "") {
        guard let context, let company = activeCompany else { return }
        AuditService.record(action, companyID: company.id, user: currentUser, entityType: entityType, entityID: entityID, entityLabel: entityLabel, metadata: metadata, context: context)
    }
}
