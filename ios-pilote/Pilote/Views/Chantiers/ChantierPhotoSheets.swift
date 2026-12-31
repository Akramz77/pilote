import PhotosUI
import SwiftData
import SwiftUI

// MARK: - Photo picker (PHPicker: no permission prompt needed)

struct SitePhotoPicker: View {
    @State private var selection: PhotosPickerItem?
    let onPick: (Data) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                Image(systemName: "camera.viewfinder")
                    .font(.system(size: 40, weight: .light))
                    .foregroundStyle(Theme.emerald)
                Text("Choisissez la photo du jour du chantier.")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.inkSecondary)
                    .multilineTextAlignment(.center)
                PhotosPicker(selection: $selection, matching: .images) {
                    Text("Choisir dans la photothèque")
                }
                .buttonStyle(PrimaryButtonStyle())
                .padding(.horizontal, Theme.hMargin)
            }
            .padding(20)
            .canvasBackground()
            .navigationTitle("Photo chantier")
            .navigationBarTitleDisplayMode(.inline)
        }
        .onChange(of: selection) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self), !data.isEmpty {
                    onPick(data)
                    dismiss()
                }
            }
        }
    }
}

// MARK: - Register a new photo (caption step)

struct NewPhotoSheet: View {
    let chantier: Chantier
    let imageData: Data

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @State private var caption = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if let image = UIImage(data: imageData) {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                            .frame(maxHeight: 260)
                            .clipped()
                            .clipShape(.rect(cornerRadius: Theme.tileRadius))
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Légende")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Theme.inkSecondary)
                        TextField("Ex. Pose de l'ITE façade nord", text: $caption, axis: .vertical)
                            .font(.system(size: 15))
                            .lineLimit(1...3)
                            .padding(12)
                            .background(Theme.slateTint.opacity(0.6), in: .rect(cornerRadius: 12))
                    }
                    .cardSurface()
                }
                .padding(.horizontal, Theme.hMargin)
            }
            .canvasBackground()
            .navigationTitle("Nouvelle photo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Ajouter") { save() }
                        .fontWeight(.semibold)
                }
            }
        }
    }

    private func save() {
        let photo = ChantierPhoto(imageData: imageData, caption: caption)
        ChantierService.registerPhoto(photo, in: chantier)
        try? modelContext.save()
        dismiss()
    }
}

// MARK: - Analysis sheet

/// Shows the photo and its AI analysis; runs or re-runs the analysis
/// behind the shared personal-data consent guard.
struct PhotoAnalysisSheet: View {
    let chantier: Chantier
    @Bindable var photo: ChantierPhoto

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @State private var isAnalyzing = false
    @State private var errorMessage: String?
    @State private var showsConsent = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if let image = UIImage(data: photo.imageData) {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .frame(maxHeight: 280)
                            .clipShape(.rect(cornerRadius: Theme.tileRadius))
                    }

                    if !photo.caption.isEmpty {
                        Text(photo.caption)
                            .font(.system(size: 13))
                            .foregroundStyle(Theme.inkSecondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    analysisSection

                    if let errorMessage {
                        InlineErrorView(message: errorMessage, retryLabel: "Réessayer") {
                            analyze()
                        }
                    }

                    Button {
                        analyze()
                    } label: {
                        HStack(spacing: 8) {
                            if isAnalyzing {
                                ProgressView().tint(.white)
                            } else {
                                Image(systemName: "sparkles")
                            }
                            Text(photo.analyzedAt == nil ? "Analyser avec l'IA" : "Relancer l'analyse")
                        }
                    }
                    .buttonStyle(PrimaryButtonStyle(tint: Theme.azure))
                    .disabled(isAnalyzing)

                    Text("La photo est envoyée à un service d'analyse IA uniquement avec votre accord. L'estimation est indicative : elle ne remplace pas le constat sur place.")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.inkTertiary)
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal, Theme.hMargin)
                .padding(.bottom, 24)
            }
            .canvasBackground()
            .navigationTitle("Analyse de la photo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Terminé") { dismiss() }
                }
            }
            .sheet(isPresented: $showsConsent) {
                AIConsentSheet {
                    showsConsent = false
                    analyze()
                } onDecline: {
                    showsConsent = false
                }
            }
        }
    }

    @ViewBuilder
    private var analysisSection: some View {
        if photo.analyzedAt != nil {
            FollowUpCard(photo: photo)
        } else if !isAnalyzing && errorMessage == nil {
            VStack(spacing: 10) {
                Image(systemName: "wand.and.stars")
                    .font(.system(size: 26, weight: .light))
                    .foregroundStyle(Theme.azure)
                Text("Pas encore analysée")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                Text("L'IA estimera l'avancement du chantier, signalera les points à surveiller et proposera la prochaine étape.")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.inkSecondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .cardSurface()
        } else if isAnalyzing {
            VStack(spacing: 10) {
                ProgressView().tint(Theme.azure)
                Text("Analyse de la photo…")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.inkSecondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 24)
            .cardSurface()
        }
    }

    private func analyze() {
        guard !isAnalyzing else { return }
        errorMessage = nil
        guard AIConsent.state != nil else {
            showsConsent = true
            return
        }
        guard AIConsent.isGranted else {
            errorMessage = AIServiceError.consentNotGranted.localizedDescription
            return
        }
        isAnalyzing = true
        Task {
            defer { isAnalyzing = false }
            do {
                let analysis = try await AIService.analyzeSitePhoto(
                    jpegData: photo.imageData,
                    lotNames: chantier.sortedLots.map(\.name),
                    knownProgress: chantier.globalProgress
                )
                ChantierService.apply(analysis, to: photo)
                try? modelContext.save()
            } catch {
                errorMessage = (error as? AIServiceError)?.errorDescription
                    ?? error.localizedDescription
            }
        }
    }
}

