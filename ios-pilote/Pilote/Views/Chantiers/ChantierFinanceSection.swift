import PhotosUI
import SwiftData
import SwiftUI

/// Profitability, receipts, hours and signed amendments of one chantier.
struct ChantierFinanceSection: View {
    let chantier: Chantier
    let company: Company

    @Query private var expenses: [ChantierExpense]
    @Query private var entries: [ChantierTimeEntry]
    @Query private var amendments: [ChantierAmendment]

    @State private var showsExpense = false
    @State private var showsHours = false
    @State private var showsAmendment = false
    @State private var signing: ChantierAmendment?
    @State private var pdf: PDFItem?
    @State private var showsSettings = false

    struct PDFItem: Identifiable { let id = UUID(); let data: Data; let name: String }

    init(chantier: Chantier, company: Company) {
        self.chantier = chantier
        self.company = company
        let cid = chantier.id
        _expenses = Query(filter: #Predicate<ChantierExpense> { $0.chantierID == cid }, sort: \.date, order: .reverse)
        _entries = Query(filter: #Predicate<ChantierTimeEntry> { $0.chantierID == cid }, sort: \.date, order: .reverse)
        _amendments = Query(filter: #Predicate<ChantierAmendment> { $0.chantierID == cid }, sort: \.createdAt, order: .reverse)
    }

    private var prefs: CompanyPrefs { CompanyPrefs(companyID: company.id) }
    private var profit: ChantierProfit {
        PilotageService.profit(chantier: chantier, expenses: expenses, entries: entries, amendments: amendments, prefs: prefs)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            profitCard
            HStack(spacing: 10) {
                Button { showsExpense = true } label: { Label("Ticket", systemImage: "receipt") }
                    .buttonStyle(SecondaryButtonStyle())
                Button { showsHours = true } label: { Label("Heures", systemImage: "clock") }
                    .buttonStyle(SecondaryButtonStyle())
            }
            expensesList
            amendmentsBlock
        }
        .sheet(isPresented: $showsExpense) { ExpenseSheet(chantier: chantier, company: company) }
        .sheet(isPresented: $showsHours) { HoursSheet(chantier: chantier, company: company) }
        .sheet(isPresented: $showsAmendment) {
            AmendmentSheet(chantier: chantier, company: company, count: amendments.count) { signing = $0 }
        }
        .sheet(isPresented: $showsSettings) { PilotageSettingsView(company: company) }
        .fullScreenCover(item: $signing) { amendment in
            AmendmentSignView(amendment: amendment, chantier: chantier, company: company)
        }
        .sheet(item: $pdf) { item in
            DocumentPDFScreen(title: "Avenant", fileName: item.name, pdfData: item.data)
        }
    }

    private var profitCard: some View {
        let p = profit
        let tone: Color = switch p.verdict {
        case .loss: Theme.terracotta
        case .thin: Theme.brass
        default: Theme.emerald
        }
        return VStack(alignment: .leading, spacing: 12) {
            Label("Rentabilité en direct", systemImage: "chart.line.uptrend.xyaxis")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.inkSecondary)
            Text(p.headline)
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(p.verdict == .noData ? Theme.ink : tone)
            if p.hasData {
                Divider().background(Theme.separator)
                row("Chiffre d'affaires (devis + avenants signés)", p.revenueHT)
                row("Matériaux et frais (tickets)", -p.expensesHT)
                row("Main-d'œuvre (\(Formatters.decimal(Decimal(entries.reduce(0.0) { $0 + $1.hours }))) h × \(Formatters.money(Decimal(prefs.hourlyCost), fractionDigits: 0)))", -p.laborCost)
                if p.progress >= 10 && p.progress < 100 {
                    row("Coût projeté à 100 % d'avancement", -p.projectedCost)
                    Text("Projection : coûts actuels ramenés à l'avancement déclaré (\(p.progress) %).")
                        .font(.system(size: 12)).foregroundStyle(Theme.inkTertiary)
                } else if p.progress < 10 {
                    Text("Projection fiable dès 10 % d'avancement. Mettez à jour vos lots.")
                        .font(.system(size: 12)).foregroundStyle(Theme.inkTertiary)
                }
            }
            Button("Coût horaire : \(Formatters.money(Decimal(prefs.hourlyCost), fractionDigits: 0))") { showsSettings = true }
                .font(.system(size: 13, weight: .medium))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }

    private func row(_ title: String, _ value: Decimal) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).font(.system(size: 14)).foregroundStyle(Theme.inkSecondary)
            Spacer(minLength: 8)
            Text(Formatters.money(value, fractionDigits: 0)).font(.system(size: 14, weight: .semibold)).foregroundStyle(Theme.ink)
        }
    }

    private var expensesList: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Tickets et heures").font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.inkSecondary)
            if expenses.isEmpty && entries.isEmpty {
                EmptyStateView(symbol: "receipt", title: "Aucun coût enregistré", message: "Photographiez un ticket de matériaux ou notez vos heures : Pilote compare tout au devis.")
                    .cardSurface()
            } else {
                VStack(spacing: 0) {
                    ForEach(expenses) { expense in
                        HStack(spacing: 12) {
                            if let data = expense.receiptData, let image = UIImage(data: data) {
                                Image(uiImage: image).resizable().scaledToFill().frame(width: 40, height: 40).clipShape(.rect(cornerRadius: 8))
                            } else {
                                Image(systemName: "receipt").frame(width: 40, height: 40).background(Theme.slateTint, in: .rect(cornerRadius: 8))
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text(expense.label.isEmpty ? expense.category.label : expense.label).font(.system(size: 15, weight: .medium))
                                Text("\(expense.category.label) · \(Formatters.dayMonthYear(expense.date))").font(.system(size: 12)).foregroundStyle(Theme.inkSecondary)
                            }
                            Spacer()
                            Text(Formatters.money(expense.amountHT, fractionDigits: 0)).font(.system(size: 15, weight: .semibold))
                        }
                        .padding(.vertical, 8)
                        .contextMenu { Button("Supprimer", systemImage: "trash", role: .destructive) { delete(expense) } }
                        Divider().background(Theme.separator)
                    }
                    ForEach(entries) { entry in
                        HStack {
                            Image(systemName: "clock").frame(width: 40, height: 40).background(Theme.slateTint, in: .rect(cornerRadius: 8))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(entry.note.isEmpty ? "Heures travaillées" : entry.note).font(.system(size: 15, weight: .medium))
                                Text(Formatters.dayMonthYear(entry.date)).font(.system(size: 12)).foregroundStyle(Theme.inkSecondary)
                            }
                            Spacer()
                            Text("\(Formatters.decimal(Decimal(entry.hours))) h").font(.system(size: 15, weight: .semibold))
                        }
                        .padding(.vertical, 8)
                        .contextMenu { Button("Supprimer", systemImage: "trash", role: .destructive) { delete(entry) } }
                        Divider().background(Theme.separator)
                    }
                }
                .cardSurface(padding: 14)
            }
        }
    }

    private var amendmentsBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Avenants").font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.inkSecondary)
            ForEach(amendments) { amendment in
                Button {
                    if amendment.isSigned {
                        pdf = PDFItem(data: AmendmentPDF.render(amendment: amendment, chantier: chantier, company: company), name: "\(amendment.number).pdf")
                    } else {
                        signing = amendment
                    }
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("\(amendment.number) · \(amendment.title)").font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.ink)
                            Text(amendment.signedAt.map { "Signé par \(amendment.signerName) le \(Formatters.dateTime($0))" } ?? "À faire signer").font(.system(size: 12)).foregroundStyle(Theme.inkSecondary)
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 4) {
                            Text("+ \(Formatters.money(amendment.amountHT, fractionDigits: 0)) HT").font(.system(size: 14, weight: .semibold)).foregroundStyle(Theme.ink)
                            StatusChip(label: amendment.isSigned ? "Signé" : "À signer", tone: amendment.isSigned ? .positive : .warning, compact: true)
                        }
                    }
                    .cardSurface(padding: 14)
                }
                .buttonStyle(.plain)
            }
            Button { showsAmendment = true } label: { Label("Nouvel avenant à signer", systemImage: "signature") }
                .buttonStyle(PrimaryButtonStyle())
        }
    }

    private func delete(_ model: some PersistentModel) {
        chantier.modelContext?.delete(model)
        try? chantier.modelContext?.save()
    }
}

