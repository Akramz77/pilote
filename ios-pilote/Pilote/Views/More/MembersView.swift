import SwiftData
import SwiftUI

/// Roles and the accountant invitation flow (V3 portal architecture).
struct MembersView: View {
    let company: Company

    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext
    @Query private var members: [CompanyMember]

    @State private var isInviting = false
    @State private var inviteEmail = ""
    @State private var inviteName = ""
    @State private var inviteRole: MemberRole = .accountant

    init(company: Company) {
        self.company = company
        let id = company.id
        _members = Query(filter: #Predicate<CompanyMember> { $0.companyID == id }, sort: \.invitedAt)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                ForEach(members) { member in
                    HStack(spacing: 12) {
                        ZStack {
                            Circle().fill(Theme.emeraldTint).frame(width: 42, height: 42)
                            Text(String(member.displayName.prefix(1)).uppercased())
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(Theme.emerald)
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text(member.displayName.isEmpty ? member.email : member.displayName)
                                .font(.system(size: 16, weight: .medium))
                                .foregroundStyle(Theme.ink)
                            Text(member.email)
                                .font(.system(size: 13))
                                .foregroundStyle(Theme.inkSecondary)
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 4) {
                            StatusChip(label: member.role.label, tone: member.role == .owner ? .positive : .info, compact: true)
                            if member.isPending {
                                Text("invitation en attente")
                                    .font(.system(size: 11))
                                    .foregroundStyle(Theme.inkTertiary)
                            }
                        }
                    }
                    .cardSurface()
                    .contextMenu {
                        if member.role != .owner {
                            Button(role: .destructive) {
                                modelContext.delete(member)
                                appState.save()
                            } label: {
                                Label("Retirer l'accès", systemImage: "person.badge.minus")
                            }
                        }
                    }
                }

                Button("Inviter un comptable ou un collaborateur") { isInviting = true }
                    .buttonStyle(SecondaryButtonStyle())

                VStack(alignment: .leading, spacing: 10) {
                    SectionHeaderLabel(title: "Ce que peut faire un comptable")
                    permissionLine(true, "Consulter les factures et les transactions")
                    permissionLine(true, "Télécharger les documents et les exports")
                    permissionLine(true, "Voir et corriger les catégories comptables")
                    permissionLine(false, "Supprimer l'entreprise")
                    permissionLine(false, "Modifier l'abonnement")
                    permissionLine(false, "Changer la connexion bancaire sans autorisation")
                }
                .cardSurface()

                InfoNote(text: "L'accès distant du comptable s'activera avec le portail comptable. Les rôles et permissions sont déjà appliqués dans l'application.")
            }
            .padding(.horizontal, Theme.hMargin)
            .padding(.bottom, 28)
        }
        .canvasBackground()
        .navigationTitle("Utilisateurs")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .sheet(isPresented: $isInviting) {
            NavigationStack {
                ScrollView {
                    VStack(spacing: 14) {
                        VStack(spacing: 14) {
                            FormTextField(title: "Nom", text: $inviteName, contentType: .name)
                            FormTextField(title: "E-mail", text: $inviteEmail, contentType: .emailAddress, keyboard: .emailAddress)
                            VStack(alignment: .leading, spacing: 6) {
                                Text("Rôle")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(Theme.inkSecondary)
                                Picker("Rôle", selection: $inviteRole) {
                                    ForEach([MemberRole.admin, .accountant, .member]) { role in
                                        Text(role.label).tag(role)
                                    }
                                }
                                .pickerStyle(.segmented)
                            }
                        }
                        .cardSurface()

                        InfoNote(text: "L'invitation est enregistrée localement. L'envoi de l'e-mail nécessitera le service d'envoi côté serveur.")
                    }
                    .padding(.horizontal, Theme.hMargin)
                    .padding(.bottom, 28)
                }
                .canvasBackground()
                .navigationTitle("Inviter")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Annuler") { isInviting = false } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Inviter") { invite() }
                            .fontWeight(.semibold)
                            .disabled(!LocalAuthService.isValidEmail(inviteEmail))
                    }
                }
            }
        }
    }

    private func permissionLine(_ allowed: Bool, _ text: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: allowed ? "checkmark.circle.fill" : "xmark.circle")
                .font(.system(size: 14))
                .foregroundStyle(allowed ? Theme.emerald : Theme.terracotta)
            Text(text)
                .font(.system(size: 14))
                .foregroundStyle(Theme.inkSecondary)
            Spacer()
        }
    }

    private func invite() {
        let member = CompanyMember(companyID: company.id, email: inviteEmail.lowercased(), displayName: inviteName, role: inviteRole)
        modelContext.insert(member)
        appState.audit(.memberInvited, entityType: "CompanyMember", entityID: member.id, entityLabel: member.email, metadata: inviteRole.label)
        appState.save()
        if inviteRole == .accountant { AnalyticsService.shared.track(.accountantInvited) }
        inviteEmail = ""
        inviteName = ""
        isInviting = false
    }
}
