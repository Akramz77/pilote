import SwiftData
import SwiftUI

/// "Devis intelligent" — turns a natural-language work description into a
/// pre-filled quote draft, always reviewed by the user before saving.
struct AIQuoteSheet: View {
    let chantier: Chantier
    let company: Company
    let onDraftReady: (Quote) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var request = ""
    @State private var customer: Customer?
    @State private var isGenerating = false
    @State private var errorMessage: String?
    @State private var showsConsent = false

    private var canGenerate: Bool {
        !request.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && customer != nil
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 8) {
                            Image(systemName: "sparkles")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(width: 28, height: 28)
                                .background(Theme.azure, in: .circle)
                            Text("Décrivez la prestation en langage naturel")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(Theme.ink)
                        }
                        TextField(
                            "Ex. Rénovation complète de la façade d'une maison de 120 m² : échafaudage, nettoyage, enduit et peinture façade.",
                            text: $request,
                            axis: .vertical
                        )
                        .lineLimit(4...8)
                        .font(.system(size: 15))
                        .padding(12)
                        .background(Theme.slateTint.opacity(0.6), in: .rect(cornerRadius: 12))
                    }
                    .cardSurface()

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Client")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Theme.inkSecondary)
                        CustomerPickerField(company: company, selection: $customer)
                    }
                    .cardSurface()

                    if let errorMessage {
                        InlineErrorView(message: errorMessage, retryLabel: "Réessayer") { generate() }
                    }

                    Button {
                        if AIConsent.state == nil {
                            showsConsent = true
                        } else {
                            generate()
                        }
                    } label: {
                        HStack(spacing: 8) {
                            if isGenerating {
                                ProgressView().tint(.white)
                            } else {
                                Image(systemName: "sparkles")
                            }
                            Text(isGenerating ? "Génération du devis…" : "Générer le devis avec l'IA")
                        }
                    }
                    .buttonStyle(PrimaryButtonStyle(tint: Theme.azure))
                    .disabled(!canGenerate || isGenerating)

                    Text("Les lignes générées sont indicatives : vous les relisez, les ajustez et validez le devis avant enregistrement. Les prix restent sous votre contrôle.")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.inkTertiary)
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal, Theme.hMargin)
                .padding(.bottom, 24)
            }
            .canvasBackground()
            .navigationTitle("Devis intelligent")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
            }
            .sheet(isPresented: $showsConsent) {
                AIConsentSheet {
                    showsConsent = false
                    generate()
                } onDecline: {
                    showsConsent = false
                }
            }
            .onAppear {
                if customer == nil { customer = chantier.customer }
            }
        }
    }

    private func generate() {
        guard canGenerate, !isGenerating else { return }
        errorMessage = nil
        guard AIConsent.isGranted else {
            errorMessage = AIServiceError.consentNotGranted.localizedDescription
            return
        }
        isGenerating = true
        let text = request
        Task {
            defer { isGenerating = false }
            do {
                let lines = try await AIService.generateQuoteLines(request: text, defaultVATRate: company.defaultVATRate)
                let quote = DocumentService.makeQuote(
                    company: company,
                    customer: customer,
                    context: modelContext
                )
                quote.items = []
                for (index, line) in lines.enumerated() {
                    let item = QuoteItem(
                        position: index,
                        itemDescription: line.itemDescription,
                        quantity: line.quantity,
                        unit: line.unit,
                        unitPriceHT: line.unitPriceHT,
                        vatRate: company.chargesVAT ? line.vatRate : 0
                    )
                    item.quote = quote
                    quote.items?.append(item)
                }
                ChantierService.link(quote: quote, to: chantier)
                try? modelContext.save()
                dismiss()
                onDraftReady(quote)
            } catch {
                errorMessage = (error as? AIServiceError)?.errorDescription ?? error.localizedDescription
            }
        }
    }
}