// MARK: - Sheets

private func jpegData(from item: PhotosPickerItem?) async -> Data? {
    guard let raw = try? await item?.loadTransferable(type: Data.self), let image = UIImage(data: raw) else { return nil }
    let maxSide: CGFloat = 1400
    let scale = min(1, maxSide / max(image.size.width, image.size.height))
    let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
    let resized = UIGraphicsImageRenderer(size: size).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
    return resized.jpegData(compressionQuality: 0.6)
}

private func parseDecimal(_ text: String) -> Decimal? {
    Decimal(string: text.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces))
}

struct ExpenseSheet: View {
    let chantier: Chantier
    let company: Company
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var label = ""
    @State private var amount = ""
    @State private var date = Date()
    @State private var category: ExpenseCategory = .materials
    @State private var photo: PhotosPickerItem?
    @State private var receipt: Data?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    PhotosPicker(selection: $photo, matching: .images) {
                        if let receipt, let image = UIImage(data: receipt) {
                            Image(uiImage: image).resizable().scaledToFit().frame(maxHeight: 180)
                        } else {
                            Label("Photographier / choisir le ticket", systemImage: "camera.viewfinder")
                        }
                    }
                }
                Section {
                    TextField("Désignation (ex. Placo BA13)", text: $label)
                    TextField("Montant HT en €", text: $amount).keyboardType(.decimalPad)
                    Picker("Catégorie", selection: $category) { ForEach(ExpenseCategory.allCases) { Text($0.label).tag($0) } }
                    DatePicker("Date", selection: $date, displayedComponents: .date)
                }
                Section { Text("Le montant est saisi par vous : la lecture automatique du ticket par IA n'est pas encore branchée.").font(.footnote).foregroundStyle(.secondary) }
            }
            .navigationTitle("Ticket de chantier")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Ajouter") {
                        guard let value = parseDecimal(amount), value > 0 else { return }
                        context.insert(ChantierExpense(companyID: company.id, chantierID: chantier.id, label: label, amountHT: value, date: date, category: category, receiptData: receipt))
                        try? context.save()
                        dismiss()
                    }
                    .disabled((parseDecimal(amount) ?? 0) <= 0)
                }
            }
            .onChange(of: photo) { _, item in Task { receipt = await jpegData(from: item) } }
        }
    }
}

