import Foundation

/// French-first formatting helpers. Currency and locale are configurable so
/// additional markets can be added without touching call sites.
enum Formatters {
    nonisolated static var locale: Locale { Locale(identifier: "fr_FR") }

    nonisolated static func money(_ value: Decimal, currency: String = "EUR", fractionDigits: Int? = nil) -> String {
        let digits = fractionDigits ?? (value.hasFraction ? 2 : 0)
        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.numberStyle = .currency
        formatter.currencyCode = currency
        formatter.minimumFractionDigits = digits
        formatter.maximumFractionDigits = digits
        return formatter.string(from: value as NSDecimalNumber) ?? "\(value) €"
    }

    /// Compact money for chart axes: "12 k€".
    nonisolated static func moneyCompact(_ value: Decimal, currency: String = "EUR") -> String {
        let double = NSDecimalNumber(decimal: value).doubleValue
        if abs(double) >= 1000 {
            let thousands = double / 1000
            let formatter = NumberFormatter()
            formatter.locale = locale
            formatter.maximumFractionDigits = thousands.truncatingRemainder(dividingBy: 1) == 0 ? 0 : 1
            let text = formatter.string(from: NSNumber(value: thousands)) ?? "\(thousands)"
            return "\(text) k€"
        }
        return money(value, currency: currency, fractionDigits: 0)
    }

    /// Plain decimal quantity, comma-separated, no unit: "68,5".
    nonisolated static func decimal(_ value: Decimal) -> String {
        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 2
        return formatter.string(from: value as NSDecimalNumber) ?? "\(value)"
    }

    nonisolated static func percent(_ value: Decimal) -> String {
        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 1
        let text = formatter.string(from: value as NSDecimalNumber) ?? "\(value)"
        return "\(text) %"
    }

    nonisolated static func signedPercent(_ value: Decimal) -> String {
        (value >= 0 ? "+" : "") + percent(value)
    }

    nonisolated static func quantity(_ value: Decimal) -> String {
        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 2
        return formatter.string(from: value as NSDecimalNumber) ?? "\(value)"
    }

    nonisolated static func date(_ date: Date, style: Date.FormatStyle.DateStyle = .abbreviated) -> String {
        date.formatted(.dateTime.locale(locale).day().month(.wide).year())
    }

    nonisolated static func shortDate(_ date: Date) -> String {
        date.formatted(.dateTime.locale(locale).day().month(.abbreviated))
    }

    nonisolated static func dayMonthYear(_ date: Date) -> String {
        date.formatted(.dateTime.locale(locale).day().month(.wide).year())
    }

    nonisolated static func monthYear(_ date: Date) -> String {
        let text = date.formatted(.dateTime.locale(locale).month(.wide).year())
        return text.prefix(1).uppercased() + text.dropFirst()
    }

    nonisolated static func dateTime(_ date: Date) -> String {
        date.formatted(.dateTime.locale(locale).day().month(.abbreviated).hour().minute())
    }

    /// "il y a 4 min" style relative description.
    nonisolated static func relative(_ date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = locale
        formatter.unitsStyle = .full
        return formatter.localizedString(for: date, relativeTo: Date())
    }

    /// Pluralises a French noun with its count: "6 jours".
    nonisolated static func plural(_ count: Int, _ singular: String, _ plural: String) -> String {
        "\(count) \(abs(count) > 1 ? plural : singular)"
    }
}

extension Decimal {
    nonisolated var hasFraction: Bool {
        self != self.rounded(0, .down)
    }

    nonisolated func rounded(_ scale: Int, _ mode: NSDecimalNumber.RoundingMode = .plain) -> Decimal {
        var source = self
        var result = Decimal()
        NSDecimalRound(&result, &source, scale, mode)
        return result
    }

    nonisolated var doubleValue: Double { NSDecimalNumber(decimal: self).doubleValue }
}
