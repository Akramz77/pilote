import SwiftData
import SwiftUI

struct ExportsView: View {
    let company: Company

    @Environment(AppState.self) private var appState
    @Query private var invoices: [Invoice]
    @Query private var quotes: [Quote]
    @Query private var customers: [Customer]
    @Query private var payments: [Payment]

    @State private var exportURL: URL?
    @State private var errorMessage: String?

    init(company: Company) {
        self.company = company
        let id = company.id
        _invoices = Query(filter: #Predicate<Invoice> { $0.companyID == id }, sort: \.issueDate)
        _quotes = Query(filter: #Predicate<Quote> { $0.companyID == id }, sort: \.issueDate)
        _customers = Query(filter: #Predicate<Customer> { $0.companyID == id }, sort: \.name)
        _payments = Query(filter: #Predicate<Payment> { $0.companyID == id }, sort: \.date)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                exportRow(
                    symbol: "doc.text",
                    title: "Factures",
                    subtitle: "\(invoices.count) documents · CSV",
                    action: exportInvoices
                )
                exportRow(
                    symbol: "doc.plaintext",
                    title: "Devis",
                    subtitle: "\(quotes.count) documents · CSV",
                    action: exportQuotes
                )
                exportRow(
                    symbol: "person.2",
                    title: "Clients",
                    subtitle: "\(customers.count) fiches · CSV",
                    action: exportCustomers
                )
                exportRow(
                    symbol: "eurosign.circle",
                    title: "Paiements",
                    subtitle: "\(payments.count) règlements · CSV",
                    action: exportPayments
                )

                InfoNote(
                    text: "Les exports CSV sont lisibles par votre comptable et par la plupart des tableurs. Ils ne constituent pas un fichier des écritures comptables réglementaire.",
                    symbol: "doc.badge.gearshape"
                )

                if let errorMessage {
                    InlineErrorView(message: errorMessage)
                }
            }
            .padding(.horizontal, Theme.hMargin)
            .padding(.bottom, 28)
        }
        .canvasBackground()
        .navigationTitle("Exports")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .sheet(item: Binding(
            get: { exportURL.map { ExportFile(url: $0) } },
            set: { if $0 == nil { exportURL = nil } }
        )) { file in
            ShareSheet(items: [file.url])
        }
    }

    private func exportRow(symbol: String, title: String, subtitle: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: symbol)
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.emerald)
                    .frame(width: 36, height: 36)
                    .background(Theme.emeraldTint, in: .circle)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                    Text(subtitle)
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.inkSecondary)
                }
                Spacer()
                Image(systemName: "square.and.arrow.up")
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.inkTertiary)
            }
            .cardSurface()
        }
        .buttonStyle(.plain)
    }

    // MARK: - CSV builders

    private func exportInvoices() {
        var csv = "numero;client;date_emission;date_echeance;total_ht;tva;total_ttc;encaisse;reste;statut\n"
        for invoice in invoices {
            let totals = invoice.totals
            csv.append([
                invoice.number,
                clean(invoice.clientLabel),
                ISO8601DateFormatter.dateOnly.string(from: invoice.issueDate),
                ISO8601DateFormatter.dateOnly.string(from: invoice.dueDate),
                "\(totals.netHT)", "\(totals.vat)", "\(totals.totalTTC)",
                "\(invoice.paidAmount)", "\(invoice.remainingAmount)",
                invoice.status.label
            ].joined(separator: ";") + "\n")
        }
        write(csv, name: "factures")
    }

    private func exportQuotes() {
        var csv = "numero;client;date_emission;validite;total_ht;total_ttc;statut;facture_liee\n"
        for quote in quotes {
            let totals = quote.totals
            let linked = quote.convertedInvoiceID != nil ? "oui" : "non"
            csv.append([
                quote.number,
                clean(quote.clientLabel),
                ISO8601DateFormatter.dateOnly.string(from: quote.issueDate),
                ISO8601DateFormatter.dateOnly.string(from: quote.expiryDate),
                "\(totals.netHT)", "\(totals.totalTTC)",
                quote.status.label, linked
            ].joined(separator: ";") + "\n")
        }
        write(csv, name: "devis")
    }

    private func exportCustomers() {
        var csv = "nom;type;email;telephone;adresse;code_postal;ville;siret;tva\n"
        for customer in customers {
            csv.append([
                clean(customer.displayName), customer.kind.label, customer.email, customer.phone,
                clean(customer.addressLine), customer.postalCode, clean(customer.city),
                customer.siret, customer.vatNumber
            ].joined(separator: ";") + "\n")
        }
        write(csv, name: "clients")
    }

    private func exportPayments() {
        var csv = "date;facture;client;montant;moyen;reference\n"
        for payment in payments {
            csv.append([
                ISO8601DateFormatter.dateOnly.string(from: payment.date),
                payment.invoice?.number ?? "",
                clean(payment.invoice?.clientLabel ?? ""),
                "\(payment.amount)",
                payment.method.label,
                clean(payment.reference)
            ].joined(separator: ";") + "\n")
        }
        write(csv, name: "paiements")
    }

    private func clean(_ value: String) -> String {
        value.replacingOccurrences(of: ";", with: ",").replacingOccurrences(of: "\n", with: " ")
    }

    private func write(_ csv: String, name: String) {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("pilote-\(name).csv")
        do {
            try csv.write(to: url, atomically: true, encoding: .utf8)
            exportURL = url
            errorMessage = nil
            appState.audit(.exportGenerated, entityType: "Export", entityID: nil, entityLabel: name)
            appState.save()
        } catch {
            errorMessage = "L'export n'a pas pu être généré."
            print("[Exports] write failed: \(error.localizedDescription)")
        }
    }
}