struct HoursSheet: View {
    let chantier: Chantier
    let company: Company
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var hours = ""
    @State private var note = ""
    @State private var date = Date()

    var body: some View {
        NavigationStack {
            Form {
                TextField("Heures travaillées (ex. 7,5)", text: $hours).keyboardType(.decimalPad)
                TextField("Note (ex. Pose des placos)", text: $note)
                DatePicker("Date", selection: $date, displayedComponents: .date)
            }
            .navigationTitle("Heures")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Ajouter") {
                        guard let value = parseDecimal(hours), value > 0 else { return }
                        context.insert(ChantierTimeEntry(companyID: company.id, chantierID: chantier.id, date: date, hours: NSDecimalNumber(decimal: value).doubleValue, note: note))
                        try? context.save()
                        dismiss()
                    }
                    .disabled((parseDecimal(hours) ?? 0) <= 0)
                }
            }
        }
        .presentationDetents([.medium])
    }
}

struct AmendmentSheet: View {
    let chantier: Chantier
    let company: Company
    let count: Int
    let onCreated: (ChantierAmendment) -> Void
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var details = ""
    @State private var amount = ""
    @State private var vat: Decimal = 20

    var body: some View {
        NavigationStack {
            Form {
                TextField("Objet (ex. Prise supplémentaire salon)", text: $title)
                TextField("Description des travaux en plus", text: $details, axis: .vertical).lineLimit(2...5)
                TextField("Montant HT en €", text: $amount).keyboardType(.decimalPad)
                Picker("TVA", selection: $vat) { ForEach(company.enabledVATRates, id: \.self) { Text("\(Formatters.decimal($0)) %").tag($0) } }
            }
            .navigationTitle("Nouvel avenant")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Faire signer") {
                        guard let value = parseDecimal(amount), value > 0 else { return }
                        let year = Calendar.current.component(.year, from: Date())
                        let amendment = ChantierAmendment(companyID: company.id, chantierID: chantier.id, number: "AV-\(year)-\(String(format: "%03d", count + 1))", title: title, details: details, amountHT: value, vatRate: vat)
                        context.insert(amendment)
                        try? context.save()
                        dismiss()
                        onCreated(amendment)
                    }
                    .disabled((parseDecimal(amount) ?? 0) <= 0 || title.isEmpty)
                }
            }
            .onAppear { vat = company.chargesVAT ? company.defaultVATRate : 0 }
        }
    }
}

