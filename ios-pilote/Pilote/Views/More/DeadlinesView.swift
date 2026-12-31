import SwiftData
import SwiftUI

/// V3 — administrative deadlines. Pilote never invents an official date: every
/// entry is created by the user and clearly labelled as a personal reminder.
struct DeadlinesView: View {
    let company: Company

    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext
    @Query private var deadlines: [TaxDeadline]
    @State private var isCreating = false

    init(company: Company) {
        self.company = company
        let id = company.id
        _deadlines = Query(filter: #Predicate<TaxDeadline> { $0.companyID == id }, sort: \.dueDate)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                InfoNote(
                    text: "Pilote n'affiche aucune date officielle qu'il n'a pas reçue d'une source vérifiée. Ces rappels sont ceux que vous configurez vous-même.",
                    symbol: "info.circle"
                )

                if deadlines.isEmpty {
                    EmptyStateView(
                        symbol: "calendar.badge.exclamationmark",
                        title: "Aucune échéance",
                        message: "Ajoutez vos échéances TVA, URSSAF ou CFE pour recevoir un rappel avant la date.",
                        actionLabel: "Ajouter une échéance",
                        action: { isCreating = true }
                    )
                } else {
                    ForEach(deadlines) { deadline in
                        DeadlineRow(deadline: deadline) {
                            deadline.isDone.toggle()
                            appState.save()
                        }
                        .contextMenu {
                            Button(role: .destructive) {
                                modelContext.delete(deadline)
                                appState.save()
                            } label: {
                                Label("Supprimer", systemImage: "trash")
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, Theme.hMargin)
            .padding(.bottom, 28)
        }
        .canvasBackground()
        .navigationTitle("Échéances")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { isCreating = true } label: { Image(systemName: "plus") }
                    .accessibilityLabel("Ajouter une échéance")
            }
        }
        .sheet(isPresented: $isCreating) {
            DeadlineEditorView(company: company)
        }
    }
}

private struct DeadlineRow: View {
    let deadline: TaxDeadline
    let toggle: () -> Void

    private var daysLeft: Int {
        Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: Date()), to: deadline.dueDate).day ?? 0
    }

    var body: some View {
        HStack(spacing: 12) {
            Button(action: toggle) {
                Image(systemName: deadline.isDone ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 22))
                    .foregroundStyle(deadline.isDone ? Theme.emerald : Theme.separator)
            }
            .accessibilityLabel(deadline.isDone ? "Marquer comme à faire" : "Marquer comme fait")

            VStack(alignment: .leading, spacing: 3) {
                Text(deadline.title)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(Theme.ink)
                    .strikethrough(deadline.isDone)
                Text("\(deadline.kind.label) · \(Formatters.dayMonthYear(deadline.dueDate))")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.inkSecondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 4) {
                if !deadline.isDone {
                    Text(daysLeft >= 0 ? "dans \(Formatters.plural(daysLeft, "jour", "jours"))" : "en retard")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(daysLeft < 0 ? Theme.terracotta : (daysLeft <= 7 ? Theme.brass : Theme.inkSecondary))
                }
                StatusChip(label: deadline.confidence.label, tone: .neutral, compact: true)
            }
        }
        .cardSurface()
    }
}

private struct DeadlineEditorView: View {
    let company: Company

    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var kind: DeadlineKind = .vat
    @State private var title = ""
    @State private var dueDate = Date()
    @State private var reminderDays = 7
    @State private var note = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Type")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Theme.inkSecondary)
                        Picker("Type", selection: $kind) {
                            ForEach(DeadlineKind.allCases) { option in
                                Text(option.label).tag(option)
                            }
                        }
                        .pickerStyle(.menu)
                        .tint(Theme.ink)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .cardSurface()

                    VStack(spacing: 14) {
                        FormTextField(title: "Intitulé", text: $title)
                        DatePicker("Date limite", selection: $dueDate, displayedComponents: .date)
                            .environment(\.locale, Formatters.locale)
                        Stepper("Rappel \(reminderDays) jours avant", value: $reminderDays, in: 1...30)
                        FormTextField(title: "Note", text: $note)
                    }
                    .cardSurface()

                    InfoNote(text: "Cette échéance sera enregistrée comme un rappel personnel, distinct d'une information officielle.")
                }
                .padding(.horizontal, Theme.hMargin)
                .padding(.bottom, 28)
            }
            .canvasBackground()
            .navigationTitle("Nouvelle échéance")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Ajouter") { save() }
                        .fontWeight(.semibold)
                        .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear { title = kind.label }
        }
    }

    private func save() {
        let deadline = TaxDeadline(
            companyID: company.id,
            kind: kind,
            title: title,
            dueDate: dueDate,
            confidence: .userDefined,
            reminderDaysBefore: reminderDays,
            noteText: note
        )
        modelContext.insert(deadline)
        if let fireDate = Calendar.current.date(byAdding: .day, value: -reminderDays, to: dueDate) {
            NotificationService.shared.post(
                title: "\(kind.label) à préparer",
                body: "\(title) — échéance le \(Formatters.dayMonthYear(dueDate))",
                symbol: "calendar",
                category: .deadline,
                companyID: company.id,
                relatedEntityID: deadline.id,
                context: modelContext,
                fireAt: fireDate
            )
        }
        appState.save()
        dismiss()
    }
}
