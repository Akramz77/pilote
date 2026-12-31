import SwiftData
import SwiftUI

struct CustomerEditorView: View {
    let customer: Customer?
    let company: Company
    var onSave: ((Customer) -> Void)?

    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var kind: CustomerKind = .business
    @State private var name = ""
    @State private var companyName = ""
    @State private var email = ""
    @State private var phone = ""
    @State private var addressLine = ""
    @State private var postalCode = ""
    @State private var city = ""
    @State private var country = "France"
    @State private var siren = ""
    @State private var siret = ""
    @State private var vatNumber = ""
    @State private var notes = ""
    @State private var errorMessage: String?

    private var isValid: Bool {
        let hasName = !name.trimmingCharacters(in: .whitespaces).isEmpty || !companyName.trimmingCharacters(in: .whitespaces).isEmpty
        let emailIsValid = email.isEmpty || LocalAuthService.isValidEmail(email)
        return hasName && emailIsValid
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    Picker("Type", selection: $kind) {
                        ForEach(CustomerKind.allCases) { option in
                            Text(option.label).tag(option)
                        }
                    }
                    .pickerStyle(.segmented)

                    VStack(spacing: 14) {
                        if kind == .business {
                            FormTextField(title: "Raison sociale", text: $companyName, contentType: .organizationName)
                            FormTextField(title: "Contact", text: $name, contentType: .name)
                        } else {
                            FormTextField(title: "Nom et prénom", text: $name, contentType: .name)
                        }
                        FormTextField(title: "E-mail", text: $email, contentType: .emailAddress, keyboard: .emailAddress)
                        FormTextField(title: "Téléphone", text: $phone, contentType: .telephoneNumber, keyboard: .phonePad)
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

                    if kind == .business {
                        VStack(spacing: 14) {
                            HStack(spacing: 12) {
                                FormTextField(title: "SIREN", text: $siren, keyboard: .numbersAndPunctuation)
                                FormTextField(title: "SIRET", text: $siret, keyboard: .numbersAndPunctuation)
                            }
                            FormTextField(title: "N° de TVA", text: $vatNumber, autocapitalization: .characters)
                        }
                        .cardSurface()
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Notes")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Theme.inkSecondary)
                        TextField("Informations utiles", text: $notes, axis: .vertical)
                            .lineLimit(2...6)
                            .font(.system(size: 15))
                    }
                    .cardSurface()

                    if let errorMessage {
                        InlineErrorView(message: errorMessage)
                    }
                }
                .padding(.horizontal, Theme.hMargin)
                .padding(.bottom, 28)
            }
            .canvasBackground()
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(customer == nil ? "Nouveau client" : "Modifier le client")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer") { save() }
                        .fontWeight(.semibold)
                        .disabled(!isValid)
                }
            }
            .onAppear(perform: load)
        }
    }

    private func load() {
        guard let customer else { return }
        kind = customer.kind
        name = customer.name
        companyName = customer.companyName
        email = customer.email
        phone = customer.phone
        addressLine = customer.addressLine
        postalCode = customer.postalCode
        city = customer.city
        country = customer.country
        siren = customer.siren
        siret = customer.siret
        vatNumber = customer.vatNumber
        notes = customer.notes
    }

    private func save() {
        guard isValid else {
            errorMessage = "Vérifiez le nom et l'adresse e-mail."
            return
        }
        let target = customer ?? Customer(companyID: company.id)
        target.kind = kind
        target.name = name.trimmingCharacters(in: .whitespaces)
        target.companyName = companyName.trimmingCharacters(in: .whitespaces)
        target.email = email.trimmingCharacters(in: .whitespaces).lowercased()
        target.phone = phone
        target.addressLine = addressLine
        target.postalCode = postalCode
        target.city = city
        target.country = country
        target.siren = siren
        target.siret = siret
        target.vatNumber = vatNumber
        target.notes = notes

        if customer == nil {
            modelContext.insert(target)
            appState.audit(.customerCreated, entityType: "Customer", entityID: target.id, entityLabel: target.displayName)
            AnalyticsService.shared.track(.customerCreated)
        } else {
            appState.audit(.customerUpdated, entityType: "Customer", entityID: target.id, entityLabel: target.displayName)
        }

        do {
            try modelContext.save()
            onSave?(target)
            dismiss()
        } catch {
            errorMessage = "Le client n'a pas pu être enregistré."
            print("[CustomerEditor] save failed: \(error.localizedDescription)")
        }
    }
}
