import PhotosUI
import SwiftData
import SwiftUI

/// Full chantier cockpit: progress, lots, photo journal with AI analysis,
/// linked documents and site details.
struct ChantierDetailView: View {
    @Bindable var chantier: Chantier
    let company: Company

    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext

    @State private var section: Section
    @State private var newLotName = ""
    @State private var showsEditor = false
    @State private var selectedPhoto: ChantierPhoto?
    @State private var showsPhotoPicker = false
    @State private var pickedPhotoData: Data?
    @State private var showsAIQuote = false
    @State private var createdQuote: Quote?
    @State private var createdInvoice: Invoice?

    @Query private var linkedInvoices: [Invoice]
    @Query private var linkedQuotes: [Quote]

    enum Section: String, CaseIterable, Identifiable {
        case lots, photos, finance, docs, infos

        var id: String { rawValue }

        var label: String {
            switch self {
            case .lots: "Lots"
            case .photos: "Photos"
            case .finance: "Argent"
            case .docs: "Documents"
            case .infos: "Infos"
            }
        }
    }

    init(chantier: Chantier, company: Company, initialSection: Section = .lots) {
        _section = State(initialValue: initialSection)
        self.chantier = chantier
        self.company = company
        let companyID = company.id
        let chantierID = chantier.id
        _linkedInvoices = Query(
            filter: #Predicate<Invoice> { $0.companyID == companyID && $0.chantierID == chantierID },
            sort: \.issueDate,
            order: .reverse
        )
        _linkedQuotes = Query(
            filter: #Predicate<Quote> { $0.companyID == companyID && $0.chantierID == chantierID },
            sort: \.issueDate,
            order: .reverse
        )
    }