// MARK: - Signature

struct SignaturePad: View {
    @Binding var strokes: [[CGPoint]]

    var body: some View {
        Canvas { ctx, _ in
            for stroke in strokes where stroke.count > 1 {
                var path = Path()
                path.move(to: stroke[0])
                stroke.dropFirst().forEach { path.addLine(to: $0) }
                ctx.stroke(path, with: .color(.black), style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
            }
        }
        .background(.white, in: .rect(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.separator))
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    if value.translation == .zero { strokes.append([value.location]) }
                    else if !strokes.isEmpty { strokes[strokes.count - 1].append(value.location) }
                }
        )
    }

    static func png(strokes: [[CGPoint]], size: CGSize) -> Data? {
        UIGraphicsImageRenderer(size: size).pngData { _ in
            UIColor.white.setFill()
            UIRectFill(CGRect(origin: .zero, size: size))
            UIColor.black.setStroke()
            for stroke in strokes where stroke.count > 1 {
                let path = UIBezierPath()
                path.lineWidth = 3
                path.lineCapStyle = .round
                path.move(to: stroke[0])
                stroke.dropFirst().forEach { path.addLine(to: $0) }
                path.stroke()
            }
        }
    }
}

/// Handed to the client: they read the extra, its price, and sign with a finger.
struct AmendmentSignView: View {
    let amendment: ChantierAmendment
    let chantier: Chantier
    let company: Company
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var strokes: [[CGPoint]] = []
    @State private var accepted = false
    @State private var padSize = CGSize(width: 320, height: 160)

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Avenant au chantier « \(chantier.name) »").font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.inkSecondary)
                    Text(amendment.title).font(.system(size: 26, weight: .bold))
                    if !amendment.details.isEmpty { Text(amendment.details).font(.system(size: 16)) }
                    VStack(alignment: .leading, spacing: 6) {
                        HStack { Text("Montant HT"); Spacer(); Text(Formatters.money(amendment.amountHT)) }
                        HStack { Text("TVA \(Formatters.decimal(amendment.vatRate)) %"); Spacer(); Text(Formatters.money(amendment.amountTTC - amendment.amountHT)) }
                        Divider()
                        HStack { Text("Total TTC").bold(); Spacer(); Text(Formatters.money(amendment.amountTTC)).bold() }
                    }
                    .font(.system(size: 16))
                    .cardSurface()
                    TextField("Nom et prénom du signataire", text: $name)
                        .textFieldStyle(.roundedBorder)
                    Toggle("Lu et approuvé, bon pour accord", isOn: $accepted)
                    HStack {
                        Text("Signature").font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.inkSecondary)
                        Spacer()
                        Button("Effacer") { strokes = [] }.font(.system(size: 13))
                    }
                    SignaturePad(strokes: $strokes)
                        .frame(height: 170)
                        .background(GeometryReader { geo in Color.clear.onAppear { padSize = geo.size } })
                    Button("Signer l'avenant") { sign() }
                        .buttonStyle(PrimaryButtonStyle(isEnabled: canSign))
                        .disabled(!canSign)
                    Text("La date, l'heure et la signature sont enregistrées avec l'avenant.").font(.system(size: 12)).foregroundStyle(Theme.inkTertiary)
                }
                .padding(Theme.hMargin)
            }
            .canvasBackground()
            .navigationTitle("Signature")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Plus tard") { dismiss() } } }
        }
    }

    private var canSign: Bool { accepted && !name.trimmingCharacters(in: .whitespaces).isEmpty && strokes.contains { $0.count > 3 } }

    private func sign() {
        amendment.signerName = name
        amendment.signatureData = SignaturePad.png(strokes: strokes, size: padSize)
        amendment.signedAt = Date()
        try? context.save()
        dismiss()
    }
}

