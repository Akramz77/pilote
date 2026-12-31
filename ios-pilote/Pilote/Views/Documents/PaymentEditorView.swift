import SwiftData
import SwiftUI

/// Manual payment capture with partial payment support.
struct PaymentEditorView: View {
    let invoice: Invoice

    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var amountText: String = ""
    @State private var date: Date = Date()
    @State private var method: PaymentMethod = .transfer
    @State private var reference: String = ""
    @State private var note: String = ""
    @State private var errorMessage: String?

    private var amount: Decimal {
        Decimal(string: amountText.replacingOccurrences(of: ",", with: ".").replacingOccurrences(of: " ", with: "")) ?? 0
    }

    private var remainingAfter: Decimal {
        max(0, invoice.remainingAmount - amount)
    }

    private var isValid: Bool { amount > 0 }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    summaryCard

                    VStack(spacing: 14) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Montant reçu")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(Theme.inkSecondary)
                            HStack {
                                TextField("0", text: $amountText)
                                    .keyboardType(.decimalPad)
                                    .font(.system(size: 30, weight: .bold))
                                    .foregroundStyle(Theme.ink)
                                Text("€")
                                    .font(.system(size: 24, weight: .semibold))
                                    .foregroundStyle(Theme.inkSecondary)
                            }
                            HStack(spacing: 8) {
                                Button("Solde total") {
                                    amountText = Formatters.quantity(invoice.remainingAmount)
                                }
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(Theme.emerald)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(Theme.emeraldTint, in: .capsule)

                                Button("Moitié") {
                                    amountText = Formatters.quantity((invoice.remainingAmount / 2).rounded(2))
                                }
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(Theme.emerald)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(Theme.emeraldTint, in: .capsule)
                            }
                        }
                    }
                    .cardSurface()

                    VStack(spacing: 14) {
                        DatePicker("Date du paiement", selection: $date, displayedComponents: .date)
                            .environment(\.locale, Formatters.locale)
                        Divider().background(Theme.separator)
                        Picker("Moyen de paiement", selection: $method) {
                            ForEach(PaymentMethod.allCases) { option in
                                Label(option.label, systemImage: option.icon).tag(option)
                            }
                        }
                        Divider().background(Theme.separator)
                        FormTextField(title: "Référence", text: $reference)
                        FormTextField(title: "Note (optionnelle)", text: $note)
                    }
                    .cardSurface()

                    if amount > 0 {
                        VStack(spacing: 8) {
                            DetailRow(label: "Reste après ce paiement", value: Formatters.money(remainingAfter, currency: invoice.currency))
                            if remainingAfter == 0 {
                                Label("La facture passera au statut « Payée ».", systemImage: "checkmark.seal")
                                    .font(.system(size: 13))
                                    .foregroundStyle(Theme.emerald)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            } else {
                                Label("La facture passera au statut « Partiel ».", systemImage: "info.circle")
                                    .font(.system(size: 13))
                                    .foregroundStyle(Theme.brass)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                        .cardSurface()
                    }

                    if let errorMessage {
                        InlineErrorView(message: errorMessage)
                    }
                }
                .padding(.horizontal, Theme.hMargin)
                .padding(.bottom, 28)
            }
            .canvasBackground()
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Enregistrer un paiement")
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
            .onAppear {
                amountText = Formatters.quantity(invoice.remainingAmount)
            }
        }
    }

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(invoice.clientLabel)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Theme.ink)
            Text("\(invoice.number) · total \(Formatters.money(invoice.totals.totalTTC, currency: invoice.currency))")
                .font(.system(size: 14))
                .foregroundStyle(Theme.inkSecondary)
            Text("Reste à payer \(Formatters.money(invoice.remainingAmount, currency: invoice.currency))")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Theme.terracotta)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }

    private func save() {
        guard isValid else { return }
        guard amount <= invoice.remainingAmount + Decimal(0.01) else {
            errorMessage = "Le montant dépasse le solde restant de \(Formatters.money(invoice.remainingAmount, currency: invoice.currency))."
            return
        }
        DocumentService.addPayment(
            to: invoice,
            amount: amount,
            date: date,
            method: method,
            reference: reference,
            note: note,
            user: appState.currentUser,
            context: modelContext
        )
        dismiss()
    }
}
