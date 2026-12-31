import SwiftData
import SwiftUI

/// Root router: bootstrap → authentication → onboarding → application.
struct ContentView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @State private var isPresentingAuth = false
    @State private var authMode: AuthView.Mode = .signUp

    var body: some View {
        Group {
            if appState.isBootstrapping {
                LaunchPlaceholder()
            } else if !appState.isAuthenticated {
                WelcomeView(
                    onStart: {
                        authMode = .signUp
                        isPresentingAuth = true
                    },
                    onSignIn: {
                        authMode = .signIn
                        isPresentingAuth = true
                    },
                    onDemo: {
                        appState.enterDemoFromWelcome()
                    }
                )
                .transition(.opacity)
            } else if appState.needsOnboarding {
                OnboardingFlowView()
                    .transition(.opacity)
            } else {
                RootTabView()
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: appState.isAuthenticated)
        .animation(.easeInOut(duration: 0.25), value: appState.needsOnboarding)
        .sheet(isPresented: $isPresentingAuth) {
            AuthView(mode: authMode)
        }
        .task {
            appState.bootstrap(context: modelContext)
            await NotificationService.shared.refreshAuthorizationStatus()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { appState.refreshDerivedState() }
        }
    }
}

private struct LaunchPlaceholder: View {
    var body: some View {
        VStack(spacing: 16) {
            Text("Pilote")
                .font(.system(size: 24, weight: .bold, design: .rounded))
                .foregroundStyle(Theme.emerald)
            ProgressView()
                .tint(Theme.emerald)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .canvasBackground()
    }
}

/// The five top-level destinations.
enum AppTab: Hashable {
    case home, pilotage, chantiers, documents, more
}

struct RootTabView: View {
    @Environment(AppState.self) private var appState
    @State private var selection: AppTab = .home
    @State private var isConfirmingDemoExit = false
    private var flags: FeatureFlags { FeatureFlags.shared }

    var body: some View {
        VStack(spacing: 0) {
            if appState.isDemoMode {
                DemoBanner { isConfirmingDemoExit = true }
            }
            TabView(selection: $selection) {
            DashboardView(selectedTab: $selection)
                .tabItem { Label("Accueil", systemImage: "house") }
                .tag(AppTab.home)

            PilotageView(selectedTab: $selection)
                .tabItem { Label("Pilotage", systemImage: "gauge.with.dots.needle.67percent") }
                .tag(AppTab.pilotage)

            ChantiersView()
                .tabItem { Label("Chantiers", systemImage: "hammer") }
                .tag(AppTab.chantiers)

            DocumentsView()
                .tabItem { Label("Documents", systemImage: "folder") }
                .tag(AppTab.documents)

            MoreView()
                .tabItem { Label("Plus", systemImage: "ellipsis") }
                .tag(AppTab.more)
            }
            .tint(Theme.emerald)
        }
        .confirmationDialog(
            "Quitter le mode démonstration ?",
            isPresented: $isConfirmingDemoExit,
            titleVisibility: .visible
        ) {
            Button("Quitter et conserver les données", role: .none) {
                appState.leaveDemoMode(deleteData: false)
            }
            Button("Quitter et supprimer", role: .destructive) {
                appState.leaveDemoMode(deleteData: true)
            }
            Button("Annuler", role: .cancel) {}
        } message: {
            Text("Vos données réelles n'ont jamais été mélangées aux données de démonstration.")
        }
    }
}

private struct DemoBanner: View {
    let onExit: () -> Void

    var body: some View {
        Button(action: onExit) {
            HStack(spacing: 6) {
                Text("Mode démonstration — données fictives")
                Text("· Quitter")
                    .fontWeight(.bold)
                    .underline()
            }
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(Theme.brass)
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .background(Theme.brassTint, in: .capsule)
        }
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity)
        .background(.thinMaterial)
        .accessibilityLabel("Mode démonstration activé, les données sont fictives. Activer pour quitter la démonstration.")
    }
}
