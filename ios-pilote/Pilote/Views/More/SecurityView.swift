import SwiftData
import SwiftUI

struct SecurityView: View {
    let company: Company

    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext
    @State private var isConfirmingDeletion = false

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 12) {
                    SectionHeaderLabel(title: "Protection de vos données")
                    securityLine("lock.shield", "Vos identifiants sont chiffrés dans le trousseau iOS, jamais dans la base.")
                    securityLine("iphone.and.arrow.forward", "Vos documents restent sur votre appareil tant qu'aucune synchronisation n'est activée.")
                    securityLine("key.slash", "Aucune clé privée ni identifiant bancaire n'est embarqué dans l'application.")
                    securityLine("person.badge.shield.checkmark", "Chaque donnée est rattachée à votre entreprise et isolée par identifiant.")
                }
                .cardSurface()

                NavigationLink {
                    AuditLogView(company: company)
                } label: {
                    SettingsRow(symbol: "list.bullet.rectangle", title: "Journal d'activité")
                        .background(Theme.surface, in: .rect(cornerRadius: Theme.cardRadius))
                }
                .buttonStyle(.plain)

                VStack(alignment: .leading, spacing: 10) {
                    SectionHeaderLabel(title: "Compte")
                    Text(appState.currentUser?.email ?? "")
                        .font(.system(size: 15))
                        .foregroundStyle(Theme.ink)
                    Text("Connexion par e-mail et mot de passe")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.inkSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .cardSurface()

                Button(role: .destructive) {
                    isConfirmingDeletion = true
                } label: {
                    Text("Supprimer mon compte")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Theme.terracotta)
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .background(Theme.surface, in: .rect(cornerRadius: 16))
                }
            }
            .padding(.horizontal, Theme.hMargin)
            .padding(.bottom, 28)
        }
        .canvasBackground()
        .navigationTitle("Sécurité")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .confirmationDialog("Supprimer votre compte ?", isPresented: $isConfirmingDeletion, titleVisibility: .visible) {
            Button("Supprimer définitivement", role: .destructive) { deleteAccount() }
            Button("Annuler", role: .cancel) {}
        } message: {
            Text("Vos identifiants seront effacés du trousseau. Cette action est irréversible.")
        }
    }

    private func securityLine(_ symbol: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 14))
                .foregroundStyle(Theme.emerald)
                .frame(width: 22)
            Text(text)
                .font(.system(size: 14))
                .foregroundStyle(Theme.inkSecondary)
            Spacer()
        }
    }

    private func deleteAccount() {
        guard let user = appState.currentUser else { return }
        do {
            try LocalAuthService.shared.deleteAccount(user, context: modelContext)
            appState.signOut()
        } catch {
            print("[Security] account deletion failed: \(error.localizedDescription)")
        }
    }
}

struct AuditLogView: View {
    let company: Company
    @Environment(\.modelContext) private var modelContext
    @Query private var entries: [AuditLog]

    init(company: Company) {
        self.company = company
        let id = company.id
        _entries = Query(
            filter: #Predicate<AuditLog> { $0.companyID == id },
            sort: [SortDescriptor(\AuditLog.timestamp, order: .reverse)]
        )
    }

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 10) {
                if entries.isEmpty {
                    EmptyStateView(
                        symbol: "list.bullet.rectangle",
                        title: "Aucune activité",
                        message: "Chaque création, modification ou paiement sera tracé ici."
                    )
                    .cardSurface()
                } else {
                    ForEach(entries.prefix(200)) { entry in
                        HStack(spacing: 12) {
                            Image(systemName: entry.action.icon)
                                .font(.system(size: 14))
                                .foregroundStyle(Theme.emerald)
                                .frame(width: 34, height: 34)
                                .background(Theme.emeraldTint, in: .circle)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(entry.action.label)
                                    .font(.system(size: 15, weight: .medium))
                                    .foregroundStyle(Theme.ink)
                                Text([entry.entityLabel, entry.metadata].filter { !$0.isEmpty }.joined(separator: " · "))
                                    .font(.system(size: 13))
                                    .foregroundStyle(Theme.inkSecondary)
                                    .lineLimit(2)
                                Text("\(entry.userLabel) · \(Formatters.dateTime(entry.timestamp))")
                                    .font(.system(size: 11))
                                    .foregroundStyle(Theme.inkTertiary)
                            }
                            Spacer()
                        }
                        .cardSurface(padding: 14)
                        .accessibilityElement(children: .combine)
                    }
                }
            }
            .padding(.horizontal, Theme.hMargin)
            .padding(.bottom, 28)
        }
        .canvasBackground()
        .navigationTitle("Journal d'activité")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
    }
}