struct SubscriptionView: View {
    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Pilote Essentiel")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(Theme.ink)
                    Text("Toutes les fonctions de facturation, de suivi des paiements et de relance sont incluses dans cette version.")
                        .font(.system(size: 14))
                        .foregroundStyle(Theme.inkSecondary)
                    StatusChip(label: "Actif", tone: .positive)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .cardSurface(padding: 18)

                VStack(alignment: .leading, spacing: 12) {
                    SectionHeaderLabel(title: "Prochaines offres")
                    planLine("Connexion bancaire et rapprochement automatique", "Version 2")
                    planLine("Comptabilité assistée et accès comptable", "Version 3")
                    planLine("Analyses prédictives et recommandations", "Version 3")
                }
                .cardSurface()

                InfoNote(text: "Aucun paiement in-app n'est configuré sur ce build. L'intégration d'abonnement pourra être ajoutée sans changer votre compte.")
            }
            .padding(.horizontal, Theme.hMargin)
            .padding(.bottom, 28)
        }
        .canvasBackground()
        .navigationTitle("Abonnement")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
    }

    private func planLine(_ title: String, _ badge: String) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 14))
                .foregroundStyle(Theme.inkSecondary)
            Spacer()
            Text(badge)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Theme.brass)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Theme.brassTint, in: .capsule)
        }
    }
}

struct HelpView: View {
    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                helpCard(
                    title: "Créer une facture",
                    steps: [
                        "Ouvrez Documents puis touchez le bouton +.",
                        "Choisissez un client, ajoutez vos lignes.",
                        "Enregistrez : la facture est en brouillon.",
                        "Marquez-la envoyée quand vous l'avez transmise."
                    ]
                )
                helpCard(
                    title: "Transformer un devis",
                    steps: [
                        "Ouvrez le devis accepté.",
                        "Touchez « Transformer en facture ».",
                        "Un nouveau numéro est attribué, le devis est conservé."
                    ]
                )
                helpCard(
                    title: "Suivre les paiements",
                    steps: [
                        "Sur une facture, touchez « Enregistrer un paiement ».",
                        "Un paiement partiel passe la facture en « Partiel ».",
                        "Le statut devient « Payée » quand le solde est atteint."
                    ]
                )
                helpCard(
                    title: "Relancer un client",
                    steps: [
                        "Une facture dépassée passe automatiquement « En retard ».",
                        "Touchez « Envoyer une relance » et choisissez le niveau.",
                        "Le message est prêt, vous gardez la main sur l'envoi."
                    ]
                )

                SupportContactCard()
            }
            .padding(.horizontal, Theme.hMargin)
            .padding(.bottom, 28)
        }
        .canvasBackground()
        .navigationTitle("Aide")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
    }

    private func helpCard(title: String, steps: [String]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Theme.ink)
            ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                HStack(alignment: .top, spacing: 10) {
                    Text("\(index + 1)")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(Theme.emerald)
                        .frame(width: 22, height: 22)
                        .background(Theme.emeraldTint, in: .circle)
                    Text(step)
                        .font(.system(size: 14))
                        .foregroundStyle(Theme.inkSecondary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }
}

