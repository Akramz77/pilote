import Foundation

/// Shared money maths for any billable line, so quotes and invoices can never
/// drift apart in how they compute totals.
nonisolated struct LineMath: Sendable {
    let quantity: Decimal
    let unitPriceHT: Decimal
    let vatRate: Decimal
    let discountPercent: Decimal

    var grossHT: Decimal { (quantity * unitPriceHT).rounded(2) }
    var discountAmount: Decimal { (grossHT * discountPercent / 100).rounded(2) }
    var netHT: Decimal { grossHT - discountAmount }
    var vatAmount: Decimal { (netHT * vatRate / 100).rounded(2) }
    var totalTTC: Decimal { netHT + vatAmount }
}

/// Aggregated totals of a document.
nonisolated struct DocumentTotals: Sendable, Equatable {
    var grossHT: Decimal = 0
    var discount: Decimal = 0
    var netHT: Decimal = 0
    var vat: Decimal = 0
    var totalTTC: Decimal = 0
    /// VAT amount grouped by rate, used on the PDF breakdown.
    var vatByRate: [Decimal: Decimal] = [:]

    static func + (lhs: DocumentTotals, rhs: LineMath) -> DocumentTotals {
        var result = lhs
        result.grossHT += rhs.grossHT
        result.discount += rhs.discountAmount
        result.netHT += rhs.netHT
        result.vat += rhs.vatAmount
        result.totalTTC += rhs.totalTTC
        result.vatByRate[rhs.vatRate, default: 0] += rhs.vatAmount
        return result
    }

    static func aggregate(_ lines: [LineMath]) -> DocumentTotals {
        lines.reduce(DocumentTotals()) { $0 + $1 }
    }
}