    private var latestAnalysis: ChantierPhoto? {
        (chantier.photos ?? []).filter { $0.analyzedAt != nil }.max { $0.analyzedAt! < $1.analyzedAt! }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                headerCard
                if let analysis = latestAnalysis {
                    FollowUpCard(photo: analysis)
                }
                Picker("Section", selection: $section) {
                    ForEach(Section.allCases) { section in
                        Text(section.label).tag(section)
                    }
                }
                .pickerStyle(.segmented)

                switch section {
                case .lots: lotsSection
                case .photos: photosSection
                case .finance: ChantierFinanceSection(chantier: chantier, company: company)
                case .docs: docsSection
                case .infos: infosSection
                }
            }
            .padding(.horizontal, Theme.hMargin)
            .padding(.bottom, 28)
        }
        .canvasBackground()
        .navigationTitle(chantier.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Modifier") { showsEditor = true }
            }
        }
        .sheet(isPresented: $showsEditor) {
            ChantierEditorView(chantier: chantier, company: company)
        }
        .sheet(item: $selectedPhoto) { photo in
            PhotoAnalysisSheet(chantier: chantier, photo: photo)
        }
        .sheet(isPresented: $showsPhotoPicker) {
            SitePhotoPicker { data in
                pickedPhotoData = data
            }
            .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showsAIQuote) {
            AIQuoteSheet(chantier: chantier, company: company) { quote in
                createdQuote = quote
            }
        }
        .sheet(item: $createdQuote) { quote in
            QuoteEditorView(quote: quote, company: company, isNew: true)
        }
        .sheet(item: $createdInvoice) { invoice in
            InvoiceEditorView(invoice: invoice, company: company, isNew: true)
        }
        .sheet(isPresented: Binding(
            get: { pickedPhotoData != nil },
            set: { if !$0 { pickedPhotoData = nil } }
        )) {
            if let data = pickedPhotoData {
                NewPhotoSheet(chantier: chantier, imageData: data)
            }
        }
    }

    // MARK: - Header

    private var headerCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(chantier.clientLabel)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Theme.emerald)
                    Text(chantier.name)
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(Theme.ink)
                    if !chantier.placeLabel.isEmpty {
                        Label(chantier.placeLabel, systemImage: "mappin.and.ellipse")
                            .font(.system(size: 13))
                            .foregroundStyle(Theme.inkSecondary)
                    }
                }
                Spacer()
                StatusChip(label: chantier.status.label, tone: chantier.status.tone)
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Avancement global")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Theme.inkSecondary)
                    Spacer()
                    Text("\(chantier.globalProgress) %")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(Theme.emerald)
                }
                ProgressTrack(percent: chantier.globalProgress)
            }

            HStack(spacing: 10) {
                headerInfo("Début", Formatters.shortDate(chantier.startDate), "play.circle")
                headerInfo("Fin prévue", Formatters.shortDate(chantier.plannedEndDate), "flag.checkered")
                headerInfo("Budget HT", chantier.budgetHT > 0 ? Formatters.money(chantier.budgetHT, currency: company.currency) : "—", "banknote")
            }
        }
        .cardSurface()
    }

    private func headerInfo(_ title: String, _ value: String, _ symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Theme.emerald)
            Text(title)
                .font(.system(size: 11))
                .foregroundStyle(Theme.inkTertiary)
            Text(value)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(Theme.slateTint.opacity(0.6), in: .rect(cornerRadius: Theme.tileRadius))
    }

    // MARK: - Lots

    private var lotsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            if chantier.sortedLots.isEmpty {
                EmptyStateView(
                    symbol: "list.bullet.rectangle",
                    title: "Découpez le chantier en lots",
                    message: "Gros œuvre, façade, menuiseries… chaque lot a son avancement, et le total se calcule tout seul."
                )
                .cardSurface()
            } else {
                ForEach(chantier.sortedLots) { lot in
                    LotRow(lot: lot)
                }
            }

            HStack(spacing: 10) {
                TextField("Nouveau lot (ex. Cloisons intérieures)", text: $newLotName)
                    .font(.system(size: 15))
                    .padding(.horizontal, 14)
                    .frame(minHeight: 48)
                    .background(Theme.surface, in: .rect(cornerRadius: 14))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14)
                            .stroke(Theme.separator, lineWidth: 1)
                    )
                Button {
                    let name = newLotName.trimmingCharacters(in: .whitespaces)
                    guard !name.isEmpty else { return }
                    ChantierService.addLot(named: name, to: chantier)
                    newLotName = ""
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 48, height: 48)
                        .background(Theme.emerald, in: .rect(cornerRadius: 14))
                }
                .disabled(newLotName.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }

    // MARK: - Photos

    private var photosSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            let photoList = (chantier.photos ?? []).sorted { $0.takenAt > $1.takenAt }
            if photoList.isEmpty {
                EmptyStateView(
                    symbol: "camera.viewfinder",
                    title: "Journal photo du chantier",
                    message: "Ajoutez la photo du jour et demandez à l'IA d'estimer l'avancement et les risques."
                )
                .cardSurface()
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 105), spacing: 10)], spacing: 10) {
                    ForEach(photoList) { photo in
                        Button { selectedPhoto = photo } label: {
                            PhotoTile(photo: photo)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Button {
                showsPhotoPicker = true
            } label: {
                Label("Ajouter une photo", systemImage: "camera")
                    .font(.system(size: 15, weight: .semibold))
            }
            .buttonStyle(SecondaryButtonStyle())
        }
    }

    // MARK: - Documents

    private var docsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            if linkedInvoices.isEmpty && linkedQuotes.isEmpty {
                EmptyStateView(
                    symbol: "doc.text",
                    title: "Aucun document rattaché",
                    message: "Créez un devis ou une facture depuis ce chantier : il restera relié ici."
                )
                .cardSurface()
            } else {
                VStack(spacing: 0) {
                    ForEach(linkedQuotes) { quote in
                        NavigationLink { QuoteDetailView(quote: quote, company: company) } label: {
                            QuoteRowCard(quote: quote)
                        }
                        .buttonStyle(.plain)
                        Divider().background(Theme.separator)
                    }
                    ForEach(linkedInvoices) { invoice in
                        NavigationLink { InvoiceDetailView(invoice: invoice, company: company) } label: {
                            InvoiceRowCard(invoice: invoice)
                        }
                        .buttonStyle(.plain)
                        if invoice.id != linkedInvoices.last?.id {
                            Divider().background(Theme.separator)
                        }
                    }
                }
                .cardSurface(padding: 0)
                .clipShape(.rect(cornerRadius: Theme.cardRadius))
            }

            HStack(spacing: 10) {
                Button {
                    showsAIQuote = true
                } label: {
                    Label("Devis IA", systemImage: "sparkles")
                        .font(.system(size: 14, weight: .semibold))
                        .frame(maxWidth: .infinity, minHeight: 48)
                }
                .buttonStyle(SecondaryButtonStyle(tint: Theme.azure))

                Button {
                    createdInvoice = DocumentService.makeInvoice(
                        company: company,
                        customer: chantier.customer,
                        context: modelContext
                    )
                    createdInvoice?.notes = "Chantier : \(chantier.name)"
                } label: {
                    Label("Facture", systemImage: "plus")
                        .font(.system(size: 14, weight: .semibold))
                        .frame(maxWidth: .infinity, minHeight: 48)
                }
                .buttonStyle(SecondaryButtonStyle())
            }
        }
    }

    // MARK: - Infos

    private var infosSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Notes de suivi")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.inkSecondary)
                Text(chantier.notes.isEmpty ? "Aucune note pour l'instant." : chantier.notes)
                    .font(.system(size: 14))
                    .foregroundStyle(chantier.notes.isEmpty ? Theme.inkTertiary : Theme.ink)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardSurface()

            VStack(spacing: 0) {
                LabeledInfoRow(label: "Client", value: chantier.clientLabel)
                Divider().background(Theme.separator)
                LabeledInfoRow(label: "Adresse", value: chantier.placeLabel.isEmpty ? "—" : chantier.placeLabel)
                Divider().background(Theme.separator)
                LabeledInfoRow(label: "Budget HT", value: chantier.budgetHT > 0 ? Formatters.money(chantier.budgetHT, currency: company.currency) : "—")
                Divider().background(Theme.separator)
                LabeledInfoRow(label: "Durée", value: "\(Formatters.shortDate(chantier.startDate)) → \(Formatters.shortDate(chantier.plannedEndDate))")
            }
            .cardSurface(padding: 0)
            .clipShape(.rect(cornerRadius: Theme.cardRadius))
        }
    }
}

