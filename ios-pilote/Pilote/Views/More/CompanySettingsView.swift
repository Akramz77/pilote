import PhotosUI
import SwiftData
import SwiftUI

struct CompanySettingsView: View {
    let company: Company

    @Environment(AppState.self) private var appState
    @State private var tradeName = ""
    @State private var legalName = ""
    @State private var businessType: BusinessType = .microEntreprise
    @State private var siren = ""
    @State private var siret = ""
    @State private var vatNumber = ""
    @State private var addressLine = ""
    @State private var postalCode = ""
    @State private var city = ""
    @State private var country = ""
    @State private var email = ""
    @State private var phone = ""
    @State private var website = ""
    @State private var logoItem: PhotosPickerItem?
    @State private var logoData: Data?
    @State private var savedAt: Date?

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                HStack(spacing: 14) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 14).fill(Theme.emeraldTint).frame(width: 64, height: 64)
                        if let logoData, let image = UIImage(data: logoData) {
                            Image(uiImage: image).resizable().scaledToFit().frame(width: 52, height: 52)
                        } else {
                            Image(systemName: "photo").font(.system(size: 20)).foregroundStyle(Theme.emerald)
                        }
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Logo").font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.ink)
                        Text("Affiché sur vos documents").font(.system(size: 13)).foregroundStyle(Theme.inkSecondary)
                    }
                    Spacer()
                    PhotosPicker(selection: $logoItem, matching: .images) {
                        Text(logoData == nil ? "Ajouter" : "Changer")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Theme.emerald)
                    }
                }
                .cardSurface()

                VStack(spacing: 14) {
                    FormTextField(title: "Nom commercial", text: $tradeName)
                    FormTextField(title: "Raison sociale", text: $legalName)
                    VStack(alignment: .leading, spacing: 5) {
                        Text("Forme juridique")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Theme.inkSecondary)
                        Picker("Forme", selection: $businessType) {
                            ForEach(BusinessType.allCases) { type in
                                Text(type.label).tag(type)
                            }
                        }
                        .pickerStyle(.menu)
                        .tint(Theme.ink)
                    }
                }
                .cardSurface()

                VStack(spacing: 14) {
                    HStack(spacing: 12) {
                        FormTextField(title: "SIREN", text: $siren, keyboard: .numbersAndPunctuation)
                        FormTextField(title: "SIRET", text: $siret, keyboard: .numbersAndPunctuation)
                    }
                    FormTextField(title: "N° de TVA", text: $vatNumber, autocapitalization: .characters)
                }
                .cardSurface()

                VStack(spacing: 14) {
                    FormTextField(title: "Adresse", text: $addressLine)
                    HStack(spacing: 12) {
                        FormTextField(title: "Code postal", text: $postalCode, keyboard: .numbersAndPunctuation)
                        FormTextField(title: "Ville", text: $city)
                    }
                    FormTextField(title: "Pays", text: $country)
                }
                .cardSurface()

                VStack(spacing: 14) {
                    FormTextField(title: "E-mail", text: $email, contentType: .emailAddress, keyboard: .emailAddress)
                    FormTextField(title: "Téléphone", text: $phone, keyboard: .phonePad)
                    FormTextField(title: "Site internet", text: $website, keyboard: .URL)
                }
                .cardSurface()

                if let savedAt {
                    InfoNote(text: "Enregistré \(Formatters.relative(savedAt)).", symbol: "checkmark.circle")
                }
            }
            .padding(.horizontal, Theme.hMargin)
            .padding(.bottom, 28)
        }
        .canvasBackground()
        .navigationTitle("Mon entreprise")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Enregistrer") { save() }.fontWeight(.semibold)
            }
        }
        .onAppear(perform: load)
        .task(id: logoItem) {
            guard let logoItem else { return }
            if let data = try? await logoItem.loadTransferable(type: Data.self) {
                logoData = data
            }
        }
    }

    private func load() {
        tradeName = company.tradeName
        legalName = company.legalName
        businessType = company.businessType
        siren = company.siren
        siret = company.siret
        vatNumber = company.vatNumber
        addressLine = company.addressLine
        postalCode = company.postalCode
        city = company.city
        country = company.country
        email = company.email
        phone = company.phone
        website = company.website
        logoData = company.logoData
    }

    private func save() {
        company.tradeName = tradeName
        company.legalName = legalName
        company.businessType = businessType
        company.siren = siren
        company.siret = siret
        company.vatNumber = vatNumber
        company.addressLine = addressLine
        company.postalCode = postalCode
        company.city = city
        company.country = country
        company.email = email
        company.phone = phone
        company.website = website
        company.logoData = logoData
        appState.audit(.companyUpdated, entityType: "Company", entityID: company.id, entityLabel: company.displayName)
        appState.save()
        savedAt = Date()
    }
}

