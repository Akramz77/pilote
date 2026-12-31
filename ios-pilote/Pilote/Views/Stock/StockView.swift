import SwiftData
import SwiftUI

/// Stock tab: material inventory with thresholds, movements and the
/// delivery-request validation workflow.
struct StockView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        Group {
            if let company = appState.activeCompany {
                StockContent(company: company)
            } else {
                ProgressView().tint(Theme.emerald)
            }
        }
        .canvasBackground()
        .navigationTitle("Stock")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct StockContent: View {
    let company: Company

    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext

    @Query private var items: [StockItem]
    @Query private var requests: [StockRequest]

    @State private var section = 0
    @State private var searchText = ""
    @State private var showsItemEditor = false
    @State private var editingItem: StockItem?
    @State private var movementTarget: StockItem?
    @State private var showsRequestEditor = false

    init(company: Company) {
        self.company = company
        let id = company.id
        _items = Query(
            filter: #Predicate<StockItem> { $0.companyID == id },
            sort: \.name
        )
        _requests = Query(
            filter: #Predicate<StockRequest> { $0.companyID == id },
            sort: \.createdAt,
            order: .reverse
        )
    }

    private var filteredItems: [StockItem] {
        let matches = searchText.isEmpty ? items : items.filter { $0.name.lowercased().contains(searchText.lowercased()) }
        let rank: [StockHealth: Int] = [.critical: 0, .low: 1, .ok: 2]
        return matches.sorted { (rank[$0.health] ?? 3, $0.name) < (rank[$1.health] ?? 3, $1.name) }
    }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            ScrollView {
                VStack(spacing: 14) {
                    Picker("Section", selection: $section) {
                        Text("Stock").tag(0)
                        Text("Demandes").tag(1)
                    }
                    .pickerStyle(.segmented)

                    if section == 0 {
                        stockSection
                    } else {
                        requestsSection
                    }
                }
                .padding(.horizontal, Theme.hMargin)
                .padding(.bottom, 96)
            }
            .searchable(text: $searchText, prompt: section == 0 ? "Rechercher un article…" : "Rechercher une demande…")

            Button(action: {
                if section == 0 { showsItemEditor = true } else { showsRequestEditor = true }
            }) {
                Image(systemName: "plus")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 60, height: 60)
                    .background(Theme.emerald, in: .circle)
                    .shadow(color: Theme.emerald.opacity(0.35), radius: 14, y: 6)
            }
            .padding(.trailing, Theme.hMargin)
            .padding(.bottom, 8)
            .accessibilityLabel(section == 0 ? "Nouvel article" : "Nouvelle demande")
        }
        .sheet(isPresented: $showsItemEditor) {
            StockItemEditorView(company: company)
        }
        .sheet(item: $editingItem) { item in
            StockItemEditorView(company: company, item: item)
        }
        .sheet(item: $movementTarget) { item in
            StockMovementSheet(item: item)
        }
        .sheet(isPresented: $showsRequestEditor) {
            StockRequestEditorView(company: company)
        }
    }

    // MARK: Stock list

    private var stockSection: some View {
        VStack(spacing: 12) {
            if filteredItems.isEmpty {
                EmptyStateView(
                    symbol: "shippingbox",
                    title: items.isEmpty ? "Aucun article en stock" : "Aucun résultat",
                    message: items.isEmpty
                        ? "Suivez ciment, plaques de plâtre, isolant… et recevez une alerte quand un seuil critique est atteint."
                        : "Aucun article ne correspond à cette recherche."
                )
                .cardSurface()
            } else {
                ForEach(filteredItems) { item in
                    StockItemRow(item: item, currency: company.currency) {
                        editingItem = item
                    } onMovement: {
                        movementTarget = item
                    }
                }

                if items.contains(where: { $0.health != .ok }) {
                    HStack(spacing: 8) {
                        Image(systemName: "bell.badge")
                            .font(.system(size: 12))
                            .foregroundStyle(Theme.brass)
                        Text("Les articles sous leur seuil méritent une commande fournisseur rapide.")
                            .font(.system(size: 12))
                            .foregroundStyle(Theme.inkSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .background(Theme.brassTint.opacity(0.5), in: .rect(cornerRadius: 12))
                }
            }
        }
    }

    // MARK: Requests + workflow

    private var requestsSection: some View {
        VStack(spacing: 12) {
            if requests.isEmpty {
                EmptyStateView(
                    symbol: "square.and.arrow.down",
                    title: "Aucune demande de matériel",
                    message: "Créez une demande : elle suit le circuit de validation jusqu'à la livraison."
                )
                .cardSurface()
            } else {
                WorkflowLegendCard()
                ForEach(requests) { request in
                    StockRequestCard(request: request)
                }
            }
        }
    }
}

// MARK: - Item row

private struct StockItemRow: View {
    let item: StockItem
    let currency: String
    let onEdit: () -> Void
    let onMovement: () -> Void

    var body: some View {
        Button(action: onEdit) {
            HStack(spacing: 13) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(item.health.tone.background)
                        .frame(width: 44, height: 44)
                    Image(systemName: symbol)
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(item.health.tone.foreground)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(item.name)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                        .lineLimit(1)
                    Text("Seuil : \(Formatters.decimal(item.thresholdQuantity)) \(item.unit)")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.inkTertiary)
                }

                Spacer(minLength: 8)

                VStack(alignment: .trailing, spacing: 5) {
                    Text("\(Formatters.decimal(item.quantity)) \(item.unit)")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(Theme.ink)
                        .monospacedDigit()
                    StatusChip(label: item.health.label, tone: item.health.tone, compact: true)
                }

                Button(action: onMovement) {
                    Image(systemName: "arrow.triangle.swap")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.emerald)
                        .frame(width: 36, height: 36)
                        .background(Theme.emeraldTint, in: .circle)
                }
                .accessibilityLabel("Mouvement de stock pour \(item.name)")
            }
            .cardSurface(padding: 14)
        }
        .buttonStyle(.plain)
    }

    private var symbol: String {
        switch item.health {
        case .ok: "shippingbox"
        case .low: "shippingbox.and.arrow.badge.clock"
        case .critical: "shippingbox.and.arrow.backward"
        }
    }
}

