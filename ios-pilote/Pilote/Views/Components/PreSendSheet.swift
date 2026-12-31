import SwiftUI

/// Shows what the pre-send check found. Errors block sending; warnings can be accepted.
struct PreSendSheet: View {
    let report: PreSendReport
    let company: Company
    let onSend: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var showsSettings = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Label(report.hasBlocking ? "Envoi bloqué" : "À vérifier avant l'envoi", systemImage: report.hasBlocking ? "xmark.shield" : "exclamationmark.shield")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(report.hasBlocking ? Theme.terracotta : Theme.brass)
                    Text(report.hasBlocking ? "Corrigez ces points : le document ne serait pas conforme." : "Rien de bloquant, mais ces points méritent un coup d'œil.")
                        .font(.system(size: 14)).foregroundStyle(Theme.inkSecondary)
                    VStack(spacing: 0) {
                        ForEach(report.issues) { issue in
                            HStack(alignment: .top, spacing: 10) {
                                Image(systemName: issue.severity == .error ? "xmark.circle.fill" : "exclamationmark.triangle.fill")
                                    .foregroundStyle(issue.severity == .error ? Theme.terracotta : Theme.brass)
                                Text(issue.text).font(.system(size: 15))
                                Spacer(minLength: 0)
                            }
                            .padding(.vertical, 10)
                            Divider().background(Theme.separator)
                        }
                    }
                    .cardSurface(padding: 14)
                    if report.issues.contains(where: { $0.text.contains("décennale") }) {
                        Button("Renseigner l'assurance") { showsSettings = true }.buttonStyle(SecondaryButtonStyle())
                    }
                    if !report.hasBlocking {
                        Button("Envoyer quand même") { dismiss(); onSend() }.buttonStyle(PrimaryButtonStyle())
                    }
                    Button("Corriger le document") { dismiss() }.buttonStyle(SecondaryButtonStyle(tint: Theme.inkSecondary))
                }
                .padding(Theme.hMargin)
            }
            .canvasBackground()
            .sheet(isPresented: $showsSettings) { PilotageSettingsView(company: company) }
        }
        .presentationDetents([.medium, .large])
    }
}