struct BankDetailsView: View {
    let company: Company
    @Environment(AppState.self) private var appState
    @State private var bankName = ""
    @State private var iban = ""
    @State private var bic = ""
    @State private var terms = ""
    @State private var footer = ""

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                VStack(spacing: 14) {
                    FormTextField(title: "Banque", text: $bankName)
                    FormTextField(title: "IBAN", text: $iban, autocapitalization: .characters)
                    FormTextField(title: "BIC", text: $bic, autocapitalization: .characters)
                }
                .cardSurface()

                VStack(alignment: .leading, spacing: 8) {
                    Text("Conditions de règlement")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Theme.inkSecondary)
                    TextField("Mentions", text: $terms, axis: .vertical)
                        .lineLimit(3...8)
                        .font(.system(size: 15))
                }
                .cardSurface()

                VStack(alignment: .leading, spacing: 8) {
                    Text("Pied de page des documents")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Theme.inkSecondary)
                    TextField("Mentions légales", text: $footer, axis: .vertical)
                        .lineLimit(2...5)
                        .font(.system(size: 15))
                }
                .cardSurface()

                InfoNote(text: "Ces informations apparaissent dans le bloc « Règlement » de vos factures.")
            }
            .padding(.horizontal, Theme.hMargin)
            .padding(.bottom, 28)
        }
        .canvasBackground()
        .navigationTitle("Coordonnées bancaires")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Enregistrer") {
                    company.bankName = bankName
                    company.iban = iban
                    company.bic = bic
                    company.paymentTermsText = terms
                    company.documentFooter = footer
                    appState.audit(.companyUpdated, entityType: "Company", entityID: company.id, entityLabel: "Coordonnées bancaires")
                    appState.save()
                }
                .fontWeight(.semibold)
            }
        }
        .onAppear {
            bankName = company.bankName
            iban = company.iban
            bic = company.bic
            terms = company.paymentTermsText
            footer = company.documentFooter
        }
    }
}

struct NumberingView: View {
    let company: Company
    @Environment(AppState.self) private var appState
    @State private var invoicePrefix = "F"
    @State private var quotePrefix = "D"
    @State private var padding = 4

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                VStack(spacing: 14) {
                    FormTextField(title: "Préfixe des factures", text: $invoicePrefix, autocapitalization: .characters)
                    FormTextField(title: "Préfixe des devis", text: $quotePrefix, autocapitalization: .characters)
                    VStack(alignment: .leading, spacing: 5) {
                        Text("Longueur du compteur")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Theme.inkSecondary)
                        Stepper("\(padding) chiffres", value: $padding, in: 2...6)
                    }
                }
                .cardSurface()

                VStack(alignment: .leading, spacing: 10) {
                    Text("Aperçu")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Theme.inkSecondary)
                    HStack(spacing: 16) {
                        Label(NumberingService.preview(prefix: invoicePrefix, padding: padding, counter: company.invoiceCounter + 1), systemImage: "doc.text")
                        Label(NumberingService.preview(prefix: quotePrefix, padding: padding, counter: company.quoteCounter + 1), systemImage: "doc.plaintext")
                    }
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .cardSurface()

                InfoNote(
                    text: "Les numéros déjà attribués ne sont jamais modifiés. La base de données garantit l'unicité de chaque numéro de facture.",
                    symbol: "lock"
                )
            }
            .padding(.horizontal, Theme.hMargin)
            .padding(.bottom, 28)
        }
        .canvasBackground()
        .navigationTitle("Numérotation")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Enregistrer") {
                    company.invoicePrefix = invoicePrefix.isEmpty ? "F" : invoicePrefix
                    company.quotePrefix = quotePrefix.isEmpty ? "D" : quotePrefix
                    company.numberPadding = padding
                    appState.audit(.companyUpdated, entityType: "Company", entityID: company.id, entityLabel: "Numérotation")
                    appState.save()
                }
                .fontWeight(.semibold)
            }
        }
        .onAppear {
            invoicePrefix = company.invoicePrefix
            quotePrefix = company.quotePrefix
            padding = company.numberPadding
        }
    }
}

