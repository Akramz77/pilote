import SwiftUI

/// Settings behind the profitability, payout and pre-send features.
struct PilotageSettingsView: View {
    let company: Company
    @Environment(\.dismiss) private var dismiss
    @State private var hourly = ""
    @State private var urssaf = ""
    @State private var tax = ""
    @State private var btp = false
    @State private var insurer = ""
    @State private var policy = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Coût d'une heure de travail") {
                    TextField("€ par heure (salaire + charges)", text: $hourly).keyboardType(.decimalPad)
                }
                Section {
                    TextField("URSSAF / cotisations (%)", text: $urssaf).keyboardType(.decimalPad)
                    TextField("Impôt sur le revenu (%)", text: $tax).keyboardType(.decimalPad)
                } header: { Text("À mettre de côté sur chaque encaissement HT") }
                footer: { Text("Estimation : vérifiez les taux avec votre comptable. La TVA est calculée à partir de vos factures.") }
                Section {
                    Toggle("Activité du bâtiment", isOn: $btp)
                    if btp {
                        TextField("Assureur décennale", text: $insurer)
                        TextField("N° de police", text: $policy)
                    }
                } header: { Text("Assurance décennale") }
                footer: { Text("Activé : l'envoi d'un devis ou d'une facture est bloqué tant que l'assurance n'est pas renseignée.") }
            }
            .navigationTitle("Réglages de pilotage")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Enregistrer", action: save) }
            }
            .onAppear {
                let p = CompanyPrefs(companyID: company.id)
                hourly = Formatters.decimal(Decimal(p.hourlyCost)); urssaf = Formatters.decimal(Decimal(p.urssafRate)); tax = Formatters.decimal(Decimal(p.taxRate))
                btp = p.isBuildingTrade; insurer = p.insurer; policy = p.policyNumber
            }
        }
    }

    private func num(_ s: String) -> Double? { Double(s.replacingOccurrences(of: ",", with: ".").replacingOccurrences(of: " ", with: "")) }

    private func save() {
        let p = CompanyPrefs(companyID: company.id)
        if let v = num(hourly) { p.hourlyCost = v }
        if let v = num(urssaf) { p.urssafRate = v }
        if let v = num(tax) { p.taxRate = v }
        p.isBuildingTrade = btp; p.insurer = insurer; p.policyNumber = policy
        dismiss()
    }
}
