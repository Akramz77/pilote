import Foundation

/// Profitability of one chantier, computed from real rows only.
struct ChantierProfit {
    var revenueHT: Decimal
    var expensesHT: Decimal
    var laborCost: Decimal
    var progress: Int

    var costs: Decimal { expensesHT + laborCost }
    var margin: Decimal { revenueHT - costs }

    /// Cost extrapolated to 100 % once at least 10 % of the work is done.
    var projectedCost: Decimal {
        guard progress >= 10, progress < 100 else { return costs }
        return max(costs, (costs * 100 / Decimal(progress)).rounded(2))
    }
    var projectedMargin: Decimal { revenueHT - projectedCost }
    var marginPercent: Decimal? { revenueHT > 0 ? (projectedMargin / revenueHT * 100).rounded(1) : nil }
    var hasData: Bool { costs > 0 }

    enum Verdict { case noData, loss, thin, healthy }
    var verdict: Verdict {
        guard hasData else { return .noData }
        if projectedMargin < 0 { return .loss }
        if let pct = marginPercent, pct < 10 { return .thin }
        return .healthy
    }

    var headline: String {
        switch verdict {
        case .noData: "Ajoutez vos tickets et vos heures pour voir ce que rapporte ce chantier."
        case .loss: "Ce chantier te fait perdre \(Formatters.money(-projectedMargin, fractionDigits: 0))."
        case .thin: "Marge faible : il te restera \(Formatters.money(projectedMargin, fractionDigits: 0)) sur ce chantier."
        case .healthy: "Ce chantier te rapporte \(Formatters.money(projectedMargin, fractionDigits: 0))."
        }
    }
}

enum PilotageService {
    static func profit(chantier: Chantier, expenses: [ChantierExpense], entries: [ChantierTimeEntry], amendments: [ChantierAmendment], prefs: CompanyPrefs) -> ChantierProfit {
        let extras = amendments.filter(\.isSigned).reduce(Decimal(0)) { $0 + $1.amountHT }
        let hours = entries.reduce(0.0) { $0 + $1.hours }
        let labor = (Decimal(hours) * Decimal(prefs.hourlyCost)).rounded(2)
        return ChantierProfit(
            revenueHT: chantier.budgetHT + extras,
            expensesHT: expenses.reduce(0) { $0 + $1.amountHT },
            laborCost: labor,
            progress: chantier.globalProgress
        )
    }
}

/// "How much can I pay myself?" — one honest estimate, with every deduction visible.
struct PayoutEstimate {
    var collectedTTC: Decimal
    var vat: Decimal
    var urssaf: Decimal
    var tax: Decimal
    var expenses: Decimal

    var collectedHT: Decimal { collectedTTC - vat }
    var available: Decimal { max(0, collectedHT - urssaf - tax - expenses) }
}

enum PayoutService {
    static func estimate(company: Company, payments: [Payment], expenses: [ChantierExpense], prefs: CompanyPrefs, reference: Date = Date()) -> PayoutEstimate {
        let monthStart = Calendar.current.dateInterval(of: .month, for: reference)?.start ?? reference
        var ttc: Decimal = 0
        var vat: Decimal = 0
        for payment in payments where payment.date >= monthStart {
            ttc += payment.amount
            if company.chargesVAT, let totals = payment.invoice?.totals, totals.totalTTC > 0 {
                vat += (payment.amount * totals.vat / totals.totalTTC).rounded(2)
            }
        }
        let ht = ttc - vat
        let spent = expenses.filter { $0.date >= monthStart }.reduce(Decimal(0)) { $0 + $1.amountHT }
        return PayoutEstimate(
            collectedTTC: ttc,
            vat: vat,
            urssaf: (ht * Decimal(prefs.urssafRate) / 100).rounded(2),
            tax: (ht * Decimal(prefs.taxRate) / 100).rounded(2),
            expenses: spent
        )
    }
}

// MARK: - Client payment risk

struct ClientRisk {
    enum Level { case low, watch, high
        var label: String {
            switch self { case .low: "Client fiable"; case .watch: "Client à surveiller"; case .high: "Client à risque" }
        }
        var tone: StatusTone {
            switch self { case .low: .positive; case .watch: .warning; case .high: .danger }
        }
    }
    var level: Level
    var reasons: [String]
}