struct VATSettingsView: View {
    let company: Company
    @Environment(AppState.self) private var appState
    @State private var mode: VATMode = .undecided
    @State private var defaultRate: Decimal = 20
    @State private var vatNumber = ""

    private let rates: [Decimal] = [20, 10, 5.5, 2.1]

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                VStack(spacing: 10) {
                    ForEach(VATMode.allCases, id: \.rawValue) { option in
                        SelectableRow(title: option.label, isSelected: mode == option) {
                            withAnimation { mode = option }
                        }
                    }
                }

                if mode == .charged {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Taux par défaut")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Theme.inkSecondary)
                        HStack(spacing: 8) {
                            ForEach(rates, id: \.self) { rate in
                                Button {
                                    defaultRate = rate
                                } label: {
                                    Text(Formatters.percent(rate))
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundStyle(defaultRate == rate ? .white : Theme.ink)
                                        .frame(maxWidth: .infinity, minHeight: 44)
                                        .background(defaultRate == rate ? Theme.emerald : Theme.slateTint, in: .rect(cornerRadius: 12))
                                }
                            }
                        }
                        FormTextField(title: "N° de TVA intracommunautaire", text: $vatNumber, autocapitalization: .characters)
                    }
                    .cardSurface()
                }

                InfoNote(text: "Pilote n'apporte aucun conseil fiscal. Vérifiez votre régime auprès de votre comptable ou de l'administration.")
            }
            .padding(.horizontal, Theme.hMargin)
            .padding(.bottom, 28)
        }
        .canvasBackground()
        .navigationTitle("TVA")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Enregistrer") {
                    company.vatMode = mode
                    company.defaultVATRate = mode == .charged ? defaultRate : 0
                    company.vatNumber = vatNumber
                    appState.audit(.companyUpdated, entityType: "Company", entityID: company.id, entityLabel: "TVA")
                    appState.save()
                }
                .fontWeight(.semibold)
            }
        }
        .onAppear {
            mode = company.vatMode
            defaultRate = company.defaultVATRate == 0 ? 20 : company.defaultVATRate
            vatNumber = company.vatNumber
        }
    }
}

