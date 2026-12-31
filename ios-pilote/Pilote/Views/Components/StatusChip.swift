import SwiftUI

struct StatusChip: View {
    let label: String
    let tone: StatusTone
    var compact: Bool = false

    var body: some View {
        Text(label)
            .font(.system(size: compact ? 11 : 12, weight: .semibold))
            .foregroundStyle(tone.foreground)
            .padding(.horizontal, compact ? 8 : 10)
            .padding(.vertical, compact ? 4 : 5)
            .background(tone.background, in: .capsule)
            .accessibilityLabel("Statut : \(label)")
    }
}

struct SectionHeaderLabel: View {
    let title: String
    var action: (label: String, handler: () -> Void)?

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Theme.ink)
            Spacer()
            if let action {
                Button(action.label, action: action.handler)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Theme.emerald)
            }
        }
    }
}

/// Full-width primary action in the app's emerald.
struct PrimaryButtonStyle: ButtonStyle {
    var tint: Color = Theme.emerald
    var isEnabled: Bool = true

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(isEnabled ? tint : tint.opacity(0.4), in: .rect(cornerRadius: 16))
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    var tint: Color = Theme.emerald

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(tint)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(Theme.surface, in: .rect(cornerRadius: 16))
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(tint.opacity(0.35), lineWidth: 1)
            )
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: configuration.isPressed)
    }
}