enum AmendmentPDF {
    static func render(amendment: ChantierAmendment, chantier: Chantier, company: Company) -> Data {
        let page = CGRect(x: 0, y: 0, width: 595, height: 842)
        return UIGraphicsPDFRenderer(bounds: page).pdfData { ctx in
            ctx.beginPage()
            var y: CGFloat = 50
            func draw(_ text: String, size: CGFloat, bold: Bool = false, color: UIColor = .black) {
                let attrs: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: size, weight: bold ? .bold : .regular), .foregroundColor: color]
                let rect = CGRect(x: 50, y: y, width: 495, height: 400)
                let bounds = (text as NSString).boundingRect(with: rect.size, options: .usesLineFragmentOrigin, attributes: attrs, context: nil)
                (text as NSString).draw(in: CGRect(x: 50, y: y, width: 495, height: bounds.height), withAttributes: attrs)
                y += bounds.height + 10
            }
            draw(company.displayName, size: 18, bold: true, color: UIColor(hex: 0x0E6F5C))
            draw("\(company.fullAddress)\nSIRET \(company.siret)", size: 10, color: .darkGray)
            y += 16
            draw("AVENANT \(amendment.number)", size: 24, bold: true)
            draw("Chantier : \(chantier.name) — \(chantier.clientLabel)", size: 12)
            draw("Établi le \(Formatters.dayMonthYear(amendment.createdAt))", size: 12, color: .darkGray)
            y += 10
            draw(amendment.title, size: 16, bold: true)
            if !amendment.details.isEmpty { draw(amendment.details, size: 13) }
            y += 10
            draw("Montant HT : \(Formatters.money(amendment.amountHT))\nTVA \(Formatters.decimal(amendment.vatRate)) % : \(Formatters.money(amendment.amountTTC - amendment.amountHT))\nTotal TTC : \(Formatters.money(amendment.amountTTC))", size: 14, bold: true)
            y += 20
            draw("Bon pour accord. Les travaux supplémentaires ci-dessus s'ajoutent au devis initial.", size: 12)
            if let signedAt = amendment.signedAt {
                draw("Signé par \(amendment.signerName) le \(Formatters.dateTime(signedAt))", size: 12, bold: true)
                if let data = amendment.signatureData, let image = UIImage(data: data) {
                    image.draw(in: CGRect(x: 50, y: y, width: 240, height: 240 * image.size.height / max(image.size.width, 1)))
                }
            }
        }
    }
}
