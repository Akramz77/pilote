import SwiftData
import SwiftUI

/// In-app notification feed. Mirrors the payloads a push server would deliver.
struct NotificationsView: View {
    let company: Company

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query private var notifications: [AppNotification]

    init(company: Company) {
        self.company = company
        let id = company.id
        _notifications = Query(
            filter: #Predicate<AppNotification> { $0.companyID == id },
            sort: [SortDescriptor(\AppNotification.createdAt, order: .reverse)]
        )
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 10) {
                    if notifications.isEmpty {
                        EmptyStateView(
                            symbol: "bell",
                            title: "Aucune notification",
                            message: "Vous serez prévenu des paiements reçus et des échéances à venir."
                        )
                        .cardSurface()
                    } else {
                        ForEach(notifications) { notification in
                            HStack(spacing: 12) {
                                Image(systemName: notification.symbol)
                                    .font(.system(size: 15))
                                    .foregroundStyle(Theme.emerald)
                                    .frame(width: 36, height: 36)
                                    .background(Theme.emeraldTint, in: .circle)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(notification.title)
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundStyle(Theme.ink)
                                    Text(notification.bodyText)
                                        .font(.system(size: 13))
                                        .foregroundStyle(Theme.inkSecondary)
                                    Text(Formatters.relative(notification.createdAt))
                                        .font(.system(size: 11))
                                        .foregroundStyle(Theme.inkTertiary)
                                }
                                Spacer()
                                if !notification.isRead {
                                    Circle().fill(Theme.emerald).frame(width: 8, height: 8)
                                }
                            }
                            .cardSurface(padding: 14)
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
                .padding(.horizontal, Theme.hMargin)
                .padding(.bottom, 24)
            }
            .canvasBackground()
            .navigationTitle("Notifications")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fermer") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("Tout lire") { markAllRead() }
                        .disabled(notifications.allSatisfy(\.isRead))
                }
            }
            .onDisappear(perform: markAllRead)
        }
    }

    private func markAllRead() {
        var changed = false
        for notification in notifications where notification.readAt == nil {
            notification.readAt = Date()
            changed = true
        }
        if changed { try? modelContext.save() }
    }
}