// MARK: - Workflow legend

/// The four-step circuit every material request walks through.
struct WorkflowLegendCard: View {
    private let steps: [(String, String)] = [
        ("storefront", "Magasinier\ndemande"),
        ("checkmark.icloud", "Bureau\ncontrôle"),
        ("person.badge.shield.checkmark", "Chef de\nchantier"),
        ("truck.box", "Conduite de\ntravaux"),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Workflow de validation")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.ink)
            HStack(spacing: 0) {
                ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                    HStack(spacing: 0) {
                        VStack(spacing: 6) {
                            Image(systemName: step.0)
                                .font(.system(size: 17, weight: .medium))
                                .foregroundStyle(Theme.emerald)
                                .frame(width: 42, height: 42)
                                .background(Theme.emeraldTint, in: .circle)
                            Text(step.1)
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(Theme.inkSecondary)
                                .multilineTextAlignment(.center)
                                .lineLimit(2)
                        }
                        .frame(maxWidth: .infinity)
                        if index < steps.count - 1 {
                            Image(systemName: "chevron.right")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(Theme.inkTertiary)
                                .padding(.bottom, 28)
                        }
                    }
                }
            }
        }
        .cardSurface()
    }
}

// MARK: - Request card

private struct StockRequestCard: View {
    let request: StockRequest

