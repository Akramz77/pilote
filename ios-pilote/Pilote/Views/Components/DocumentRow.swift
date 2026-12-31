import SwiftUI

/// Shared card used in the Documents list, customer profiles and search.
struct DocumentRowCard: View {
    let icon: String
    let title: String
    let reference: String
    let dateLabel: String
    let amount: String
    let statusLabel: String
    let tone: StatusTone
    var showsChevron: Bool = true

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(Theme.emeraldTint)
                    .frame(width: 44, height: 44)
                Image(systemName: icon)
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(Theme.emerald)
            }
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                Text(reference)
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.inkSecondary)
                Text(dateLabel)
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.inkTertiary)
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 6) {
                Text(amount)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                StatusChip(label: statusLabel, tone: tone, compact: true)
            }

            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.inkTertiary)
                    .accessibilityHidden(true)
            }
        }
        .cardSurface()
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title), \(reference), \(amount), \(statusLabel)")
    }
}

struct InvoiceRowCard: View {
    let invoice: Invoice

    var body: some View {
        DocumentRowCard(
            icon: "doc.text",
            title: invoice.clientLabel,
            reference: invoice.number,
            dateLabel: Formatters.dayMonthYear(invoice.issueDate),
            amount: Formatters.money(invoice.totals.totalTTC, currency: invoice.currency),
            statusLabel: invoice.status.label,
            tone: invoice.status.tone
        )
    }
}

struct QuoteRowCard: View {
    let quote: Quote

    var body: some View {
        DocumentRowCard(
            icon: "doc.plaintext",
            title: quote.clientLabel,
            reference: quote.number,
            dateLabel: Formatters.dayMonthYear(quote.issueDate),
            amount: Formatters.money(quote.totals.totalTTC, currency: quote.currency),
            statusLabel: quote.status.label,
            tone: quote.status.tone
        )
    }
}

/// Compact key/value row used across detail screens.
struct DetailRow: View {
    let label: String
    let value: String
    var valueColor: Color = Theme.ink
    var isProminent: Bool = false

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label)
                .font(.system(size: isProminent ? 16 : 14, weight: isProminent ? .semibold : .regular))
                .foregroundStyle(isProminent ? Theme.ink : Theme.inkSecondary)
            Spacer(minLength: 12)
            Text(value)
                .font(.system(size: isProminent ? 19 : 15, weight: isProminent ? .bold : .medium))
                .foregroundStyle(valueColor)
                .multilineTextAlignment(.trailing)
        }
        .accessibilityElement(children: .combine)
    }
}
