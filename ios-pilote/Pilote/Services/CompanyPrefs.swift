import Foundation

/// Small per-company settings that drive the "pilotage" features
/// (labour cost, amounts set aside, building-trade insurance).
struct CompanyPrefs {
    let companyID: UUID
    private var defaults: UserDefaults { .standard }
    private func key(_ name: String) -> String { "prefs.\(companyID.uuidString).\(name)" }

    private func number(_ name: String, default value: Double) -> Double {
        defaults.object(forKey: key(name)) == nil ? value : defaults.double(forKey: key(name))
    }

    /// Cost of one working hour (salary + charges) used for chantier profitability.
    var hourlyCost: Double {
        get { number("hourlyCost", default: 35) }
        nonmutating set { defaults.set(newValue, forKey: key("hourlyCost")) }
    }
    /// Share of encaissed revenue (HT) set aside for social contributions.
    var urssafRate: Double {
        get { number("urssaf", default: 22) }
        nonmutating set { defaults.set(newValue, forKey: key("urssaf")) }
    }
    /// Share of encaissed revenue (HT) set aside for income tax.
    var taxRate: Double {
        get { number("tax", default: 5) }
        nonmutating set { defaults.set(newValue, forKey: key("tax")) }
    }
    var isBuildingTrade: Bool {
        get { defaults.bool(forKey: key("btp")) }
        nonmutating set { defaults.set(newValue, forKey: key("btp")) }
    }
    var insurer: String {
        get { defaults.string(forKey: key("insurer")) ?? "" }
        nonmutating set { defaults.set(newValue, forKey: key("insurer")) }
    }
    var policyNumber: String {
        get { defaults.string(forKey: key("policy")) ?? "" }
        nonmutating set { defaults.set(newValue, forKey: key("policy")) }
    }
}