struct TemplatesView: View {
    let company: Company
    @Environment(AppState.self) private var appState
    @State private var selection: DocumentTemplate = .premium
    @State private var previewData: Data?

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                ForEach(DocumentTemplate.allCases) { template in
                    Button {
                        selection = template
                    } label: {
                        HStack(alignment: .top, spacing: 14) {
                            TemplateThumbnail(template: template)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(template.label)
                                    .font(.system(size: 17, weight: .semibold))
                                    .foregroundStyle(Theme.ink)
                                Text(template.summary)
                                    .font(.system(size: 13))
                                    .foregroundStyle(Theme.inkSecondary)
                                    .multilineTextAlignment(.leading)
                            }
                            Spacer()
                            Image(systemName: selection == template ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 20))
                                .foregroundStyle(selection == template ? Theme.emerald : Theme.separator)
                        }
                        .cardSurface()
                    }
                    .buttonStyle(.plain)
                }

                Button("Aperçu du modèle") { preview() }
                    .buttonStyle(SecondaryButtonStyle())
            }
            .padding(.horizontal, Theme.hMargin)
            .padding(.bottom, 28)
        }
        .canvasBackground()
        .navigationTitle("Modèles")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Enregistrer") {
                    company.defaultTemplate = selection
                    appState.audit(.companyUpdated, entityType: "Company", entityID: company.id, entityLabel: "Modèle \(selection.label)")
                    appState.save()
                }
                .fontWeight(.semibold)
            }
        }
        .sheet(item: Binding(
            get: { previewData.map { PDFPayload(data: $0) } },
            set: { if $0 == nil { previewData = nil } }
        )) { payload in
            DocumentPDFScreen(title: "Aperçu", fileName: "apercu-modele", pdfData: payload.data)
        }
        .onAppear { selection = company.defaultTemplate }
    }

    /// Renders a sample document so the user sees the template before choosing.
    private func preview() {
        let sample = PDFDocumentData(
            kindTitle: "FACTURE",
            number: NumberingService.preview(prefix: company.invoicePrefix, padding: company.numberPadding),
            template: selection,
            issuer: PDFDocumentData.Party(name: company.displayName.isEmpty ? "Mon entreprise" : company.displayName, lines: company.fullAddress.split(separator: "\n").map(String.init)),
            recipient: PDFDocumentData.Party(name: "Client exemple", lines: ["10 rue de la Paix", "75002 Paris"]),
            issueDateLabel: Formatters.dayMonthYear(Date()),
            dueDateLabel: Formatters.dayMonthYear(Calendar.current.date(byAdding: .day, value: company.defaultPaymentTermDays, to: Date()) ?? Date()),
            dueDateCaption: "Échéance",
            lines: [
                PDFDocumentData.Line(title: "Prestation de conseil", quantity: "2 jour", unitPrice: "700,00 €", vatRate: "20 %", total: "1 400,00 €"),
                PDFDocumentData.Line(title: "Direction artistique", quantity: "1 forfait", unitPrice: "650,00 €", vatRate: "20 %", total: "650,00 €")
            ],
            showsVAT: company.chargesVAT,
            totalHT: "2 050,00 €",
            discount: nil,
            vatBreakdown: [("TVA 20 %", "410,00 €")],
            totalTTC: company.chargesVAT ? "2 460,00 €" : "2 050,00 €",
            alreadyPaid: nil,
            remaining: nil,
            notes: "Exemple de document — aucune donnée réelle.",
            paymentInfo: company.iban.isEmpty ? [] : ["IBAN : \(company.iban)"],
            legalNotice: company.paymentTermsText,
            footer: company.documentFooter,
            logo: company.logoData.flatMap { UIImage(data: $0) },
            accentColor: UIColor(hex: 0x0E6F5C)
        )
        previewData = PDFService.render(sample)
    }
}

private struct TemplateThumbnail: View {
    let template: DocumentTemplate

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            if template == .premium {
                RoundedRectangle(cornerRadius: 3).fill(Theme.emerald).frame(height: 14)
            } else {
                RoundedRectangle(cornerRadius: 2).fill(Theme.ink.opacity(0.7)).frame(width: 26, height: 5)
                if template == .classic {
                    Rectangle().fill(Theme.emerald).frame(height: 2)
                }
            }
            ForEach(0..<4, id: \.self) { index in
                RoundedRectangle(cornerRadius: 2)
                    .fill(Theme.separator)
                    .frame(width: index == 3 ? 24 : 44, height: 4)
            }
            Spacer(minLength: 0)
        }
        .padding(8)
        .frame(width: 60, height: 78, alignment: .topLeading)
        .background(Color.white, in: .rect(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Theme.separator, lineWidth: 1))
        .accessibilityHidden(true)
    }
}
