import SwiftData
import SwiftUI

/// V2 — bank connection surface. Shows the real state of each provider instead
/// of simulating a connection, and explains exactly what is missing.
struct BankConnectionView: View {
    let company: Company

    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext
    @Query private var connections: [BankConnection]

    @State private var errorMessage: String?
    private var flags: FeatureFlags { FeatureFlags.shared }
    private var service: BankingService { BankingService.shared }

    init(company: Company) {
        self.company = company
        let id = company.id
        _connections = Query(filter: #Predicate<BankConnection> { $0.companyID == id })
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                statusCard

                VStack(alignment: .leading, spacing: 12) {
                    SectionHeaderLabel(title: "Agrégateurs disponibles")
                    ForEach(service.providers, id: \.identifier) { provider in
                        ProviderRow(
                            name: provider.displayName,
                            isConfigured: provider.isConfigured,
                            isEnabled: flags.bankingEnabled
                        ) {
                            connect(provider)
                        }
                        if provider.identifier != service.providers.last?.identifier {
                            Divider().background(Theme.separator)
                        }
                    }
                }
                .cardSurface()

                if !connections.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        SectionHeaderLabel(title: "Connexions")
                        ForEach(connections) { connection in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(connection.institutionName)
                                        .font(.system(size: 15, weight: .medium))
                                        .foregroundStyle(Theme.ink)
                                    Text(connection.lastSyncAt.map { "Synchronisée \(Formatters.relative($0))" } ?? "Jamais synchronisée")
                                        .font(.system(size: 12))
                                        .foregroundStyle(Theme.inkSecondary)
                                }
                                Spacer()
                                StatusChip(label: connection.status.label, tone: connection.status == .active ? .positive : .warning, compact: true)
                            }
                        }
                    }
                    .cardSurface()
                }

                InfoNote(
                    text: "Pilote ne stocke jamais vos identifiants bancaires. L'authentification est réalisée par l'agrégateur agréé DSP2, et l'échange de jetons doit passer par une fonction serveur.",
                    symbol: "lock.shield"
                )

                VStack(alignment: .leading, spacing: 8) {
                    Text("Clés requises")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                    Text("POWENS_CLIENT_ID · BRIDGE_CLIENT_ID · TINK_CLIENT_ID")
                        .font(.system(size: 13, design: .monospaced))
                        .foregroundStyle(Theme.inkSecondary)
                    Text("Ces clés doivent rester côté serveur. Communiquez-les pour activer la synchronisation.")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.inkTertiary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .cardSurface()

                if let errorMessage {
                    InlineErrorView(message: errorMessage)
                }
            }
            .padding(.horizontal, Theme.hMargin)
            .padding(.bottom, 28)
        }
        .canvasBackground()
        .navigationTitle("Connexion bancaire")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
    }

    private var statusCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Image(systemName: flags.bankingEnabled ? "checkmark.circle.fill" : "clock")
                    .font(.system(size: 18))
                    .foregroundStyle(flags.bankingEnabled ? Theme.emerald : Theme.brass)
                Text(flags.bankingEnabled ? "Module bancaire activé" : "Module bancaire en préparation")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Theme.ink)
            }
            Text(flags.bankingEnabled
                 ? "La synchronisation démarrera dès qu'un agrégateur sera configuré."
                 : "La version 1 fonctionne avec des paiements saisis manuellement. Le module bancaire s'activera sans migration de vos données.")
                .font(.system(size: 14))
                .foregroundStyle(Theme.inkSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }

    private func connect(_ provider: any BankingProvider) {
        guard flags.bankingEnabled else {
            errorMessage = BankingError.featureDisabled.localizedDescription
            return
        }
        do {
            _ = try provider.authorizationURL(companyID: company.id)
            let connection = BankConnection(
                companyID: company.id,
                provider: provider.identifier,
                providerConnectionID: UUID().uuidString,
                institutionName: provider.displayName
            )
            modelContext.insert(connection)
            appState.audit(.bankConnectionAdded, entityType: "BankConnection", entityID: connection.id, entityLabel: provider.displayName)
            try? modelContext.save()
            AnalyticsService.shared.track(.bankConnected)
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

private struct ProviderRow: View {
    let name: String
    let isConfigured: Bool
    let isEnabled: Bool
    let action: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "building.columns")
                .font(.system(size: 15))
                .foregroundStyle(Theme.emerald)
                .frame(width: 36, height: 36)
                .background(Theme.emeraldTint, in: .circle)
            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(Theme.ink)
                Text(isConfigured ? "Prêt à connecter" : "Clé API manquante")
                    .font(.system(size: 12))
                    .foregroundStyle(isConfigured ? Theme.emerald : Theme.inkTertiary)
            }
            Spacer()
            Button("Connecter", action: action)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(isConfigured && isEnabled ? Theme.emerald : Theme.inkTertiary)
                .disabled(!isConfigured || !isEnabled)
        }
    }
}
