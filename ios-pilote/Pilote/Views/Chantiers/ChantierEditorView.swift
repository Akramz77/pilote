import SwiftData
import SwiftUI

/// Create or edit a chantier, including its lots and schedule.
struct ChantierEditorView: View {
    let chantier: Chantier?
    let company: Company

    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var name = ""
    @State private var customer: Customer?
    @State private var address = ""
    @State private var city = ""
    @State private var budget = ""
    @State private var notes = ""
    @State private var startDate = Date()
    @State private var plannedEndDate = Date()
    @State private var status: ChantierStatus = .inProgress
    @State private var lotNamesText = ""
    @State private var didLoad = false

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    VStack(spacing: 12) {
                        TextField("Nom du chantier (ex. Résidence Les Acacias)", text: $name)
                            .font(.system(size: 16, weight: .medium))
                        Divider().background(Theme.separator)
                        CustomerPickerField(company: company, selection: $customer)
                    }
                    .cardSurface()

                    VStack(spacing: 12) {
                        TextField("Adresse", text: $address)
                            .font(.system(size: 15))
                        Divider().background(Theme.separator)
                        TextField("Ville", text: $city)
                            .font(.system(size: 15))
                        Divider().background(Theme.separator)
                        HStack {
                            Text("Budget HT")
                                .font(.system(size: 14))
                                .foregroundStyle(Theme.inkSecondary)
                            Spacer()
                            TextField("0", text: $budget)
                                .font(.system(size: 15, weight: .medium))
                                .multilineTextAlignment(.trailing)
                                .keyboardType(.decimalPad)
                                .frame(width: 130)
                        }
                    }
                    .cardSurface()

                    VStack(spacing: 12) {
                        DatePicker("Début", selection: $startDate, displayedComponents: .date)
                        Divider().background(Theme.separator)
                        DatePicker("Fin prévue", selection: $plannedEndDate, in: startDate..., displayedComponents: .date)
                        if chantier != nil {
                            Divider().background(Theme.separator)
                            Picker("Statut", selection: $status) {
                                ForEach(ChantierStatus.allCases) { status in
                                    Text(status.label).tag(status)
                                }
                            }
                        }
                    }
                    .cardSurface()
                    .environment(\.locale, Formatters.locale)

                    if chantier == nil {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Lots")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(Theme.inkSecondary)
                            TextField(
                                "Un lot par ligne :\nGros œuvre\nFaçade / ITE\nSecond œuvre",
                                text: $lotNamesText,
                                axis: .vertical
                            )
                            .font(.system(size: 14))
                            .lineLimit(3...6)
                            .padding(12)
                            .background(Theme.slateTint.opacity(0.6), in: .rect(cornerRadius: 12))
                        }
                        .cardSurface()
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Notes de suivi")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Theme.inkSecondary)
                        TextField("Contraintes d'accès, point hebdo…", text: $notes, axis: .vertical)
                            .lineLimit(2...5)
                            .font(.system(size: 15))
                    }
                    .cardSurface()
                }
                .padding(.horizontal, Theme.hMargin)
                .padding(.bottom, 28)
            }
            .canvasBackground()
            .navigationTitle(chantier == nil ? "Nouveau chantier" : "Modifier le chantier")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer") { save() }
                        .fontWeight(.semibold)
                        .disabled(!canSave)
                }
            }
            .onAppear(perform: load)
        }
    }

    private func load() {
        guard !didLoad else { return }
        didLoad = true
        guard let chantier else { return }
        name = chantier.name
        customer = chantier.customer
        address = chantier.address
        city = chantier.city
        budget = chantier.budgetHT > 0 ? Formatters.decimal(chantier.budgetHT) : ""
        notes = chantier.notes
        startDate = chantier.startDate
        plannedEndDate = chantier.plannedEndDate
        status = chantier.status
    }

    private func save() {
        let trimmedName = name.trimmingCharacters(in: .whitespaces)
        let budgetValue = Decimal(string: budget.replacingOccurrences(of: ",", with: ".")) ?? 0

        if let chantier {
            chantier.name = trimmedName
            chantier.customer = customer
            chantier.customerNameSnapshot = customer?.displayName ?? chantier.customerNameSnapshot
            chantier.address = address
            chantier.city = city
            chantier.budgetHT = budgetValue
            chantier.notes = notes
            chantier.startDate = startDate
            chantier.plannedEndDate = plannedEndDate
            chantier.status = status
            chantier.updatedAt = Date()
            try? modelContext.save()
            dismiss()
            return
        }

        let lotNames = lotNamesText
            .split(separator: "\n")
            .map { String($0).trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }

        let created = ChantierService.makeChantier(
            company: company,
            name: trimmedName,
            customer: customer,
            startDate: startDate,
            plannedEndDate: plannedEndDate,
            budgetHT: budgetValue,
            lotNames: lotNames,
            context: modelContext
        )
        created.address = address
        created.city = city
        created.notes = notes
        try? modelContext.save()
        dismiss()
    }
}
