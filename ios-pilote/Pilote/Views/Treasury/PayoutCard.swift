import SwiftData
import SwiftUI

/// "Combien puis-je me verser ce mois-ci ?" — one number, deductions visible.
struct PayoutCard: View {
    let company: Company
    let payments: [Payment]
    @Query private var expenses: [ChantierExpense]
    @State private var showsSettings = false
    @State private var showsDetail = false

    init(company: Company, payments: [Payment]) {
        self.company = company
        self.payments = payments
        let cid = company.id
        _expenses = Query(filter: #Predicate<ChantierExpense> { $0.companyID == cid })
    }

    private var estimate: PayoutEstimate {
        PayoutService.estimate(company: company, payments: payments, expenses: expenses, prefs: CompanyPrefs(companyID: company.id))
    }

    var body: some View {
        let e = estimate
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Je peux me verser", systemImage: "banknote")
                    .font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.inkSecondary)
                Spacer()
                Button { showsSettings = true } label: { Image(systemName: "slider.horizontal.3") }
                    .accessibilityLabel("Régler les pourcentages")
            }
            Text(Formatters.money(e.available, currency: company.currency, fractionDigits: 0))
                .font(.system(size: 38, weight: .bold)).foregroundStyle(Theme.emerald)
            Text(e.collectedTTC > 0 ? "Ce mois-ci, après URSSAF, TVA, impôts et frais mis de côté." : "Aucun encaissement ce mois-ci : enregistrez vos paiements pour voir ce qui est disponible.")
                .font(.system(size: 13)).foregroundStyle(Theme.inkSecondary)
            if e.collectedTTC > 0 {
                DisclosureGroup("Voir le détail", isExpanded: $showsDetail) {
                    VStack(spacing: 6) {
                        line("Encaissé ce mois (TTC)", e.collectedTTC)
                        line("TVA à reverser", -e.vat)
                        line("URSSAF mis de côté", -e.urssaf)
                        line("Impôt mis de côté", -e.tax)
                        line("Frais de chantier", -e.expenses)
                    }.padding(.top, 8)
                }
                .font(.system(size: 14, weight: .medium))
                Text("Estimation indicative : à confirmer avec votre comptable.").font(.system(size: 11)).foregroundStyle(Theme.inkTertiary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
        .sheet(isPresented: $showsSettings) { PilotageSettingsView(company: company) }
    }

    private func line(_ title: String, _ value: Decimal) -> some View {
        HStack {
            Text(title).font(.system(size: 14)).foregroundStyle(Theme.inkSecondary)
            Spacer()
            Text(Formatters.money(value, currency: company.currency, fractionDigits: 0)).font(.system(size: 14, weight: .semibold))
        }
    }
}
