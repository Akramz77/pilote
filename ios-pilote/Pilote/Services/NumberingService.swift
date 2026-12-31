import Foundation
import SwiftData

/// Sequential, gap-free document numbering with a uniqueness guarantee.
/// The counter lives on the company row; the database also enforces a unique
/// constraint on `Invoice.number` so a duplicate can never be persisted.
nonisolated enum NumberingService {
    static func nextInvoiceNumber(for company: Company, context: ModelContext) -> String {
        rollYearIfNeeded(company)
        var candidate = ""
        repeat {
            company.invoiceCounter += 1
            candidate = format(prefix: company.invoicePrefix, year: company.numberingYear, counter: company.invoiceCounter, padding: company.numberPadding)
        } while invoiceNumberExists(candidate, context: context)
        return candidate
    }

    static func nextQuoteNumber(for company: Company, context: ModelContext) -> String {
        rollYearIfNeeded(company)
        var candidate = ""
        repeat {
            company.quoteCounter += 1
            candidate = format(prefix: company.quotePrefix, year: company.numberingYear, counter: company.quoteCounter, padding: company.numberPadding)
        } while quoteNumberExists(candidate, context: context)
        return candidate
    }

    static func preview(prefix: String, padding: Int, counter: Int = 1) -> String {
        format(prefix: prefix, year: Calendar.current.component(.year, from: Date()), counter: counter, padding: padding)
    }

    // MARK: - Private

    private static func format(prefix: String, year: Int, counter: Int, padding: Int) -> String {
        let padded = String(format: "%0\(max(1, padding))d", counter)
        return "\(prefix)\(year)-\(padded)"
    }

    private static func rollYearIfNeeded(_ company: Company) {
        let currentYear = Calendar.current.component(.year, from: Date())
        if company.numberingYear != currentYear {
            company.numberingYear = currentYear
            company.invoiceCounter = 0
            company.quoteCounter = 0
        }
    }

    private static func invoiceNumberExists(_ number: String, context: ModelContext) -> Bool {
        let descriptor = FetchDescriptor<Invoice>(predicate: #Predicate { $0.number == number })
        return ((try? context.fetchCount(descriptor)) ?? 0) > 0
    }

    private static func quoteNumberExists(_ number: String, context: ModelContext) -> Bool {
        let descriptor = FetchDescriptor<Quote>(predicate: #Predicate { $0.number == number })
        return ((try? context.fetchCount(descriptor)) ?? 0) > 0
    }
}
