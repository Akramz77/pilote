import SwiftData
import SwiftUI

/// Chantiers tab: every active site with its live progress.
struct ChantiersView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        NavigationStack {
            Group {
                if let company = appState.activeCompany {
                    ChantiersContent(company: company)
                } else {
                    ProgressView().tint(Theme.emerald)
                }
            }
            .canvasBackground()
            .navigationTitle("Chantiers")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

private struct ChantiersContent: View {
    let company: Company

    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext

    @Query private var chantiers: [Chantier]

    @State private var searchText = ""
    @State private var statusFilter: ChantierStatus?
    @State private var showsEditor = false
    @State private var selectedChantier: Chantier?

    init(company: Company) {
        self.company = company
        let id = company.id
        _chantiers = Query(filter: #Predicate<Chantier> { $0.companyID == id }, sort: \.createdAt, order: .reverse)
    }

    private var filtered: [Chantier] {
        chantiers.filter { chantier in
            guard statusFilter == nil || chantier.status == statusFilter else { return false }
            if searchText.isEmpty { return true }
            let query = searchText.lowercased()
            return chantier.name.lowercased().contains(query)
                || chantier.clientLabel.lowercased().contains(query)
                || chantier.placeLabel.lowercased().contains(query)
        }
    }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            ScrollView {
                VStack(spacing: 14) {
                    if !chantiers.isEmpty {
                        statusChips
                    }

                    if filtered.isEmpty {
                        emptyState
                    } else {
                        ForEach(filtered) { chantier in
                            Button { selectedChantier = chantier } label: {
                                ChantierCard(chantier: chantier, currency: company.currency)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal, Theme.hMargin)
                .padding(.bottom, 96)
            }
            .searchable(text: $searchText, prompt: "Rechercher un chantier…")

            Button(action: { showsEditor = true }) {
                Image(systemName: "plus")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 60, height: 60)
                    .background(Theme.emerald, in: .circle)
                    .shadow(color: Theme.emerald.opacity(0.35), radius: 14, y: 6)
            }
            .padding(.trailing, Theme.hMargin)
            .padding(.bottom, 8)
            .accessibilityLabel("Nouveau chantier")
        }
        .navigationDestination(item: $selectedChantier) { chantier in
            ChantierDetailView(chantier: chantier, company: company)
        }
        .sheet(isPresented: $showsEditor) {
            ChantierEditorView(chantier: nil, company: company)
        }
    }

    private var statusChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                chip(label: "Tous", tone: .positive, isSelected: statusFilter == nil) { statusFilter = nil }
                ForEach(ChantierStatus.allCases) { status in
                    chip(label: status.label, tone: status.tone, isSelected: statusFilter == status) {
                        statusFilter = statusFilter == status ? nil : status
                    }
                }
            }
        }
    }

    private func chip(label: String, tone: StatusTone, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(isSelected ? .white : tone.foreground)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(isSelected ? tone.foreground : tone.background, in: .capsule)
        }
    }

    private var emptyState: some View {
        Group {
            if chantiers.isEmpty {
                EmptyStateView(
                    symbol: "hammer",
                    title: "Aucun chantier",
                    message: "Créez un chantier pour suivre son avancement, ses lots, sa photo du jour et ses documents.",
                    actionLabel: "Créer un chantier",
                    action: { showsEditor = true }
                )
                .cardSurface()
            } else {
                EmptyStateView(
                    symbol: "magnifyingglass",
                    title: "Aucun résultat",
                    message: "Aucun chantier ne correspond à cette recherche."
                )
                .cardSurface()
            }
        }
        .padding(.top, 24)
    }
}

// MARK: - Card

struct ChantierCard: View {
    let chantier: Chantier
    let currency: String

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(chantier.name)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                        .lineLimit(1)
                    Text(chantier.clientLabel)
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.inkSecondary)
                        .lineLimit(1)
                }
                Spacer()
                StatusChip(label: chantier.status.label, tone: chantier.status.tone, compact: true)
            }

            ProgressTrack(percent: chantier.globalProgress)

            HStack(spacing: 12) {
                Label(chantier.scheduleLabel, systemImage: "calendar")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(chantier.daysUntilPlannedEnd < 0 && chantier.status != .done ? Theme.terracotta : Theme.inkSecondary)
                Spacer()
                if !chantier.sortedLots.isEmpty {
                    Label("\(chantier.sortedLots.count) lots", systemImage: "list.bullet")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.inkTertiary)
                }
            }
        }
        .cardSurface()
        .accessibilityElement(children: .combine)
    }
}

/// Shared linear progress bar.
struct ProgressTrack: View {
    let percent: Int
    var tint: Color = Theme.emerald

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Theme.slateTint)
                Capsule()
                    .fill(
                        LinearGradient(colors: [tint, tint.opacity(0.75)], startPoint: .leading, endPoint: .trailing)
                    )
                    .frame(width: max(6, proxy.size.width * CGFloat(percent) / 100))
                    .animation(.spring(response: 0.5, dampingFraction: 0.85), value: percent)
            }
        }
        .frame(height: 8)
        .accessibilityLabel("Avancement : \(percent) pour cent")
    }
}