// MARK: - Consent sheet (first use)

/// Explains exactly what leaves the device before the first AI transmission.
struct AIConsentSheet: View {
    let onAccept: () -> Void
    let onDecline: () -> Void

    var body: some View {
        VStack(spacing: 18) {
            ZStack {
                Circle()
                    .fill(Theme.azureTint)
                    .frame(width: 76, height: 76)
                Image(systemName: "sparkles")
                    .font(.system(size: 30, weight: .light))
                    .foregroundStyle(Theme.azure)
            }
            .padding(.top, 32)

            Text("Autoriser l'analyse IA")
                .font(.system(size: 21, weight: .bold))
                .foregroundStyle(Theme.ink)

            VStack(alignment: .leading, spacing: 12) {
                consentRow("camera", "La photo du chantier est envoyée à Google Gemini (via le serveur de Pilote) pour estimer l'avancement et les risques.")
                consentRow("text.quote", "Les descriptions que vous tapez pour générer un devis sont envoyées à Google Gemini.")
                consentRow("lock.shield", "Rien n'est envoyé tant que vous n'utilisez pas ces fonctions, et vous pouvez retirer votre accord à tout moment dans Plus › IA & confidentialité.")
                consentRow("person.2.slash", "Évitez de photographier des personnes ; vous restez responsable du contenu que vous envoyez.")
            }
            .padding(16)
            .background(Theme.surface, in: .rect(cornerRadius: Theme.cardRadius))
            .padding(.horizontal, Theme.hMargin)

            Spacer()

            Button("Autoriser et continuer", action: {
                AIConsent.state = true
                onAccept()
            })
            .buttonStyle(PrimaryButtonStyle(tint: Theme.azure))
            .padding(.horizontal, Theme.hMargin)

            Button("Plus tard") {
                AIConsent.state = false
                onDecline()
            }
            .font(.system(size: 15, weight: .medium))
            .foregroundStyle(Theme.inkSecondary)
            .padding(.bottom, 24)
        }
        .canvasBackground()
        .presentationDetents([.large])
    }

    private func consentRow(_ symbol: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.azure)
                .frame(width: 26, height: 26)
                .background(Theme.azureTint, in: .circle)
            Text(text)
                .font(.system(size: 13))
                .foregroundStyle(Theme.inkSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

// MARK: - Settings page (withdraw at any time)

/// Plus › IA & confidentialité : persistent, easily reachable withdrawal control.
struct AIConsentView: View {
    @State private var isGranted = AIConsent.isGranted

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Transmissions vers l'IA")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                    Text("L'analyse des photos de chantier et la génération de devis envoient vos contenus à un service d'analyse IA, via le proxy sécurisé de Rork. Sans accord, ces fonctions restent indisponibles et rien ne quitte votre iPhone ; tout le reste de l'application continue de fonctionner hors ligne.")
                        .font(.system(size: 14))
                        .foregroundStyle(Theme.inkSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .cardSurface()

                Toggle(isOn: Binding(
                    get: { isGranted },
                    set: { newValue in
                        AIConsent.state = newValue
                        isGranted = newValue
                    }
                )) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Autoriser l'analyse IA et la génération de devis")
                            .font(.system(size: 15, weight: .medium))
                        Text(isGranted ? "Accord donné — vous pouvez le retirer ici à tout moment." : "Aucune donnée n'est envoyée aux services IA.")
                            .font(.system(size: 12))
                            .foregroundStyle(Theme.inkSecondary)
                    }
                }
                .tint(Theme.azure)
                .cardSurface()
            }
            .padding(.horizontal, Theme.hMargin)
            .padding(.bottom, 24)
        }
        .canvasBackground()
        .navigationTitle("IA & confidentialité")
        .navigationBarTitleDisplayMode(.inline)
    }
}