    @Environment(\.modelContext) private var modelContext

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(request.title)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                        .lineLimit(1)
                    Text("Livraison prévue : \(Formatters.shortDate(request.expectedDate))")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.inkTertiary)
                }
                Spacer()
                StatusChip(label: request.status.label, tone: request.status.tone, compact: true)
            }

            VStack(alignment: .leading, spacing: 5) {
                ForEach(request.lines, id: \.self) { line in
                    HStack(alignment: .top, spacing: 8) {
                        Circle().fill(Theme.emerald).frame(width: 5, height: 5).padding(.top, 5)
                        Text(line)
                            .font(.system(size: 13))
                            .foregroundStyle(Theme.inkSecondary)
                    }
                }
                if request.lines.isEmpty {
                    Text("Aucune ligne")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.inkTertiary)
                }
            }

            if request.status == .pending || request.status == .approved {
                HStack(spacing: 10) {
                    if request.status == .pending {
                        action("Valider", tone: .positive) {
                            request.status = .approved
                            save()
                        }
                        action("Refuser", tone: .danger) {
                            request.status = .rejected
                            save()
                        }
                    } else {
                        action("Marquer livrée", tone: .positive) {
                            request.status = .delivered
                            save()
                        }
                    }
                }
            }
        }
        .cardSurface()
    }

    private func action(_ label: String, tone: StatusTone, handler: @escaping () -> Void) -> some View {
        Button(action: handler) {
            Text(label)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(tone.foreground)
                .frame(maxWidth: .infinity, minHeight: 40)
                .background(tone.background, in: .rect(cornerRadius: 12))
        }
    }

    private func save() {
        try? modelContext.save()
    }
}

// MARK: - Item editor

struct StockItemEditorView: View {
    let company: Company
    var item: StockItem?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var name = ""
    @State private var unit = "sac"
    @State private var quantity = ""
    @State private var threshold = ""
    @State private var unitPrice = ""
    @State private var didLoad = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    VStack(spacing: 12) {
                        TextField("Article (ex. Ciment 35 kg)", text: $name)
                            .font(.system(size: 16, weight: .medium))
                        Divider().background(Theme.separator)
                        Picker("Unité", selection: $unit) {
                            ForEach(["sac", "pcs", "m²", "m³", "ml", "botte", "u"], id: \.self) { Text($0).tag($0) }
                        }
                    }
                    .cardSurface()

                    VStack(spacing: 12) {
                        field("Quantité en stock", text: $quantity, placeholder: "0")
                        Divider().background(Theme.separator)
                        field("Seuil d'alerte", text: $threshold, placeholder: "0")
                        if company.chargesVAT {
                            Divider().background(Theme.separator)
                            field("Prix unitaire HT", text: $unitPrice, placeholder: "0,00")
                        }
                    }
                    .cardSurface()

                    Text("Quand la quantité passe sous le seuil, l'article est marqué « Faible » ; sous la moitié du seuil, « Critique ».")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.inkTertiary)
                }
                .padding(.horizontal, Theme.hMargin)
            }
            .canvasBackground()
            .navigationTitle(item == nil ? "Nouvel article" : "Modifier l'article")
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
            .onAppear(perform: load)
        }
    }

    private var isValid: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty && Decimal(string: quantity.replacingOccurrences(of: ",", with: ".")) != nil
    }

    private func field(_ label: String, text: Binding<String>, placeholder: String) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 14))
                .foregroundStyle(Theme.inkSecondary)
            Spacer()
            TextField(placeholder, text: text)
                .font(.system(size: 15, weight: .medium))
                .multilineTextAlignment(.trailing)
                .keyboardType(.decimalPad)
                .frame(width: 130)
        }
    }

    private func load() {
        guard !didLoad, let item else {
            didLoad = true
            return
        }
        didLoad = true
        name = item.name
        unit = item.unit
        quantity = Formatters.decimal(item.quantity)
        threshold = Formatters.decimal(item.thresholdQuantity)
        unitPrice = Formatters.decimal(item.unitPriceHT)
    }

    private func save() {
        let quantityValue = Decimal(string: quantity.replacingOccurrences(of: ",", with: ".")) ?? 0
        let thresholdValue = Decimal(string: threshold.replacingOccurrences(of: ",", with: ".")) ?? 0
        let priceValue = Decimal(string: unitPrice.replacingOccurrences(of: ",", with: ".")) ?? 0

        let target: StockItem
        if let item {
            target = item
        } else {
            target = StockItem(
                companyID: company.id,
                name: name.trimmingCharacters(in: .whitespaces),
                unit: unit,
                quantity: quantityValue,
                thresholdQuantity: thresholdValue,
                unitPriceHT: priceValue
            )
            modelContext.insert(target)
        }
        target.name = name.trimmingCharacters(in: .whitespaces)
        target.unit = unit
        target.quantity = quantityValue
        target.thresholdQuantity = thresholdValue
        target.unitPriceHT = priceValue
        target.updatedAt = Date()
        try? modelContext.save()
        dismiss()
    }
}

