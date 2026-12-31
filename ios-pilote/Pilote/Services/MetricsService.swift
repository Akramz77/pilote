import Foundation

nonisolated enum CashRange: String, CaseIterable, Identifiable, Sendable {
    case week
    case month
    case quarter
    case year

    nonisolated var id: String { rawValue }

    nonisolated var label: String {
        switch self {
        case .week: "7 jours"
        case .month: "30 jours"
        case .quarter: "3 mois"
        case .year: "12 mois"
        }
    }

    nonisolated var days: Int {
        switch self {
        case .week: 7
        case .month: 30
        case .quarter: 90
        case .year: 365
        }
    }

    nonisolated var usesMonthlyBuckets: Bool {
        self == .quarter || self == .year
    }
}

nonisolated struct CashPoint: Sendable, Identifiable {
    nonisolated var id: Date { date }
    let date: Date
    /// Cumulative cash actually received inside the window.
    let received: Decimal
    /// Cumulative cash expected (invoices due) inside the window.
    let expected: Decimal
}

nonisolated struct DashboardMetrics: Sendable {
    var collectedThisMonth: Decimal = 0
    var collectedPreviousMonth: Decimal = 0
    var toCollect: Decimal = 0
    var overdue: Decimal = 0
    var pendingQuotes: Decimal = 0
    var overdueCount: Int = 0
    var dueThisWeekCount: Int = 0

    /// Month-over-month variation, nil when there is no comparison basis.
    var monthDelta: Decimal? {
        guard collectedPreviousMonth > 0 else { return nil }
        let delta = (collectedThisMonth - collectedPreviousMonth) / collectedPreviousMonth * 100
        return delta.rounded(1)
    }
}

nonisolated struct TreasuryMetrics: Sendable {
    var cashCollectedTotal: Decimal = 0
    var inflowThisMonth: Decimal = 0
    var outflowThisMonth: Decimal = 0
    var bankBalance: Decimal?
    var expectedInflow30: Decimal = 0
    var expectedInflow60: Decimal = 0
    var expectedInflow90: Decimal = 0
    var overdueAmount: Decimal = 0

    var currentBalance: Decimal { bankBalance ?? (cashCollectedTotal - outflowThisMonth) }
    func forecast(days: Int) -> Decimal {
        switch days {
        case 30: currentBalance + expectedInflow30 - outflowThisMonth
        case 60: currentBalance + expectedInflow60 - outflowThisMonth * 2
        default: currentBalance + expectedInflow90 - outflowThisMonth * 3
        }
    }
}

