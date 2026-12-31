import SwiftUI

struct NotificationSettingsView: View {
    @State private var service = NotificationService.shared
    @State private var enabledStates: [String: Bool] = [:]

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 10) {
                        Image(systemName: service.authorizationGranted ? "bell.badge.fill" : "bell.slash")
                            .font(.system(size: 17))
                            .foregroundStyle(service.authorizationGranted ? Theme.emerald : Theme.brass)
                        Text(service.authorizationGranted ? "Notifications autorisées" : "Notifications désactivées")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(Theme.ink)
                    }
                    if !service.authorizationGranted {
                        Text("Autorisez les notifications pour être prévenu des échéances et des paiements reçus.")
                            .font(.system(size: 14))
                            .foregroundStyle(Theme.inkSecondary)
                        Button("Autoriser") {
                            Task { await service.requestAuthorization() }
                        }
                        .buttonStyle(PrimaryButtonStyle())
                    }
                    if let error = service.lastPermissionError {
                        Text(error)
                            .font(.system(size: 13))
                            .foregroundStyle(Theme.terracotta)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .cardSurface()

                VStack(spacing: 0) {
                    ForEach(Array(NotificationCategoryKey.allCases.enumerated()), id: \.element.rawValue) { index, key in
                        Toggle(isOn: binding(for: key)) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(key.label)
                                    .font(.system(size: 16))
                                    .foregroundStyle(Theme.ink)
                                Text(key.detail)
                                    .font(.system(size: 12))
                                    .foregroundStyle(Theme.inkSecondary)
                            }
                        }
                        .tint(Theme.emerald)
                        .padding(.vertical, 10)
                        if index < NotificationCategoryKey.allCases.count - 1 {
                            Divider().background(Theme.separator)
                        }
                    }
                }
                .cardSurface()

                InfoNote(text: "Les alertes d'échéance sont programmées localement. Une infrastructure de push serveur pourra les compléter sans modification de l'application.")
            }
            .padding(.horizontal, Theme.hMargin)
            .padding(.bottom, 28)
        }
        .canvasBackground()
        .navigationTitle("Notifications")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .task {
            await service.refreshAuthorizationStatus()
            for key in NotificationCategoryKey.allCases {
                enabledStates[key.rawValue] = service.isEnabled(key)
            }
        }
    }

    private func binding(for key: NotificationCategoryKey) -> Binding<Bool> {
        Binding(
            get: { enabledStates[key.rawValue] ?? true },
            set: { newValue in
                enabledStates[key.rawValue] = newValue
                service.setEnabled(newValue, for: key)
            }
        )
    }
}

struct FeatureFlagsView: View {
    @State private var flags = FeatureFlags.shared

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                InfoNote(text: "Ces modules sont développés mais désactivés en version 1. Activez-les pour les tester : vos données restent identiques.", symbol: "flag")

                VStack(spacing: 0) {
                    flagToggle("Connexion bancaire (V2)", isOn: Binding(get: { flags.bankingEnabled }, set: { flags.bankingEnabled = $0 }))
                    Divider().background(Theme.separator)
                    flagToggle("Rapprochement automatique (V2)", isOn: Binding(get: { flags.autoReconciliationEnabled }, set: { flags.autoReconciliationEnabled = $0 }))
                    Divider().background(Theme.separator)
                    flagToggle("Comptabilité (V3)", isOn: Binding(get: { flags.accountingEnabled }, set: { flags.accountingEnabled = $0 }))
                    Divider().background(Theme.separator)
                    flagToggle("Assistant (V3)", isOn: Binding(get: { flags.aiAssistantEnabled }, set: { flags.aiAssistantEnabled = $0 }))
                    Divider().background(Theme.separator)
                    flagToggle("Échéances administratives (V3)", isOn: Binding(get: { flags.taxAlertsEnabled }, set: { flags.taxAlertsEnabled = $0 }))
                    Divider().background(Theme.separator)
                    flagToggle("Accès comptable (V3)", isOn: Binding(get: { flags.accountantPortalEnabled }, set: { flags.accountantPortalEnabled = $0 }))
                }
                .cardSurface()

                Button("Réinitialiser") { flags.resetToDefaults() }
                    .buttonStyle(SecondaryButtonStyle(tint: Theme.inkSecondary))
            }
            .padding(.horizontal, Theme.hMargin)
            .padding(.bottom, 28)
        }
        .canvasBackground()
        .navigationTitle("Fonctionnalités")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
    }

    private func flagToggle(_ title: String, isOn: Binding<Bool>) -> some View {
        Toggle(title, isOn: isOn)
            .tint(Theme.emerald)
            .font(.system(size: 16))
            .foregroundStyle(Theme.ink)
            .padding(.vertical, 10)
    }
}