// MARK: - Movement sheet

struct StockMovementSheet: View {
    let item: StockItem

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var amount = ""
    @State private var reason: StockMovementReason = .delivery
    @State private var note = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(item.name)
                            .font(.system(size: 17, weight: .bold))
                            .foregroundStyle(Theme.ink)
                        Text("En stock : \(Formatters.decimal(item.quantity)) \(item.unit)")
                            .font(.system(size: 13))
                            .foregroundStyle(Theme.inkSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .cardSurface()

                    VStack(spacing: 12) {
                        Picker("Type", selection: $reason) {
                            ForEach(StockMovementReason.allCases) { reason in
                                Text(reason.label).tag(reason)
                            }
                        }
                        .pickerStyle(.menu)
                        .tint(Theme.emerald)

                        Divider().background(Theme.separator)

                        HStack {
                            Text("Quantité")
                                .font(.system(size: 14))
                                .foregroundStyle(Theme.inkSecondary)
                            Spacer()
                            TextField("0", text: $amount)
                                .font(.system(size: 15, weight: .medium))
                                .multilineTextAlignment(.trailing)
                                .keyboardType(.decimalPad)
                                .frame(width: 130)
                        }

                        TextField("Note (ex. chantier Rue des Lilas)", text: $note)
                            .font(.system(size: 14))
                    }
                    .cardSurface()

                    Text("Le mouvement met à jour le stock immédiatement et reste tracé dans l'historique de l'article.")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.inkTertiary)
                }
                .padding(.horizontal, Theme.hMargin)
            }
            .canvasBackground()
            .navigationTitle("Mouvement de stock")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Valider") { save() }
                        .fontWeight(.semibold)
                        .disabled((Decimal(string: amount.replacingOccurrences(of: ",", with: ".")) ?? 0) == 0)
                }
            }
        }
    }

    private func save() {
        let parsed = Decimal(string: amount.replacingOccurrences(of: ",", with: ".")) ?? 0
        guard parsed != 0 else { return }
        let signed = reason.isIncome ? abs(parsed) : -abs(parsed)
        let movement = StockMovement(amount: signed, reason: reason, note: note)
        movement.item = item
        item.quantity += signed
        item.updatedAt = Date()
        modelContext.insert(movement)
        try? modelContext.save()
        dismiss()
    }
}

// MARK: - Request editor

struct StockRequestEditorView: View {
    let company: Company

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var title = ""
    @State private var itemsText = ""
    @State private var note = ""
    @State private var expectedDate = Date()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    VStack(spacing: 12) {
                        TextField("Objet (ex. Appro livrée façade — Les Acacias)", text: $title)
                            .font(.system(size: 16, weight: .medium))
                        Divider().background(Theme.separator)
                        TextField("Matériel demandé, une ligne par article\n20 sacs de ciment\n10 plaques de plâtre", text: $itemsText, axis: .vertical)
                            .font(.system(size: 14))
                            .lineLimit(3...8)
                        Divider().background(Theme.separator)
                        TextField("Note (livreur, créneau, accès…)", text: $note, axis: .vertical)
                            .font(.system(size: 14))
                            .lineLimit(1...3)
                    }
                    .cardSurface()

                    DatePicker("Livraison prévue", selection: $expectedDate, displayedComponents: .date)
                        .cardSurface()
                        .environment(\.locale, Formatters.locale)
                }
                .padding(.horizontal, Theme.hMargin)
            }
            .canvasBackground()
            .navigationTitle("Nouvelle demande")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Créer") { save() }
                        .fontWeight(.semibold)
                        .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }

    private func save() {
        let request = StockRequest(
            companyID: company.id,
            title: title.trimmingCharacters(in: .whitespaces),
            itemsText: itemsText,
            expectedDate: expectedDate
        )
        request.note = note
        modelContext.insert(request)
        try? modelContext.save()
        dismiss()
    }
}
