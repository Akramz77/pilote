import SwiftData
import SwiftUI

struct MoreView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext
    @State private var isConfirmingDemoExit = false
    private var flags: FeatureFlags { FeatureFlags.shared }

    var body: some View {
        NavigationStack {
            Group {
                if let company = appState.activeCompany {
                    content(company: company)
                } else {
                    ProgressView().tint(Theme.emerald)
                }
            }
            .canvasBackground()
            .navigationTitle("Plus")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func content(company: Company) -> some View {
        ScrollView {
            VStack(spacing: 14) {
                companyCard(company)

                group(title: "Activité") {
                    NavigationLink { CustomersView(company: company) } label: {
                        SettingsRow(symbol: "person.2", title: "Clients")
                    }
                    NavigationLink { TreasuryView() } label: {
                        SettingsRow(symbol: "chart.bar", title: "Trésorerie")
                    }
                    NavigationLink { StockView() } label: {
                        SettingsRow(symbol: "shippingbox", title: "Stock")
                    }
                    NavigationLink { AssistantView() } label: {
                        SettingsRow(symbol: "bubble.left.and.text.bubble.right", title: "Assistant")
                    }
                    NavigationLink { ProductsView(company: company) } label: {
                        SettingsRow(symbol: "tag", title: "Produits & services")
                    }
                    NavigationLink { AuditLogView(company: company) } label: {
                        SettingsRow(symbol: "list.bullet.rectangle", title: "Journal d'activité")
                    }
                }

                group(title: "Documents") {
                    NavigationLink { CompanySettingsView(company: company) } label: {
                        SettingsRow(symbol: "building.2", title: "Mon entreprise")
                    }
                    NavigationLink { BankDetailsView(company: company) } label: {
                        SettingsRow(symbol: "banknote", title: "Coordonnées bancaires")
                    }
                    NavigationLink { TemplatesView(company: company) } label: {
                        SettingsRow(symbol: "doc.richtext", title: "Modèles de documents")
                    }
                    NavigationLink { NumberingView(company: company) } label: {
                        SettingsRow(symbol: "number", title: "Numérotation")
                    }
                    NavigationLink { VATSettingsView(company: company) } label: {
                        SettingsRow(symbol: "percent", title: "TVA")
                    }
                }

                group(title: "Automatisation") {
                    NavigationLink { NotificationSettingsView() } label: {
                        SettingsRow(symbol: "bell", title: "Notifications")
                    }
                    NavigationLink { AIConsentView() } label: {
                        SettingsRow(symbol: "sparkles", title: "IA & confidentialité")
                    }
                    NavigationLink { BankConnectionView(company: company) } label: {
                        SettingsRow(symbol: "building.columns", title: "Connexion bancaire", badge: flags.bankingEnabled ? nil : "V2")
                    }
                    NavigationLink { AccountingView(company: company) } label: {
                        SettingsRow(symbol: "doc.text.magnifyingglass", title: "Comptabilité", badge: flags.accountingEnabled ? nil : "V3")
                    }
                    NavigationLink { DeadlinesView(company: company) } label: {
                        SettingsRow(symbol: "calendar.badge.exclamationmark", title: "Échéances", badge: flags.taxAlertsEnabled ? nil : "V3")
                    }
                }

                group(title: "Équipe & données") {
                    NavigationLink { MembersView(company: company) } label: {
                        SettingsRow(symbol: "person.3", title: "Utilisateurs & permissions")
                    }
                    NavigationLink { ExportsView(company: company) } label: {
                        SettingsRow(symbol: "square.and.arrow.up", title: "Exports")
                    }
                    NavigationLink { SubscriptionView() } label: {
                        SettingsRow(symbol: "star", title: "Abonnement")
                    }
                    NavigationLink { SecurityView(company: company) } label: {
                        SettingsRow(symbol: "lock.shield", title: "Sécurité")
                    }
                }

                group(title: "Développement") {
                    NavigationLink { FeatureFlagsView() } label: {
                        SettingsRow(symbol: "switch.2", title: "Fonctionnalités à venir")
                    }
                    demoRow
                }

                group(title: "À propos") {
                    NavigationLink { HelpView() } label: {
                        SettingsRow(symbol: "questionmark.circle", title: "Aide")
                    }
                    NavigationLink { AboutView() } label: {
                        SettingsRow(symbol: "info.circle", title: "À propos de Pilote")
                    }
                }

                Button(role: .destructive) {
                    appState.signOut()
                } label: {
                    Text("Se déconnecter")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Theme.terracotta)
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .background(Theme.surface, in: .rect(cornerRadius: 16))
                }
                .padding(.top, 4)
            }
            .padding(.horizontal, Theme.hMargin)
            .padding(.bottom, 28)
        }
        .confirmationDialog("Quitter le mode démonstration ?", isPresented: $isConfirmingDemoExit, titleVisibility: .visible) {
            Button("Quitter et supprimer les données de démo", role: .destructive) {
                appState.leaveDemoMode(deleteData: true)
            }
            Button("Quitter et conserver", role: .none) {
                appState.leaveDemoMode(deleteData: false)
            }
            Button("Annuler", role: .cancel) {}
        } message: {
            Text("Vos données réelles n'ont jamais été mélangées aux données de démonstration.")
        }
    }

    private func companyCard(_ company: Company) -> some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 14)
                    .fill(Theme.emeraldTint)
                    .frame(width: 54, height: 54)
                if let data = company.logoData, let image = UIImage(data: data) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 44, height: 44)
                } else {
                    Text(String(company.displayName.prefix(1)).uppercased())
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(Theme.emerald)
                }
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(company.displayName.isEmpty ? "Mon entreprise" : company.displayName)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                Text(appState.currentUser?.email ?? "")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.inkSecondary)
                Text(appState.role.label)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Theme.emerald)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Theme.emeraldTint, in: .capsule)
            }
            Spacer()
        }
        .cardSurface(padding: 18)
    }

    private var demoRow: some View {
        Button {
            if appState.isDemoMode {
                isConfirmingDemoExit = true
            } else {
                appState.enterDemoMode()
            }
        } label: {
            SettingsRow(
                symbol: "wand.and.stars",
                title: appState.isDemoMode ? "Quitter le mode démonstration" : "Essayer le mode démonstration",
                badge: appState.isDemoMode ? "actif" : nil,
                showsChevron: false
            )
        }
    }

    @ViewBuilder
    private func group<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title.uppercased())
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Theme.inkTertiary)
                .kerning(0.8)
                .padding(.leading, 4)
            VStack(spacing: 0) {
                content()
            }
            .background(Theme.surface, in: .rect(cornerRadius: Theme.cardRadius))
            .shadow(color: .black.opacity(0.04), radius: 10, y: 3)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct SettingsRow: View {
    let symbol: String
    let title: String
    var badge: String?
    var showsChevron: Bool = true

    var body: some View {
        HStack(spacing: 13) {
            Image(systemName: symbol)
                .font(.system(size: 15))
                .foregroundStyle(Theme.emerald)
                .frame(width: 32, height: 32)
                .background(Theme.emeraldTint, in: .circle)
            Text(title)
                .font(.system(size: 16))
                .foregroundStyle(Theme.ink)
            Spacer()
            if let badge {
                Text(badge)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Theme.brass)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Theme.brassTint, in: .capsule)
            }
            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.inkTertiary)
            }
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 56)
        .contentShape(.rect)
    }
}
