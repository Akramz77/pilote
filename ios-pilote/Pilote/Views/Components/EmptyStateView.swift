import SwiftUI

/// Every empty surface guides the user toward the next useful action.
struct EmptyStateView: View {
    let symbol: String
    let title: String
    let message: String
    var actionLabel: String?
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(Theme.emeraldTint)
                    .frame(width: 76, height: 76)
                Image(systemName: symbol)
                    .font(.system(size: 30, weight: .light))
                    .foregroundStyle(Theme.emerald)
            }
            .accessibilityHidden(true)

            Text(title)
                .font(.system(size: 19, weight: .semibold))
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.center)

            Text(message)
                .font(.system(size: 14))
                .foregroundStyle(Theme.inkSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 300)

            if let actionLabel, let action {
                Button(actionLabel, action: action)
                    .buttonStyle(PrimaryButtonStyle())
                    .frame(maxWidth: 260)
                    .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
        .padding(.horizontal, 20)
    }
}

/// Shimmering placeholder used while data is being prepared.
struct SkeletonBlock: View {
    var height: CGFloat = 16
    var radius: CGFloat = 8
    @State private var phase: CGFloat = -1

    var body: some View {
        RoundedRectangle(cornerRadius: radius)
            .fill(Theme.slateTint)
            .frame(height: height)
            .overlay(
                LinearGradient(
                    colors: [.clear, Color.white.opacity(0.45), .clear],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .offset(x: phase * 220)
                .clipShape(.rect(cornerRadius: radius))
            )
            .onAppear {
                withAnimation(.linear(duration: 1.4).repeatForever(autoreverses: false)) {
                    phase = 1.6
                }
            }
            .accessibilityHidden(true)
    }
}

struct DocumentListSkeleton: View {
    var body: some View {
        VStack(spacing: 12) {
            ForEach(0..<4, id: \.self) { _ in
                HStack(spacing: 12) {
                    RoundedRectangle(cornerRadius: 12).fill(Theme.slateTint).frame(width: 44, height: 44)
                    VStack(alignment: .leading, spacing: 8) {
                        SkeletonBlock(height: 14)
                        SkeletonBlock(height: 10).frame(width: 140)
                    }
                    Spacer()
                }
                .cardSurface()
            }
        }
    }
}

/// Inline, recoverable error presentation.
struct InlineErrorView: View {
    let message: String
    var retryLabel: String = "Réessayer"
    var retry: (() -> Void)?

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 22))
                .foregroundStyle(Theme.terracotta)
            Text(message)
                .font(.system(size: 14))
                .foregroundStyle(Theme.inkSecondary)
                .multilineTextAlignment(.center)
            if let retry {
                Button(retryLabel, action: retry)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.emerald)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(20)
        .background(Theme.terracottaTint.opacity(0.4), in: .rect(cornerRadius: Theme.cardRadius))
    }
}
