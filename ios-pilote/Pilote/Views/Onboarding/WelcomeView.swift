import SwiftUI

/// First-run screen. Calm confidence: one message, one action.
struct WelcomeView: View {
    var onStart: () -> Void
    var onSignIn: () -> Void
    var onDemo: () -> Void
    @State private var curveProgress: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 24)

            Text("Pilote")
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .foregroundStyle(Theme.emerald)
                .kerning(0.5)
                .padding(.bottom, 28)

            Text("Gérez votre entreprise sans perdre de temps.")
                .font(.system(size: 34, weight: .bold))
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 28)

            Text("Devis, factures, paiements et trésorerie au même endroit.")
                .font(.system(size: 16))
                .foregroundStyle(Theme.inkSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
                .padding(.top, 14)

            RisingCurve(progress: curveProgress)
                .frame(height: 220)
                .padding(.horizontal, 28)
                .padding(.top, 28)
                .accessibilityHidden(true)

            Spacer(minLength: 16)

            VStack(spacing: 12) {
                Button("Commencer", action: onStart)
                    .buttonStyle(PrimaryButtonStyle())

                Button {
                    onDemo()
                } label: {
                    Label("Essayer la démo sans compte", systemImage: "wand.and.stars")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.brass)
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .background(Theme.brassTint, in: .rect(cornerRadius: 16))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16)
                                .stroke(Theme.brass.opacity(0.35), lineWidth: 1)
                        )
                }
                .accessibilityLabel("Essayer la démonstration sans créer de compte")

                Button("J'ai déjà un compte", action: onSignIn)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Theme.inkSecondary)
            }
            .padding(.horizontal, Theme.hMargin)
            .padding(.bottom, 12)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            LinearGradient(
                colors: [Theme.canvas, Theme.emerald.opacity(0.06)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
        )
        .onAppear {
            guard !reduceMotion else {
                curveProgress = 1
                return
            }
            withAnimation(.easeOut(duration: 1.4)) { curveProgress = 1 }
        }
    }
}

/// Abstract rising area curve with a single brass dot at its peak.
private struct RisingCurve: View {
    var progress: CGFloat

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let height = geometry.size.height
            let points: [CGPoint] = [
                CGPoint(x: 0, y: height * 0.78),
                CGPoint(x: width * 0.18, y: height * 0.70),
                CGPoint(x: width * 0.34, y: height * 0.50),
                CGPoint(x: width * 0.52, y: height * 0.46),
                CGPoint(x: width * 0.70, y: height * 0.28),
                CGPoint(x: width * 0.88, y: height * 0.13),
                CGPoint(x: width, y: height * 0.05)
            ]

            ZStack(alignment: .topLeading) {
                ForEach(0..<4, id: \.self) { index in
                    Rectangle()
                        .fill(Theme.separator)
                        .frame(height: 0.6)
                        .offset(y: height * (0.18 + CGFloat(index) * 0.2))
                }

                curvePath(points, close: true, height: height)
                    .fill(
                        LinearGradient(
                            colors: [Theme.emerald.opacity(0.28), Theme.emerald.opacity(0.02)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .mask(alignment: .leading) {
                        Rectangle().frame(width: width * progress)
                    }

                curvePath(points, close: false, height: height)
                    .trim(from: 0, to: progress)
                    .stroke(Theme.emerald, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))

                Circle()
                    .fill(Theme.brass)
                    .frame(width: 12, height: 12)
                    .position(x: width, y: height * 0.05)
                    .opacity(progress > 0.95 ? 1 : 0)
                    .animation(.spring(response: 0.4, dampingFraction: 0.6), value: progress)
            }
        }
    }

    private func curvePath(_ points: [CGPoint], close: Bool, height: CGFloat) -> Path {
        var path = Path()
        guard let first = points.first else { return path }
        path.move(to: first)
        for index in 1..<points.count {
            let previous = points[index - 1]
            let current = points[index]
            let control1 = CGPoint(x: previous.x + (current.x - previous.x) / 2, y: previous.y)
            let control2 = CGPoint(x: previous.x + (current.x - previous.x) / 2, y: current.y)
            path.addCurve(to: current, control1: control1, control2: control2)
        }
        if close, let last = points.last {
            path.addLine(to: CGPoint(x: last.x, y: height))
            path.addLine(to: CGPoint(x: first.x, y: height))
            path.closeSubpath()
        }
        return path
    }
}
