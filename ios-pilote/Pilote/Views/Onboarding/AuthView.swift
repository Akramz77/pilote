import SwiftUI

/// Account creation and sign-in. Email + password work today; third-party
/// providers show their real configuration state instead of a fake button.
struct AuthView: View {
    enum Mode {
        case signUp
        case signIn
    }

    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    @State var mode: Mode
    @State private var firstName: String = ""
    @State private var lastName: String = ""
    @State private var email: String = ""
    @State private var password: String = ""
    @State private var errorMessage: String?
    @State private var isWorking: Bool = false
    @FocusState private var focusedField: Field?

    private enum Field: Hashable {
        case firstName, lastName, email, password
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(mode == .signUp ? "Créer votre compte" : "Bon retour")
                            .font(.system(size: 28, weight: .bold))
                            .foregroundStyle(Theme.ink)
                        Text(mode == .signUp
                             ? "Vos données restent sur votre appareil, protégées par le trousseau iOS."
                             : "Connectez-vous pour retrouver vos documents.")
                            .font(.system(size: 15))
                            .foregroundStyle(Theme.inkSecondary)
                    }

                    VStack(spacing: 12) {
                        if mode == .signUp {
                            HStack(spacing: 12) {
                                FormTextField(title: "Prénom", text: $firstName, contentType: .givenName)
                                    .focused($focusedField, equals: .firstName)
                                FormTextField(title: "Nom", text: $lastName, contentType: .familyName)
                                    .focused($focusedField, equals: .lastName)
                            }
                        }
                        FormTextField(title: "E-mail", text: $email, contentType: .emailAddress, keyboard: .emailAddress)
                            .focused($focusedField, equals: .email)
                        FormSecureField(title: "Mot de passe", text: $password)
                            .focused($focusedField, equals: .password)
                        if mode == .signUp {
                            Text("8 caractères minimum.")
                                .font(.system(size: 12))
                                .foregroundStyle(Theme.inkTertiary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .cardSurface()

                    if let errorMessage {
                        Label(errorMessage, systemImage: "exclamationmark.circle")
                            .font(.system(size: 14))
                            .foregroundStyle(Theme.terracotta)
                            .transition(.opacity)
                    }

                    Button {
                        submit()
                    } label: {
                        if isWorking {
                            ProgressView().tint(.white)
                        } else {
                            Text(mode == .signUp ? "Créer mon compte" : "Se connecter")
                        }
                    }
                    .buttonStyle(PrimaryButtonStyle(isEnabled: isFormValid))
                    .disabled(!isFormValid || isWorking)

                    providersSection

                    Button {
                        withAnimation { mode = mode == .signUp ? .signIn : .signUp }
                        errorMessage = nil
                    } label: {
                        Text(mode == .signUp ? "J'ai déjà un compte" : "Créer un compte")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(Theme.emerald)
                            .frame(maxWidth: .infinity)
                    }
                    .padding(.top, 4)
                }
                .padding(Theme.hMargin)
            }
            .canvasBackground()
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(mode == .signUp ? "Inscription" : "Connexion")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fermer") { dismiss() }
                }
            }
        }
    }

    private var providersSection: some View {
        VStack(spacing: 10) {
            HStack {
                Rectangle().fill(Theme.separator).frame(height: 0.7)
                Text("ou")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.inkTertiary)
                Rectangle().fill(Theme.separator).frame(height: 0.7)
            }

            ProviderButton(
                title: "Continuer avec Apple",
                systemImage: "apple.logo",
                isConfigured: SocialAuthProviderRegistry.appleIsConfigured
            ) {
                errorMessage = AuthError.providerUnavailable("Sign in with Apple").localizedDescription
            }

            ProviderButton(
                title: "Continuer avec Google",
                systemImage: "globe",
                isConfigured: SocialAuthProviderRegistry.googleIsConfigured
            ) {
                errorMessage = AuthError.providerUnavailable("Google Sign-In").localizedDescription
            }

            Text("Les connexions Apple et Google nécessitent une configuration de compte développeur. L'architecture est prête, elles s'activeront sans changer vos données.")
                .font(.system(size: 11))
                .foregroundStyle(Theme.inkTertiary)
                .multilineTextAlignment(.center)
        }
    }

    private var isFormValid: Bool {
        guard LocalAuthService.isValidEmail(email.trimmingCharacters(in: .whitespaces)) else { return false }
        guard password.count >= (mode == .signUp ? 8 : 1) else { return false }
        if mode == .signUp, firstName.trimmingCharacters(in: .whitespaces).isEmpty { return false }
        return true
    }

    private func submit() {
        isWorking = true
        errorMessage = nil
        do {
            if mode == .signUp {
                try appState.signUp(email: email, password: password, firstName: firstName, lastName: lastName)
            } else {
                try appState.signIn(email: email, password: password)
            }
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
        isWorking = false
    }
}

private struct ProviderButton: View {
    let title: String
    let systemImage: String
    let isConfigured: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: systemImage)
                Text(title)
                if !isConfigured {
                    Text("à configurer")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Theme.inkSecondary)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Theme.slateTint, in: .capsule)
                }
            }
            .font(.system(size: 15, weight: .medium))
            .foregroundStyle(Theme.ink)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(Theme.surface, in: .rect(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.separator, lineWidth: 1))
        }
    }
}

// MARK: - Reusable fields

struct FormTextField: View {
    let title: String
    @Binding var text: String
    var contentType: UITextContentType?
    var keyboard: UIKeyboardType = .default
    var autocapitalization: TextInputAutocapitalization = .sentences

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Theme.inkSecondary)
            TextField("", text: $text)
                .font(.system(size: 16))
                .foregroundStyle(Theme.ink)
                .textContentType(contentType)
                .keyboardType(keyboard)
                .textInputAutocapitalization(keyboard == .emailAddress ? .never : autocapitalization)
                .autocorrectionDisabled(keyboard == .emailAddress)
                .frame(minHeight: 26)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(title)
    }
}

struct FormSecureField: View {
    let title: String
    @Binding var text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Theme.inkSecondary)
            SecureField("", text: $text)
                .font(.system(size: 16))
                .foregroundStyle(Theme.ink)
                .textContentType(.password)
                .frame(minHeight: 26)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(title)
    }
}