/// All dashboard, chart and treasury numbers are computed here from real
/// persisted rows. Nothing is ever fabricated.
nonisolated enum MetricsService {
    static func dashboard(invoices: [Invoice], quotes: [Quote], payments: [Payment], reference: Date = Date()) -> DashboardMetrics {
        var metrics = DashboardMetrics()
        let calendar = Calendar.current
        let monthStart = calendar.dateInterval(of: .month, for: reference)?.start ?? reference
        let previousMonthStart = calendar.date(byAdding: .month, value: -1, to: monthStart) ?? monthStart

        for payment in payments {
            if payment.date >= monthStart {
                metrics.collectedThisMonth += payment.amount
            } else if payment.date >= previousMonthStart {
                metrics.collectedPreviousMonth += payment.amount
            }
        }

        let weekEnd = calendar.date(byAdding: .day, value: 7, to: calendar.startOfDay(for: reference)) ?? reference
        for invoice in invoices {
            let remaining = invoice.outstandingAmount
            guard remaining > 0 else { continue }
            if invoice.status == .overdue {
                metrics.overdue += remaining
                metrics.overdueCount += 1
            } else {
                metrics.toCollect += remaining
                if invoice.dueDate <= weekEnd { metrics.dueThisWeekCount += 1 }
            }
        }

        for quote in quotes where quote.status == .sent || quote.status == .accepted {
            metrics.pendingQuotes += quote.totals.totalTTC
        }
        return metrics
    }

    static func cashSeries(range: CashRange, invoices: [Invoice], payments: [Payment], reference: Date = Date()) -> [CashPoint] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: reference)

        if range.usesMonthlyBuckets {
            let monthCount = range == .quarter ? 3 : 12
            let firstMonth = calendar.date(byAdding: .month, value: -(monthCount - 1), to: calendar.dateInterval(of: .month, for: today)?.start ?? today) ?? today
            var points: [CashPoint] = []
            var cumulativeReceived: Decimal = 0
            var cumulativeExpected: Decimal = 0
            for offset in 0..<monthCount {
                guard let bucketStart = calendar.date(byAdding: .month, value: offset, to: firstMonth),
                      let bucketEnd = calendar.date(byAdding: .month, value: 1, to: bucketStart) else { continue }
                cumulativeReceived += payments
                    .filter { $0.date >= bucketStart && $0.date < bucketEnd }
                    .reduce(Decimal(0)) { $0 + $1.amount }
                cumulativeExpected += invoices
                    .filter { $0.status != .draft && $0.status != .cancelled && $0.dueDate >= bucketStart && $0.dueDate < bucketEnd }
                    .reduce(Decimal(0)) { $0 + $1.totals.totalTTC }
                points.append(CashPoint(date: bucketStart, received: cumulativeReceived, expected: cumulativeExpected))
            }
            return points
        }

        let start = calendar.date(byAdding: .day, value: -(range.days - 1), to: today) ?? today
        var points: [CashPoint] = []
        var cumulativeReceived: Decimal = 0
        var cumulativeExpected: Decimal = 0
        for offset in 0..<range.days {
            guard let day = calendar.date(byAdding: .day, value: offset, to: start) else { continue }
            let nextDay = calendar.date(byAdding: .day, value: 1, to: day) ?? day
            cumulativeReceived += payments
                .filter { $0.date >= day && $0.date < nextDay }
                .reduce(Decimal(0)) { $0 + $1.amount }
            cumulativeExpected += invoices
                .filter { $0.status != .draft && $0.status != .cancelled && $0.dueDate >= day && $0.dueDate < nextDay }
                .reduce(Decimal(0)) { $0 + $1.totals.totalTTC }
            points.append(CashPoint(date: day, received: cumulativeReceived, expected: cumulativeExpected))
        }
        return points
    }

    static func treasury(invoices: [Invoice], payments: [Payment], transactions: [BankTransaction], bankBalance: Decimal?, reference: Date = Date()) -> TreasuryMetrics {
        var metrics = TreasuryMetrics()
        let calendar = Calendar.current
        let monthStart = calendar.dateInterval(of: .month, for: reference)?.start ?? reference

        metrics.cashCollectedTotal = payments.reduce(Decimal(0)) { $0 + $1.amount }
        metrics.inflowThisMonth = payments.filter { $0.date >= monthStart }.reduce(Decimal(0)) { $0 + $1.amount }
        metrics.outflowThisMonth = transactions
            .filter { $0.date >= monthStart && $0.amount < 0 }
            .reduce(Decimal(0)) { $0 + abs($1.amount) }
        metrics.bankBalance = bankBalance

        for invoice in invoices {
            let remaining = invoice.outstandingAmount
            guard remaining > 0 else { continue }
            if invoice.status == .overdue {
                metrics.overdueAmount += remaining
                metrics.expectedInflow30 += remaining
                metrics.expectedInflow60 += remaining
                metrics.expectedInflow90 += remaining
                continue
            }
            let days = calendar.dateComponents([.day], from: reference, to: invoice.dueDate).day ?? 0
            if days <= 30 { metrics.expectedInflow30 += remaining }
            if days <= 60 { metrics.expectedInflow60 += remaining }
            if days <= 90 { metrics.expectedInflow90 += remaining }
        }
        return metrics
    }

    /// Average number of days between an invoice issue date and full payment.
    static func averagePaymentDelay(invoices: [Invoice]) -> Int? {
        let calendar = Calendar.current
        let delays: [Int] = invoices.compactMap { invoice in
            guard invoice.status == .paid, let last = invoice.sortedPayments.first?.date else { return nil }
            return calendar.dateComponents([.day], from: invoice.issueDate, to: last).day
        }
        guard !delays.isEmpty else { return nil }
        return Int((Double(delays.reduce(0, +)) / Double(delays.count)).rounded())
    }

    /// Revenue share per customer over the trailing 12 months.
    static func revenueByCustomer(invoices: [Invoice], reference: Date = Date()) -> [(name: String, amount: Decimal)] {
        let cutoff = Calendar.current.date(byAdding: .month, value: -12, to: reference) ?? reference
        var totals: [String: Decimal] = [:]
        for invoice in invoices where invoice.status != .draft && invoice.status != .cancelled && invoice.issueDate >= cutoff {
            totals[invoice.clientLabel, default: 0] += invoice.totals.totalTTC
        }
        return totals.map { (name: $0.key, amount: $0.value) }.sorted { $0.amount > $1.amount }
    }

    /// Customers ranked by how late they pay on average.
    static func slowestPayers(invoices: [Invoice]) -> [(name: String, days: Int)] {
        let calendar = Calendar.current
        var buckets: [String: [Int]] = [:]
        for invoice in invoices {
            guard invoice.status == .paid, let paid = invoice.sortedPayments.first?.date,
                  let days = calendar.dateComponents([.day], from: invoice.issueDate, to: paid).day else { continue }
            buckets[invoice.clientLabel, default: []].append(days)
        }
        return buckets
            .map { (name: $0.key, days: Int((Double($0.value.reduce(0, +)) / Double($0.value.count)).rounded())) }
            .sorted { $0.days > $1.days }
    }

    static func revenue(invoices: [Invoice], in interval: DateInterval) -> Decimal {
        invoices
            .filter { $0.status != .draft && $0.status != .cancelled && interval.contains($0.issueDate) }
            .reduce(Decimal(0)) { $0 + $1.totals.totalTTC }
    }
}