/// In-app support contact. Available without a network connection so users can
/// always reach a human, even if the website is unavailable.
struct SupportContactCard: View {
    static let supportEmail = "support@pilote.app"

    private var versionLine: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
        return "Pilote \(version) (\(build)) · iOS \(UIDevice.current.systemVersion)"
    }

    private var mailURL: URL? {
        var components = URLComponents()
        components.scheme = "mailto"
        components.path = Self.supportEmail
        components.queryItems = [
            URLQueryItem(name: "subject", value: "Assistance Pilote"),
            URLQueryItem(name: "body", value: "\n\n—\n\(versionLine)")
        ]
        return components.url
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Une question ?")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Theme.ink)
            Text("Écrivez-nous, nous répondons à l'adresse depuis laquelle vous écrivez. Votre version et votre modèle d'iPhone sont ajoutés automatiquement au message.")
                .font(.system(size: 14))
                .foregroundStyle(Theme.inkSecondary)

            if let mailURL {
                Link(destination: mailURL) {
                    HStack(spacing: 8) {
                        Image(systemName: "envelope")
                            .font(.system(size: 14, weight: .semibold))
                        Text(Self.supportEmail)
                            .font(.system(size: 15, weight: .semibold))
                    }
                    .foregroundStyle(Theme.canvas)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .background(Theme.emerald, in: .rect(cornerRadius: 14))
                }
                .accessibilityLabel("Écrire à l'assistance")
            }

            Link(destination: URL(string: "\(LegalLink.baseURL)/support")!) {
                Text("Consulter la page d'assistance en ligne")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Theme.emerald)
            }

            Text(versionLine)
                .font(.system(size: 11))
                .foregroundStyle(Theme.inkTertiary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }
}

/// Public legal and support pages, required for App Store review and reachable
/// without an account.
struct LegalLink: Identifiable {
    let id: String
    let title: String
    let symbol: String
    let url: URL

    static let baseURL = "https://ahq0qiie0g6jq3ag7c53x-web.rork.live"

    static let all: [LegalLink] = [
        LegalLink(id: "support", title: "Assistance", symbol: "lifepreserver", url: URL(string: "\(baseURL)/support")!),
        LegalLink(id: "privacy", title: "Politique de confidentialité", symbol: "hand.raised", url: URL(string: "\(baseURL)/privacy")!),
        LegalLink(id: "terms", title: "Conditions d'utilisation", symbol: "doc.plaintext", url: URL(string: "\(baseURL)/terms")!),
        LegalLink(id: "choices", title: "Gérer mes données", symbol: "slider.horizontal.3", url: URL(string: "\(baseURL)/privacy-choices")!)
    ]
}

struct AboutView: View {
    private var version: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
        return "\(version) (\(build))"
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                VStack(spacing: 10) {
                    Text("Pilote")
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                        .foregroundStyle(Theme.emerald)
                    Text("Devis, factures, paiements et trésorerie au même endroit.")
                        .font(.system(size: 14))
                        .foregroundStyle(Theme.inkSecondary)
                        .multilineTextAlignment(.center)
                    Text("Version \(version)")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.inkTertiary)
                }
                .frame(maxWidth: .infinity)
                .cardSurface(padding: 22)

                VStack(alignment: .leading, spacing: 10) {
                    SectionHeaderLabel(title: "Notre principe")
                    Text("Vous créez vos documents, l'application comprend ce qui se passe, et tout le reste devient progressivement automatique. Pilote ne remplace pas votre comptable et ne fournit aucun conseil fiscal.")
                        .font(.system(size: 14))
                        .foregroundStyle(Theme.inkSecondary)
                }
                .cardSurface()

                VStack(spacing: 0) {
                    ForEach(LegalLink.all) { link in
                        Link(destination: link.url) {
                            SettingsRow(symbol: link.symbol, title: link.title)
                        }
                    }
                }
                .background(Theme.surface, in: .rect(cornerRadius: Theme.cardRadius))

                Text("Pilote conserve vos données sur cet iPhone. Aucune publicité, aucun traceur.")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.inkTertiary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 12)
            }
            .padding(.horizontal, Theme.hMargin)
            .padding(.bottom, 28)
        }
        .canvasBackground()
        .navigationTitle("À propos")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
    }
}
