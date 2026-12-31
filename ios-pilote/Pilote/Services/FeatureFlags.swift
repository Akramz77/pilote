import Foundation
import Observation

/// Roadmap gating. V1 ships with every V2/V3 surface built but switched off, so
/// activation never requires an architectural change.
@Observable
final class FeatureFlags {
    static let shared = FeatureFlags()

    private enum Key: String, CaseIterable {
        case banking = "flag.banking_enabled"
        case autoReconciliation = "flag.auto_reconciliation_enabled"
        case accounting = "flag.accounting_enabled"
        case aiAssistant = "flag.ai_assistant_enabled"
        case taxAlerts = "flag.tax_alerts_enabled"
        case accountantPortal = "flag.accountant_portal_enabled"
    }

    /// V2 — Open Banking synchronisation.
    var bankingEnabled: Bool { didSet { persist(.banking, bankingEnabled) } }
    /// V2 — automatic invoice ↔ transaction reconciliation.
    var autoReconciliationEnabled: Bool { didSet { persist(.autoReconciliation, autoReconciliationEnabled) } }
    /// V3 — accounting classification & exports.
    var accountingEnabled: Bool { didSet { persist(.accounting, accountingEnabled) } }
    /// V3 — conversational assistant.
    var aiAssistantEnabled: Bool { didSet { persist(.aiAssistant, aiAssistantEnabled) } }
    /// V3 — administrative deadlines.
    var taxAlertsEnabled: Bool { didSet { persist(.taxAlerts, taxAlertsEnabled) } }
    /// V3 — accountant access.
    var accountantPortalEnabled: Bool { didSet { persist(.accountantPortal, accountantPortalEnabled) } }

    private init() {
        let defaults = UserDefaults.standard
        bankingEnabled = defaults.bool(forKey: Key.banking.rawValue)
        autoReconciliationEnabled = defaults.bool(forKey: Key.autoReconciliation.rawValue)
        accountingEnabled = defaults.bool(forKey: Key.accounting.rawValue)
        taxAlertsEnabled = defaults.bool(forKey: Key.taxAlerts.rawValue)
        accountantPortalEnabled = defaults.bool(forKey: Key.accountantPortal.rawValue)
        // The assistant answers from local data only, so it is on by default.
        aiAssistantEnabled = defaults.object(forKey: Key.aiAssistant.rawValue) as? Bool ?? true
    }

    private func persist(_ key: Key, _ value: Bool) {
        UserDefaults.standard.set(value, forKey: key.rawValue)
    }

    func resetToDefaults() {
        bankingEnabled = false
        autoReconciliationEnabled = false
        accountingEnabled = false
        taxAlertsEnabled = false
        accountantPortalEnabled = false
        aiAssistantEnabled = true
    }
}
