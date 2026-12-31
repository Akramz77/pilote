import PhotosUI
import SwiftUI

/// Steps 2 → 5 of the onboarding: business type, identity, VAT and invoicing
/// preferences. Everything written here is real company configuration used by
/// documents, PDFs and numbering.
struct OnboardingFlowView: View {
    @Environment(AppState.self) private var appState

    @State private var step: Int = 0
    @State private var businessType: BusinessType = .microEntreprise
    @State private var tradeName: String = ""
    @State private var legalName: String = ""
    @State private var siren: String = ""
    @State private var siret: String = ""
    @State private var addressLine: String = ""
    @State private var postalCode: String = ""
    @State private var city: String = ""
    @State private var country: String = "France"
    @State private var email: String = ""
    @State private var phone: String = ""
    @State private var website: String = ""
    @State private var vatNumber: String = ""
    @State private var vatMode: VATMode = .undecided
    @State private var defaultVATRate: Decimal = 20
    @State private var paymentTermDays: Int = 30
    @State private var customTermDays: String = ""
    @State private var logoItem: PhotosPickerItem?
    @State private var logoData: Data?

    private let totalSteps = 4

    var body: some View {
        VStack(spacing: 0) {
            header

            TabView(selection: $step) {
                businessTypeStep.tag(0)
                identityStep.tag(1)
                vatStep.tag(2)
                invoicingStep.tag(3)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .animation(.easeInOut(duration: 0.25), value: step)

            footer
        }
        .canvasBackground()
        .onAppear(perform: loadExistingValues)
        .task(id: logoItem) {
            guard let logoItem else { return }
            if let data = try? await logoItem.loadTransferable(type: Data.self) {
                logoData = data
            }
        }
    }

    // MARK: - Chrome

    private var header: some View {
        VStack(spacing: 14) {
            HStack {
                if step > 0 {
                    Button {
                        withAnimation { step -= 1 }
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(Theme.ink)
                            .frame(width: 44, height: 44)
                            .background(Theme.surface, in: .circle)
                    }
                    .accessibilityLabel("Étape précédente")
                }
                Spacer()
                Text("Étape \(step + 1) sur \(totalSteps)")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Theme.inkSecondary)
            }

            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.separator)
                    Capsule()
                        .fill(Theme.emerald)
                        .frame(width: geometry.size.width * CGFloat(step + 1) / CGFloat(totalSteps))
                        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: step)
                }
            }
            .frame(height: 4)
        }
        .padding(.horizontal, Theme.hMargin)
        .padding(.top, 8)
    }

    private var footer: some View {
        VStack(spacing: 10) {
            Button(step == totalSteps - 1 ? "Terminer" : "Continuer") {
                advance()
            }
            .buttonStyle(PrimaryButtonStyle(isEnabled: canContinue))
            .disabled(!canContinue)

            if step == 1 {
                Text("Ces informations apparaîtront sur vos devis et factures.")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.inkTertiary)
            }
        }
        .padding(.horizontal, Theme.hMargin)
        .padding(.bottom, 8)
    }

    // MARK: - Steps

    private var businessTypeStep: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                StepTitle(title: "Quelle est la forme de votre activité ?", subtitle: "Cela nous aide à adapter vos documents.")
                VStack(spacing: 10) {
                    ForEach(BusinessType.allCases) { type in
                        SelectableRow(title: type.label, isSelected: businessType == type) {
                            businessType = type
                        }
                    }
                }
            }
            .padding(Theme.hMargin)
        }
    }

    private var identityStep: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                StepTitle(title: "Votre entreprise", subtitle: "Le minimum pour émettre des documents conformes.")

                VStack(spacing: 14) {
                    FormTextField(title: "Nom commercial", text: $tradeName, contentType: .organizationName)
                    FormTextField(title: "Raison sociale", text: $legalName, contentType: .organizationName)
                    HStack(spacing: 12) {
                        FormTextField(title: "SIREN", text: $siren, keyboard: .numbersAndPunctuation)
                        FormTextField(title: "SIRET", text: $siret, keyboard: .numbersAndPunctuation)
                    }
                }
                .cardSurface()

                VStack(spacing: 14) {
                    FormTextField(title: "Adresse", text: $addressLine, contentType: .fullStreetAddress)
                    HStack(spacing: 12) {
                        FormTextField(title: "Code postal", text: $postalCode, contentType: .postalCode, keyboard: .numbersAndPunctuation)
                        FormTextField(title: "Ville", text: $city, contentType: .addressCity)
                    }
                    FormTextField(title: "Pays", text: $country, contentType: .countryName)
                }
                .cardSurface()

                VStack(spacing: 14) {
                    FormTextField(title: "E-mail", text: $email, contentType: .emailAddress, keyboard: .emailAddress)
                    FormTextField(title: "Téléphone", text: $phone, contentType: .telephoneNumber, keyboard: .phonePad)
                    FormTextField(title: "Site internet", text: $website, contentType: .URL, keyboard: .URL)
                }
                .cardSurface()

                logoPicker
            }
            .padding(Theme.hMargin)
        }
    }

    private var logoPicker: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 14)
                    .fill(Theme.emeraldTint)
                    .frame(width: 64, height: 64)
                if let logoData, let image = UIImage(data: logoData) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 52, height: 52)
                } else {
                    Image(systemName: "photo")
                        .font(.system(size: 20))
                        .foregroundStyle(Theme.emerald)
                }
            }
            VStack(alignment: .leading, spacing: 3) {
                Text("Logo").font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.ink)
                Text("Affiché en haut de vos documents.").font(.system(size: 13)).foregroundStyle(Theme.inkSecondary)
            }
            Spacer()
            PhotosPicker(selection: $logoItem, matching: .images) {
                Text(logoData == nil ? "Ajouter" : "Changer")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.emerald)
            }
        }
        .cardSurface()
    }

    private var vatStep: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                StepTitle(title: "Facturez-vous la TVA ?", subtitle: "Vous pourrez modifier ce réglage à tout moment.")

                VStack(spacing: 10) {
                    ForEach(VATMode.allCases, id: \.rawValue) { mode in
                        SelectableRow(title: mode.label, isSelected: vatMode == mode) {
                            withAnimation { vatMode = mode }
                        }
                    }
                }

                if vatMode == .charged {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Taux appliqué par défaut")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Theme.ink)
                        HStack(spacing: 8) {
                            ForEach([Decimal(20), 10, 5.5, 2.1], id: \.self) { rate in
                                Button {
                                    defaultVATRate = rate
                                } label: {
                                    Text(Formatters.percent(rate))
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundStyle(defaultVATRate == rate ? .white : Theme.ink)
                                        .frame(maxWidth: .infinity, minHeight: 44)
                                        .background(defaultVATRate == rate ? Theme.emerald : Theme.surface, in: .rect(cornerRadius: 12))
                                }
                            }
                        }
                        FormTextField(title: "N° de TVA intracommunautaire", text: $vatNumber, autocapitalization: .characters)
                    }
                    .cardSurface()
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }

                if vatMode == .undecided {
                    InfoNote(text: "Pas de souci : nous préparerons vos documents sans TVA. Vous pourrez l'activer plus tard dans Plus › TVA.")
                }

                InfoNote(text: "Pilote ne fournit pas de conseil fiscal. En cas de doute, rapprochez-vous de votre comptable.")
            }
            .padding(Theme.hMargin)
        }
    }

    private var invoicingStep: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                StepTitle(title: "Vos conditions de paiement", subtitle: "Le délai appliqué par défaut à vos factures.")

                VStack(spacing: 10) {
                    ForEach(PaymentTermOption.allCases) { option in
                        SelectableRow(title: option.label, isSelected: paymentTermDays == option.days && option != .custom) {
                            if option == .custom {
                                paymentTermDays = Int(customTermDays) ?? 45
                            } else {
                                paymentTermDays = option.days
                                customTermDays = ""
                            }
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Délai personnalisé")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Theme.inkSecondary)
                    HStack {
                        TextField("Nombre de jours", text: $customTermDays)
                            .keyboardType(.numberPad)
                            .font(.system(size: 16))
                        Text("jours").foregroundStyle(Theme.inkSecondary)
                    }
                    .onChange(of: customTermDays) { _, newValue in
                        if let days = Int(newValue), days > 0 { paymentTermDays = days }
                    }
                }
                .cardSurface()

                VStack(alignment: .leading, spacing: 6) {
                    Text("Aperçu de votre numérotation")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Theme.inkSecondary)
                    HStack(spacing: 16) {
                        Label(NumberingService.preview(prefix: "F", padding: 4), systemImage: "doc.text")
                        Label(NumberingService.preview(prefix: "D", padding: 4), systemImage: "doc.plaintext")
                    }
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                }
                .cardSurface()
            }
            .padding(Theme.hMargin)
        }
    }

    // MARK: - Logic

    private var canContinue: Bool {
        switch step {
        case 1: !tradeName.trimmingCharacters(in: .whitespaces).isEmpty
        case 2: vatMode != .charged || defaultVATRate > 0
        default: true
        }
    }

    private func loadExistingValues() {
        guard let company = appState.activeCompany else { return }
        businessType = company.businessType
        tradeName = company.tradeName
        legalName = company.legalName
        siren = company.siren
        siret = company.siret
        addressLine = company.addressLine
        postalCode = company.postalCode
        city = company.city
        country = company.country
        email = company.email.isEmpty ? (appState.currentUser?.email ?? "") : company.email
        phone = company.phone
        website = company.website
        vatNumber = company.vatNumber
        vatMode = company.vatMode
        defaultVATRate = company.defaultVATRate
        paymentTermDays = company.defaultPaymentTermDays
        logoData = company.logoData
    }

    private func advance() {
        if step < totalSteps - 1 {
            withAnimation { step += 1 }
            return
        }
        persist()
        appState.completeOnboarding()
    }

    private func persist() {
        guard let company = appState.activeCompany else { return }
        company.businessType = businessType
        company.tradeName = tradeName.trimmingCharacters(in: .whitespaces)
        company.legalName = legalName.isEmpty ? company.tradeName : legalName
        company.siren = siren
        company.siret = siret
        company.addressLine = addressLine
        company.postalCode = postalCode
        company.city = city
        company.country = country
        company.email = email
        company.phone = phone
        company.website = website
        company.vatNumber = vatNumber
        company.vatMode = vatMode
        company.defaultVATRate = vatMode == .charged ? defaultVATRate : 0
        company.defaultPaymentTermDays = paymentTermDays
        company.logoData = logoData
        if company.documentFooter.isEmpty {
            company.documentFooter = [company.legalName, siret.isEmpty ? nil : "SIRET \(siret)", vatNumber.isEmpty ? nil : "TVA \(vatNumber)"]
                .compactMap { $0 }
                .joined(separator: " · ")
        }
        appState.audit(.companyUpdated, entityType: "Company", entityID: company.id, entityLabel: company.displayName, metadata: "configuration initiale")
        appState.save()
    }
}