// MARK: - Lots row

private struct LotRow: View {
    @Bindable var lot: ChantierLot

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(lot.name, systemImage: icon)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                Spacer()
                StatusChip(label: lot.status.label, tone: lot.status.tone, compact: true)
            }
            HStack(spacing: 12) {
                ProgressTrack(percent: lot.progressPercent, tint: lot.progressPercent >= 100 ? Theme.emerald : Theme.azure)
                Text("\(lot.progressPercent) %")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.ink)
                    .monospacedDigit()
                    .frame(width: 46, alignment: .trailing)
            }
            Slider(value: Binding(
                get: { Double(lot.progressPercent) },
                set: { ChantierService.setProgress(Int($0), for: lot) }
            ), in: 0...100, step: 5)
            .tint(lot.progressPercent >= 100 ? Theme.emerald : Theme.azure)
        }
        .cardSurface(padding: 14)
    }

    private var icon: String {
        switch lot.status {
        case .upcoming: "hammer"
        case .inProgress: "hammer.fill"
        case .done: "checkmark.circle.fill"
        }
    }
}

// MARK: - Photo tile & follow-up

struct PhotoTile: View {
    let photo: ChantierPhoto

    var body: some View {
        VStack(spacing: 0) {
            if let image = UIImage(data: photo.imageData) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(height: 96)
                    .clipped()
                    .clipShape(.rect(cornerRadius: 12))
            }
            if photo.analyzedAt != nil {
                HStack(spacing: 4) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 9, weight: .bold))
                    Text("\(photo.aiProgressPercent ?? 0) %")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Theme.azure, in: .capsule)
                .offset(y: -10)
                .padding(.bottom, -10)
            }
        }
        .accessibilityLabel(photo.analyzedAt != nil ? "Photo analysée, avancement estimé \(photo.aiProgressPercent ?? 0) pour cent" : "Photo du chantier")
    }
}

/// Latest AI summary shown as a "point de suivi" at the top of the detail.
struct FollowUpCard: View {
    let photo: ChantierPhoto

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Point de suivi", systemImage: "sparkles")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.azure)
                Spacer()
                if let risk = photo.risk {
                    StatusChip(label: risk.label, tone: risk.tone, compact: true)
                }
            }
            HStack(alignment: .firstTextBaseline) {
                Text("Avancement estimé")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.inkSecondary)
                Spacer()
                Text("\(photo.aiProgressPercent ?? 0) %")
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.ink)
            }
            if !photo.aiNextStep.isEmpty {
                Label(photo.aiNextStep, systemImage: "arrow.triangle.turn.up.right.circle")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if !photo.watchPoints.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(photo.watchPoints, id: \.self) { point in
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: "exclamationmark.triangle")
                                .font(.system(size: 11))
                                .foregroundStyle(Theme.brass)
                                .padding(.top, 2)
                            Text(point)
                                .font(.system(size: 13))
                                .foregroundStyle(Theme.inkSecondary)
                        }
                    }
                }
            }
            if let date = photo.analyzedAt {
                Text("Analyse IA du \(Formatters.shortDate(date)) — estimation indicative, à confirmer sur place.")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.inkTertiary)
            }
        }
        .cardSurface()
        .overlay(
            RoundedRectangle(cornerRadius: Theme.cardRadius)
                .stroke(Theme.azureTint, lineWidth: 1)
        )
    }
}

struct LabeledInfoRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack {
            Text(label)
                .font(.system(size: 14))
                .foregroundStyle(Theme.inkSecondary)
            Spacer()
            Text(value)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.trailing)
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 46)
    }
}
