import Foundation
import SwiftData

/// Builds an isolated demonstration company. Demo rows live under their own
/// `companyID`, so they can never be mixed with real production data and can be
/// removed in one operation.
nonisolated enum DemoDataService {
    static func existingDemoCompany(context: ModelContext) -> Company? {
        let descriptor = FetchDescriptor<Company>(predicate: #Predicate { $0.isDemo == true })
        guard let demo = try? context.fetch(descriptor).first else { return nil }
        // A demo company left incomplete by an earlier interrupted run is rebuilt
        // from scratch so the demonstration always shows its full content.
        let id = demo.id
        let chantiers = try? context.fetch(FetchDescriptor<Chantier>(predicate: #Predicate { $0.companyID == id }))
        if (chantiers?.isEmpty ?? true) {
            deleteDemoCompany(context: context)
            return nil
        }
        return demo
    }

    /// Demo companies created before the pilotage features have no tickets or hours.
    static func upgradeDemoIfNeeded(company: Company, context: ModelContext) {
        guard company.isDemo else { return }
        let id = company.id
        let expenses = FetchDescriptor<ChantierExpense>(predicate: #Predicate { $0.companyID == id })
        guard (try? context.fetchCount(expenses)) == 0 else { return }
        let chantiers = FetchDescriptor<Chantier>(predicate: #Predicate { $0.companyID == id })
        guard let chantier = (try? context.fetch(chantiers))?.first(where: { $0.name == "Résidence Les Acacias" }) else { return }
        seedPilotage(company: company, chantier: chantier, context: context)
        try? context.save()
    }

    private static func seedPilotage(company: Company, chantier: Chantier, context: ModelContext) {
        func day(_ offset: Int) -> Date {
            Calendar.current.date(byAdding: .day, value: offset, to: Date()) ?? Date()
        }
        let demoExpenses: [(String, Decimal, ExpenseCategory, Int)] = [
            ("Béton et ferraillage", 9_800, .materials, -45),
            ("Location échafaudage", 4_200, .rental, -30),
            ("Isolant ITE + enduit", 8_900, .materials, -18),
            ("Menuiseries aluminium (acompte)", 3_900, .materials, -9),
        ]
        for item in demoExpenses {
            context.insert(ChantierExpense(companyID: company.id, chantierID: chantier.id, label: item.0, amountHT: item.1, date: day(item.3), category: item.2, receiptData: nil))
        }
        for (offset, hours) in [(-40, 180.0), (-25, 170.0), (-10, 170.0)] {
            context.insert(ChantierTimeEntry(companyID: company.id, chantierID: chantier.id, date: day(offset), hours: hours, note: "Équipe chantier"))
        }
        context.insert(ChantierAmendment(companyID: company.id, chantierID: chantier.id, number: "AV-\(Calendar.current.component(.year, from: Date()))-001", title: "Prise supplémentaire salon", details: "Ajout de 2 prises et passage de gaine.", amountHT: 240, vatRate: company.chargesVAT ? 20 : 0))
    }

    static func createDemoCompany(owner: UserAccount, context: ModelContext) -> Company {
        if let existing = existingDemoCompany(context: context) {
            upgradeDemoIfNeeded(company: existing, context: context)
            return existing
        }

        let company = Company(ownerUserID: owner.id, tradeName: "Nova Studio", isDemo: true)
        company.legalName = "Nova Studio SASU"
        company.businessType = .sasu
        company.siren = "913 456 789"
        company.siret = "913 456 789 00018"
        company.vatNumber = "FR76913456789"
        company.addressLine = "12 rue de Turenne"
        company.postalCode = "75003"
        company.city = "Paris"
        company.email = "bonjour@novastudio.fr"
        company.phone = "+33 6 12 34 56 78"
        company.website = "novastudio.fr"
        company.vatMode = .charged
        company.defaultVATRate = 20
        company.defaultPaymentTermDays = 30
        company.bankName = "Qonto"
        company.iban = "FR76 3000 1007 9412 3456 7890 185"
        company.bic = "QNTOFRP1XXX"
        company.documentFooter = "Nova Studio SASU · SIRET 913 456 789 00018 · TVA FR76913456789"
        company.onboardingCompletedAt = Date()
        context.insert(company)

        CategorizationService.seedCategoriesIfNeeded(companyID: company.id, context: context)
        context.insert(CompanyMember(companyID: company.id, email: owner.email, displayName: owner.displayName, role: .owner, userID: owner.id, acceptedAt: Date()))

        let atlas = Customer(companyID: company.id, name: "Claire Fontaine", companyName: "Atlas Consulting", kind: .business)
        atlas.email = "compta@atlas-consulting.fr"
        atlas.phone = "+33 1 45 22 87 10"
        atlas.addressLine = "8 avenue de l'Opéra"
        atlas.postalCode = "75001"
        atlas.city = "Paris"
        atlas.siret = "802 345 118 00027"
        atlas.vatNumber = "FR40802345118"

        let horizon = Customer(companyID: company.id, name: "Yanis Bertrand", companyName: "Studio Horizon", kind: .business)
        horizon.email = "yanis@studiohorizon.fr"
        horizon.addressLine = "23 quai des Chartrons"
        horizon.postalCode = "33000"
        horizon.city = "Bordeaux"
        horizon.siret = "889 112 445 00013"

        let rivoli = Customer(companyID: company.id, name: "Maison Rivoli", companyName: "Maison Rivoli", kind: .business)
        rivoli.email = "contact@maisonrivoli.com"
        rivoli.addressLine = "4 rue de Rivoli"
        rivoli.postalCode = "75004"
        rivoli.city = "Paris"

        let nova = Customer(companyID: company.id, name: "Camille Roy", companyName: "Studio Nova", kind: .business)
        nova.email = "camille@studionova.fr"
        nova.addressLine = "17 rue Sainte-Catherine"
        nova.postalCode = "69001"
        nova.city = "Lyon"

        for customer in [atlas, horizon, rivoli, nova] { context.insert(customer) }

        for product in [
            Product(companyID: company.id, name: "Consulting journée", unitPriceHT: 700, unit: "jour"),
            Product(companyID: company.id, name: "Community management", unitPriceHT: 1_500, unit: "mois"),
            Product(companyID: company.id, name: "Production vidéo", unitPriceHT: 2_000, unit: "forfait"),
            Product(companyID: company.id, name: "Direction artistique", unitPriceHT: 650, unit: "jour")
        ] { context.insert(product) }

        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        func day(_ offset: Int) -> Date { calendar.date(byAdding: .day, value: offset, to: today) ?? today }

        // F2026-0012 — paid
        let paidInvoice = makeInvoice(
            company: company,
            customer: rivoli,
            number: NumberingService.nextInvoiceNumber(for: company, context: context),
            issue: day(-22),
            due: day(-2),
            lines: [("Refonte de la carte des vins", 1, "forfait", 1_041.67, 20, 0)],
            context: context
        )
        paidInvoice.status = .paid
        paidInvoice.sentAt = day(-22)
        let paymentRivoli = Payment(companyID: company.id, amount: 1_250, date: day(-6), method: .transfer, reference: "VIR RIVOLI")
        paymentRivoli.invoice = paidInvoice
        context.insert(paymentRivoli)
        paidInvoice.paidAt = day(-6)

        // F2026-0013 — sent, not due yet
        let sentInvoice = makeInvoice(
            company: company,
            customer: atlas,
            number: NumberingService.nextInvoiceNumber(for: company, context: context),
            issue: day(-11),
            due: day(19),
            lines: [
                ("Accompagnement stratégique (2 j)", 2, "jour", 700, 20, 0),
                ("Atelier d'idéation", 1, "forfait", 1_300, 20, 0)
            ],
            context: context
        )
        sentInvoice.status = .sent
        sentInvoice.sentAt = day(-11)

        // F2026-0014 — overdue with a partial payment
        let overdueInvoice = makeInvoice(
            company: company,
            customer: nova,
            number: NumberingService.nextInvoiceNumber(for: company, context: context),
            issue: day(-40),
            due: day(-6),
            lines: [
                ("Refonte identité visuelle", 1, "forfait", 1_200, 20, 0),
                ("Direction artistique (3 j)", 3, "jour", 650, 20, 0),
                ("Déclinaison print", 1, "forfait", 480, 20, 0)
            ],
            context: context
        )
        overdueInvoice.status = .overdue
        overdueInvoice.sentAt = day(-40)
        let partial = Payment(companyID: company.id, amount: 1_500, date: day(-18), method: .transfer, reference: "ACOMPTE NOVA")
        partial.invoice = overdueInvoice
        context.insert(partial)

        // Older paid invoices to give the dashboard history
        for (index, spec) in [(-75, 3_200, atlas), (-58, 2_100, horizon), (-45, 4_400, rivoli)].enumerated() {
            let invoice = makeInvoice(
                company: company,
                customer: spec.2,
                number: NumberingService.nextInvoiceNumber(for: company, context: context),
                issue: day(spec.0),
                due: day(spec.0 + 30),
                lines: [("Prestation \(index + 1)", 1, "forfait", Decimal(spec.1) / Decimal(1.2), 20, 0)],
                context: context
            )
            invoice.status = .paid
            invoice.sentAt = day(spec.0)
            let payment = Payment(companyID: company.id, amount: invoice.totals.totalTTC, date: day(spec.0 + 18), method: .transfer, reference: "VIR")
            payment.invoice = invoice
            context.insert(payment)
            invoice.paidAt = day(spec.0 + 18)
        }

        // D2026-0019 — quote awaiting a decision
        let quote = Quote(
            companyID: company.id,
            number: NumberingService.nextQuoteNumber(for: company, context: context),
            customer: horizon,
            issueDate: day(-26),
            expiryDate: day(14)
        )
        quote.status = .sent
        quote.sentAt = day(-26)
        quote.paymentTermsText = company.paymentTermsText
        quote.notes = "Prestation réalisable à partir de septembre."
        context.insert(quote)
        let quoteLines: [(String, Decimal, String, Decimal, Decimal)] = [
            ("Production vidéo — film de marque", 1, "forfait", 2_000, 20),
            ("Community management", 1, "mois", 1_500, 20),
            ("Consulting journée", 1, "jour", 700, 20)
        ]
        for (index, line) in quoteLines.enumerated() {
            let item = QuoteItem(position: index, itemDescription: line.0, quantity: line.1, unit: line.2, unitPriceHT: line.3, vatRate: line.4)
            item.quote = quote
            context.insert(item)
        }

        let draftQuote = Quote(
            companyID: company.id,
            number: NumberingService.nextQuoteNumber(for: company, context: context),
            customer: rivoli,
            issueDate: day(-3),
            expiryDate: day(27)
        )
        context.insert(draftQuote)
        let draftItem = QuoteItem(position: 0, itemDescription: "Direction artistique (2 j)", quantity: 2, unit: "jour", unitPriceHT: 650, vatRate: 20)
        draftItem.quote = draftQuote
        context.insert(draftItem)

        // Chantiers — one running with detailed lots, one in preparation
        let chantier = Chantier(
            companyID: company.id,
            name: "Résidence Les Acacias",
            customer: rivoli,
            startDate: day(-52),
            plannedEndDate: day(52)
        )
        chantier.address = "12 Rue des Lilas"
        chantier.city = "92000 Nanterre"
        chantier.budgetHT = 74_500
        chantier.notes = "Rénovation lourde en site occupé. Point hebdomadaire le lundi."
        context.insert(chantier)
        let lotSpecs: [(String, Int)] = [
            ("Gros œuvre", 100),
            ("Façade / ITE", 70),
            ("Menuiseries ext.", 50),
            ("Second œuvre", 32),
            ("Finitions", 0),
        ]
        for (index, spec) in lotSpecs.enumerated() {
            let lot = ChantierLot(position: index, name: spec.0)
            lot.progressPercent = spec.1
            lot.status = spec.1 >= 100 ? .done : (spec.1 > 0 ? .inProgress : .upcoming)
            lot.chantier = chantier
            context.insert(lot)
            chantier.lots?.append(lot)
        }
        seedPilotage(company: company, chantier: chantier, context: context)

        let pendingChantier = Chantier(
            companyID: company.id,
            name: "Extension bureaux Centre-Ville",
            customer: atlas,
            startDate: day(21),
            plannedEndDate: day(140)
        )
        pendingChantier.address = "3 rue du Commerce"
        pendingChantier.city = "75015 Paris"
        pendingChantier.budgetHT = 128_000
        pendingChantier.status = .preparation
        context.insert(pendingChantier)
        let preparationLot = ChantierLot(position: 0, name: "Démarches et permis")
        preparationLot.chantier = pendingChantier
        context.insert(preparationLot)
        pendingChantier.lots?.append(preparationLot)

        // Stock with clear threshold states
        let stockSpecs: [(String, String, Decimal, Decimal, Decimal)] = [
            ("Ciment 35 kg", "sac", 68, 20, 12),
            ("Plaques de plâtre BA13", "pcs", 42, 25, 14),
            ("Isolant laine de verre", "m²", 120, 40, 9),
            ("Vissage (boîte)", "botte", 8, 4, 11),
            ("Béton prêt à l'emploi", "m³", 1.5, 2, 180),
        ]
        for spec in stockSpecs {
            let item = StockItem(
                companyID: company.id,
                name: spec.0,
                unit: spec.1,
                quantity: spec.2,
                thresholdQuantity: spec.3,
                unitPriceHT: spec.4
            )
            context.insert(item)
        }

        let request = StockRequest(
            companyID: company.id,
            title: "Appro façade — Les Acacias",
            itemsText: "20 sacs de ciment\n10 plaques de plâtre\n2 rouleaux d'armature",
            expectedDate: day(3)
        )
        request.chantierID = chantier.id
        request.note = "Livraison matin, accès par la rue de derrière."
        context.insert(request)

        AuditService.record(.demoDataLoaded, companyID: company.id, user: owner, entityType: "Company", entityID: company.id, entityLabel: company.displayName, context: context)
        try? context.save()
        return company
    }

    static func deleteDemoCompany(context: ModelContext) {
        guard let company = existingDemoCompany(context: context) else { return }
        let id = company.id
        delete(Invoice.self, companyID: id, context: context)
        delete(Quote.self, companyID: id, context: context)
        delete(Customer.self, companyID: id, context: context)
        delete(Product.self, companyID: id, context: context)
        delete(Payment.self, companyID: id, context: context)
        delete(AuditLog.self, companyID: id, context: context)
        delete(AppNotification.self, companyID: id, context: context)
        delete(AccountingCategory.self, companyID: id, context: context)
        delete(CompanyMember.self, companyID: id, context: context)
        delete(BankConnection.self, companyID: id, context: context)
        delete(BankAccount.self, companyID: id, context: context)
        delete(BankTransaction.self, companyID: id, context: context)
        delete(TaxDeadline.self, companyID: id, context: context)
        delete(AIConversation.self, companyID: id, context: context)
        delete(Chantier.self, companyID: id, context: context)
        delete(ChantierExpense.self, companyID: id, context: context)
        delete(ChantierTimeEntry.self, companyID: id, context: context)
        delete(ChantierAmendment.self, companyID: id, context: context)
        delete(StockItem.self, companyID: id, context: context)
        delete(StockRequest.self, companyID: id, context: context)
        context.delete(company)
        try? context.save()
    }

    // MARK: - Private

    private static func delete<T: PersistentModel>(_ type: T.Type, companyID: UUID, context: ModelContext) {
        // A generic predicate on companyID is not expressible for every model,
        // so each fetch is done with a typed descriptor and filtered in memory.
        guard let rows = try? context.fetch(FetchDescriptor<T>()) else { return }
        for row in rows {
            let mirror = Mirror(reflecting: row)
            if let value = mirror.children.first(where: { $0.label == "companyID" })?.value as? UUID, value == companyID {
                context.delete(row)
            }
        }
    }

    private static func makeInvoice(
        company: Company,
        customer: Customer,
        number: String,
        issue: Date,
        due: Date,
        lines: [(String, Decimal, String, Decimal, Decimal, Decimal)],
        context: ModelContext
    ) -> Invoice {
        let invoice = Invoice(companyID: company.id, number: number, customer: customer, issueDate: issue, dueDate: due)
        invoice.paymentTermsText = company.paymentTermsText
        invoice.footerText = company.documentFooter
        context.insert(invoice)
        for (index, line) in lines.enumerated() {
            let item = InvoiceItem(
                position: index,
                itemDescription: line.0,
                quantity: line.1,
                unit: line.2,
                unitPriceHT: line.3,
                vatRate: line.4,
                discountPercent: line.5
            )
            item.invoice = invoice
            context.insert(item)
        }
        return invoice
    }
}