// MARK: - Small building blocks

private enum PaymentTermOption: String, CaseIterable, Identifiable {
    case immediate, sevenDays, fifteenDays, thirtyDays, fortyFiveDays, sixtyDays, custom

    var id: String { rawValue }

    var days: Int {
        switch self {
        case .immediate: 0
        case .sevenDays: 7
        case .fifteenDays: 15
        case .thirtyDays: 30
        case .fortyFiveDays: 45
        case .sixtyDays: 60
        case .custom: -1
        }
    }

    var label: String {
        switch self {
        case .immediate: "Paiement immédiat"
        case .sevenDays: "7 jours"
        case .fifteenDays: "15 jours"
        case .thirtyDays: "30 jours"
        case .fortyFiveDays: "45 jours"
        case .sixtyDays: "60 jours"
        case .custom: "Personnalisé"
        }
    }
}

struct StepTitle: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(Theme.ink)
            Text(subtitle)
                .font(.system(size: 15))
                .foregroundStyle(Theme.inkSecondary)
        }
        .padding(.top, 8)
    }
}

struct SelectableRow: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack {
                Text(title)
                    .font(.system(size: 16, weight: isSelected ? .semibold : .regular))
                    .foregroundStyle(Theme.ink)
                Spacer()
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 20))
                    .foregroundStyle(isSelected ? Theme.emerald : Theme.separator)
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 56)
            .background(Theme.surface, in: .rect(cornerRadius: 14))
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .stroke(isSelected ? Theme.emerald.opacity(0.5) : .clear, lineWidth: 1.5)
            )
        }
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}

struct InfoNote: View {
    let text: String
    var symbol: String = "info.circle"

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 14))
                .foregroundStyle(Theme.brass)
            Text(text)
                .font(.system(size: 13))
                .foregroundStyle(Theme.inkSecondary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.brassTint.opacity(0.6), in: .rect(cornerRadius: 14))
    }
}