enum ClientRiskService {
    /// Rule-based scoring from the client's real payment history. It runs on the device.
    static func assess(customerInvoices: [Invoice]) -> ClientRisk {
        let paid = customerInvoices.filter { $0.paidAt != nil }
        let latePaid = paid.filter { ($0.paidAt ?? $0.dueDate) > Calendar.current.date(byAdding: .day, value: 3, to: $0.dueDate)! }
        let overdue = customerInvoices.filter { $0.status == .overdue }
        let worst = overdue.map(\.daysOverdue).max() ?? 0
        var reasons: [String] = []
        if !overdue.isEmpty { reasons.append("\(Formatters.plural(overdue.count, "facture en retard", "factures en retard")) (jusqu'à \(worst) j)") }
        if !latePaid.isEmpty { reasons.append("\(Formatters.plural(latePaid.count, "facture payée", "factures payées")) en retard par le passé") }
        if !paid.isEmpty && latePaid.isEmpty { reasons.append("Historique de paiement à l'heure") }
        let level: ClientRisk.Level
        if worst >= 30 || overdue.count >= 2 || latePaid.count >= 2 { level = .high }
        else if !overdue.isEmpty || !latePaid.isEmpty { level = .watch }
        else { level = .low }
        return ClientRisk(level: level, reasons: reasons)
    }
}

// MARK: - Pre-send verification

struct PreSendIssue: Identifiable {
    enum Severity { case error, warning }
    let id = UUID()
    let severity: Severity
    let text: String
}

struct PreSendReport: Identifiable {
    let id = UUID()
    let issues: [PreSendIssue]
    var hasBlocking: Bool { issues.contains { $0.severity == .error } }
}

struct PreSendLine {
    let description: String
    let quantity: Decimal
    let unitPriceHT: Decimal
    let vatRate: Decimal
}

enum PreSendCheckService {
    static let legalRates: [Decimal] = [0, 2.1, 5.5, 10, 20]

    static func check(company: Company, customer: Customer?, clientName: String, lines: [PreSendLine], paymentTerms: String?, isInvoice: Bool) -> PreSendReport {
        var issues: [PreSendIssue] = []
        func err(_ t: String) { issues.append(PreSendIssue(severity: .error, text: t)) }
        func warn(_ t: String) { issues.append(PreSendIssue(severity: .warning, text: t)) }

        if company.legalName.trimmingCharacters(in: .whitespaces).isEmpty && company.tradeName.trimmingCharacters(in: .whitespaces).isEmpty { err("Nom ou raison sociale de votre entreprise manquant.") }
        let siret = company.siret.filter(\.isNumber)
        if siret.count != 14 { err("SIRET manquant ou invalide (14 chiffres attendus).") }
        if company.addressLine.isEmpty || company.postalCode.isEmpty || company.city.isEmpty { err("Adresse de votre entreprise incomplète.") }
        if company.chargesVAT && company.vatNumber.trimmingCharacters(in: .whitespaces).isEmpty { err("Numéro de TVA intracommunautaire manquant alors que vous facturez la TVA.") }
        if clientName.trimmingCharacters(in: .whitespaces).isEmpty || clientName == "Client non défini" { err("Aucun client sélectionné.") }
        if isInvoice, let customer, customer.addressLine.isEmpty || customer.city.isEmpty { err("Adresse du client manquante : elle est obligatoire sur une facture.") }
        if lines.isEmpty { err("Aucune ligne : ajoutez au moins une prestation.") }
        for line in lines {
            let name = line.description.trimmingCharacters(in: .whitespaces)
            if name.isEmpty { err("Une ligne n'a pas de désignation.") }
            if line.quantity <= 0 || line.unitPriceHT <= 0 { warn("« \(name.isEmpty ? "Ligne" : name) » : quantité ou prix à zéro.") }
            if !legalRates.contains(line.vatRate) { err("Taux de TVA invalide (\(Formatters.decimal(line.vatRate)) %). Taux légaux : 0, 2,1, 5,5, 10 et 20 %.") }
            if !company.chargesVAT && line.vatRate != 0 { err("Vous n'êtes pas assujetti à la TVA mais une ligne en applique (\(Formatters.decimal(line.vatRate)) %).") }
        }
        if let terms = paymentTerms, isInvoice {
            let lower = terms.lowercased()
            if !lower.contains("pénalit") { warn("Mentionnez les pénalités de retard dans les conditions de paiement.") }
            if !lower.contains("40") { warn("Mentionnez l'indemnité forfaitaire de recouvrement de 40 €.") }
        }
        let prefs = CompanyPrefs(companyID: company.id)
        if prefs.isBuildingTrade && (prefs.insurer.isEmpty || prefs.policyNumber.isEmpty) {
            err("Assurance décennale non renseignée (assureur et n° de police), obligatoire dans le bâtiment.")
        }
        return PreSendReport(issues: issues)
    }
}
