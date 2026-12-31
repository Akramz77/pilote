import Foundation
import UIKit

/// Framework-independent description of a printable document, so the renderer
/// never needs to know whether it draws a quote or an invoice.
nonisolated struct PDFDocumentData: Sendable {
    nonisolated struct Line: Sendable {
        let title: String
        let quantity: String
        let unitPrice: String
        let vatRate: String
        let total: String
    }

    nonisolated struct Party: Sendable {
        let name: String
        let lines: [String]
    }

    let kindTitle: String
    let number: String
    let template: DocumentTemplate
    let issuer: Party
    let recipient: Party
    let issueDateLabel: String
    let dueDateLabel: String
    let dueDateCaption: String
    let lines: [Line]
    let showsVAT: Bool
    let totalHT: String
    let discount: String?
    let vatBreakdown: [(String, String)]
    let totalTTC: String
    let alreadyPaid: String?
    let remaining: String?
    let notes: String
    let paymentInfo: [String]
    let legalNotice: String
    let footer: String
    let logo: UIImage?
    let accentColor: UIColor
}

nonisolated enum PDFService {
    nonisolated static let pageSize = CGSize(width: 595, height: 842)
    nonisolated static let margin: CGFloat = 44

    // MARK: - Data building

    static func data(for invoice: Invoice, company: Company) -> PDFDocumentData {
        let totals = invoice.totals
        let paid = invoice.paidAmount
        return PDFDocumentData(
            kindTitle: "FACTURE",
            number: invoice.number,
            template: invoice.template,
            issuer: issuerParty(company),
            recipient: recipientParty(invoice.customer, fallback: invoice.customerNameSnapshot),
            issueDateLabel: Formatters.dayMonthYear(invoice.issueDate),
            dueDateLabel: Formatters.dayMonthYear(invoice.dueDate),
            dueDateCaption: "Échéance",
            lines: invoice.sortedItems.map(line(from:)),
            showsVAT: company.chargesVAT,
            totalHT: Formatters.money(totals.netHT, currency: invoice.currency),
            discount: totals.discount > 0 ? Formatters.money(totals.discount, currency: invoice.currency) : nil,
            vatBreakdown: vatRows(totals, currency: invoice.currency, showsVAT: company.chargesVAT),
            totalTTC: Formatters.money(totals.totalTTC, currency: invoice.currency),
            alreadyPaid: paid > 0 ? Formatters.money(paid, currency: invoice.currency) : nil,
            remaining: paid > 0 ? Formatters.money(invoice.remainingAmount, currency: invoice.currency) : nil,
            notes: invoice.notes,
            paymentInfo: paymentInfo(company),
            legalNotice: legalNotice(company: company, custom: invoice.paymentTermsText),
            footer: invoice.footerText.isEmpty ? company.documentFooter : invoice.footerText,
            logo: logo(company),
            accentColor: accent(for: invoice.template)
        )
    }

    static func data(for quote: Quote, company: Company) -> PDFDocumentData {
        let totals = quote.totals
        return PDFDocumentData(
            kindTitle: "DEVIS",
            number: quote.number,
            template: quote.template,
            issuer: issuerParty(company),
            recipient: recipientParty(quote.customer, fallback: quote.customerNameSnapshot),
            issueDateLabel: Formatters.dayMonthYear(quote.issueDate),
            dueDateLabel: Formatters.dayMonthYear(quote.expiryDate),
            dueDateCaption: "Valable jusqu'au",
            lines: quote.sortedItems.map(line(from:)),
            showsVAT: company.chargesVAT,
            totalHT: Formatters.money(totals.netHT, currency: quote.currency),
            discount: totals.discount > 0 ? Formatters.money(totals.discount, currency: quote.currency) : nil,
            vatBreakdown: vatRows(totals, currency: quote.currency, showsVAT: company.chargesVAT),
            totalTTC: Formatters.money(totals.totalTTC, currency: quote.currency),
            alreadyPaid: nil,
            remaining: nil,
            notes: quote.notes,
            paymentInfo: paymentInfo(company),
            legalNotice: quote.paymentTermsText.isEmpty ? "Bon pour accord : date, signature et mention « Bon pour accord »." : quote.paymentTermsText,
            footer: quote.footerText.isEmpty ? company.documentFooter : quote.footerText,
            logo: logo(company),
            accentColor: accent(for: quote.template)
        )
    }

    // MARK: - Rendering

    /// Renders the document and writes it to a temporary file ready for sharing.
    static func render(_ data: PDFDocumentData) -> Data {
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: pageSize))
        return renderer.pdfData { context in
            context.beginPage()
            var cursor = drawHeader(data, in: context)
            cursor = drawParties(data, top: cursor)
            cursor = drawTable(data, top: cursor, context: context)
            cursor = drawTotals(data, top: cursor)
            drawFooterBlocks(data, top: cursor, context: context)
        }
    }

    static func writeToTemporaryFile(_ pdf: Data, fileName: String) -> URL? {
        let safeName = fileName.replacingOccurrences(of: "/", with: "-")
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(safeName).pdf")
        do {
            try pdf.write(to: url, options: .atomic)
            return url
        } catch {
            print("[PDF] failed to write temporary file: \(error.localizedDescription)")
            return nil
        }
    }

    // MARK: - Sections

    private static func drawHeader(_ data: PDFDocumentData, in context: UIGraphicsPDFRendererContext) -> CGFloat {
        let accent = data.accentColor
        var top = margin

        if data.template == .premium {
            let band = CGRect(x: 0, y: 0, width: pageSize.width, height: 132)
            accent.setFill()
            UIRectFill(band)

            if let logo = data.logo {
                draw(logo: logo, in: CGRect(x: margin, y: 30, width: 96, height: 44))
            } else {
                draw(text: data.issuer.name, at: CGPoint(x: margin, y: 34), font: .systemFont(ofSize: 19, weight: .bold), color: .white)
            }
            draw(text: data.kindTitle, at: CGPoint(x: margin, y: 82), font: .systemFont(ofSize: 12, weight: .semibold), color: UIColor.white.withAlphaComponent(0.75), kerning: 2)
            drawRight(text: data.number, rightEdge: pageSize.width - margin, y: 74, font: .systemFont(ofSize: 22, weight: .bold), color: .white)
            top = 164
        } else {
            if let logo = data.logo {
                draw(logo: logo, in: CGRect(x: margin, y: top, width: 92, height: 42))
            } else {
                draw(text: data.issuer.name, at: CGPoint(x: margin, y: top), font: .systemFont(ofSize: 18, weight: .bold), color: .black)
            }
            drawRight(text: data.kindTitle, rightEdge: pageSize.width - margin, y: top, font: .systemFont(ofSize: 11, weight: .semibold), color: .gray, kerning: 2)
            drawRight(text: data.number, rightEdge: pageSize.width - margin, y: top + 18, font: .systemFont(ofSize: 20, weight: .bold), color: data.template == .classic ? accent : .black)
            top += 62

            if data.template == .classic {
                accent.setFill()
                UIRectFill(CGRect(x: margin, y: top, width: pageSize.width - margin * 2, height: 2))
                top += 18
            } else {
                UIColor(white: 0.85, alpha: 1).setFill()
                UIRectFill(CGRect(x: margin, y: top, width: pageSize.width - margin * 2, height: 0.6))
                top += 16
            }
        }
        return top
    }

    private static func drawParties(_ data: PDFDocumentData, top: CGFloat) -> CGFloat {
        let columnWidth = (pageSize.width - margin * 2 - 24) / 2
        var leftY = top
        var rightY = top

        draw(text: "ÉMETTEUR", at: CGPoint(x: margin, y: leftY), font: .systemFont(ofSize: 8, weight: .semibold), color: .gray, kerning: 1.4)
        leftY += 14
        draw(text: data.issuer.name, at: CGPoint(x: margin, y: leftY), font: .systemFont(ofSize: 12, weight: .semibold), color: .black)
        leftY += 16
        for line in data.issuer.lines {
            draw(text: line, at: CGPoint(x: margin, y: leftY), font: .systemFont(ofSize: 9.5), color: UIColor(white: 0.35, alpha: 1), width: columnWidth)
            leftY += 13
        }

        let rightX = margin + columnWidth + 24
        draw(text: "CLIENT", at: CGPoint(x: rightX, y: rightY), font: .systemFont(ofSize: 8, weight: .semibold), color: .gray, kerning: 1.4)
        rightY += 14
        draw(text: data.recipient.name, at: CGPoint(x: rightX, y: rightY), font: .systemFont(ofSize: 12, weight: .semibold), color: .black)
        rightY += 16
        for line in data.recipient.lines {
            draw(text: line, at: CGPoint(x: rightX, y: rightY), font: .systemFont(ofSize: 9.5), color: UIColor(white: 0.35, alpha: 1), width: columnWidth)
            rightY += 13
        }

        var cursor = max(leftY, rightY) + 18
        let dateLine = "Émise le \(data.issueDateLabel)      ·      \(data.dueDateCaption) \(data.dueDateLabel)"
        draw(text: dateLine, at: CGPoint(x: margin, y: cursor), font: .systemFont(ofSize: 10, weight: .medium), color: UIColor(white: 0.2, alpha: 1))
        cursor += 26
        return cursor
    }

    private static func drawTable(_ data: PDFDocumentData, top: CGFloat, context: UIGraphicsPDFRendererContext) -> CGFloat {
        var y = top
        let width = pageSize.width - margin * 2
        let columns = columnLayout(showsVAT: data.showsVAT)

        // Header row
        if data.template == .premium {
            data.accentColor.withAlphaComponent(0.08).setFill()
            UIRectFill(CGRect(x: margin, y: y - 6, width: width, height: 24))
        }
        draw(text: "DÉSIGNATION", at: CGPoint(x: margin, y: y), font: .systemFont(ofSize: 8, weight: .semibold), color: .gray, kerning: 1.1)
        drawRight(text: "QTÉ", rightEdge: margin + columns.quantity, y: y, font: .systemFont(ofSize: 8, weight: .semibold), color: .gray, kerning: 1.1)
        drawRight(text: "P.U. HT", rightEdge: margin + columns.unitPrice, y: y, font: .systemFont(ofSize: 8, weight: .semibold), color: .gray, kerning: 1.1)
        if data.showsVAT {
            drawRight(text: "TVA", rightEdge: margin + columns.vat, y: y, font: .systemFont(ofSize: 8, weight: .semibold), color: .gray, kerning: 1.1)
        }
        drawRight(text: "TOTAL HT", rightEdge: margin + columns.total, y: y, font: .systemFont(ofSize: 8, weight: .semibold), color: .gray, kerning: 1.1)
        y += 18
        UIColor(white: 0.85, alpha: 1).setFill()
        UIRectFill(CGRect(x: margin, y: y, width: width, height: 0.6))
        y += 10

        for line in data.lines {
            if y > pageSize.height - 220 {
                context.beginPage()
                y = margin
            }
            let titleHeight = draw(text: line.title, at: CGPoint(x: margin, y: y), font: .systemFont(ofSize: 10.5, weight: .medium), color: .black, width: columns.quantity - 70)
            drawRight(text: line.quantity, rightEdge: margin + columns.quantity, y: y, font: .systemFont(ofSize: 10.5), color: UIColor(white: 0.25, alpha: 1))
            drawRight(text: line.unitPrice, rightEdge: margin + columns.unitPrice, y: y, font: .systemFont(ofSize: 10.5), color: UIColor(white: 0.25, alpha: 1))
            if data.showsVAT {
                drawRight(text: line.vatRate, rightEdge: margin + columns.vat, y: y, font: .systemFont(ofSize: 10.5), color: UIColor(white: 0.25, alpha: 1))
            }
            drawRight(text: line.total, rightEdge: margin + columns.total, y: y, font: .systemFont(ofSize: 10.5, weight: .semibold), color: .black)
            y += max(titleHeight, 14) + 10
            UIColor(white: 0.92, alpha: 1).setFill()
            UIRectFill(CGRect(x: margin, y: y - 5, width: width, height: 0.5))
        }
        return y + 14
    }

    private static func drawTotals(_ data: PDFDocumentData, top: CGFloat) -> CGFloat {
        var y = top
        let blockWidth: CGFloat = 230
        let right = pageSize.width - margin
        let left = right - blockWidth

        func row(_ label: String, _ value: String, bold: Bool = false, color: UIColor = .black) {
            draw(text: label, at: CGPoint(x: left, y: y), font: .systemFont(ofSize: bold ? 12 : 10, weight: bold ? .bold : .regular), color: bold ? color : UIColor(white: 0.35, alpha: 1))
            drawRight(text: value, rightEdge: right, y: y, font: .systemFont(ofSize: bold ? 13 : 10.5, weight: bold ? .bold : .medium), color: bold ? color : .black)
            y += bold ? 22 : 17
        }

        if let discount = data.discount { row("Remises", "− \(discount)") }
        row("Total HT", data.totalHT)
        if data.showsVAT {
            for (label, value) in data.vatBreakdown { row(label, value) }
        } else {
            draw(text: "TVA non applicable, art. 293 B du CGI", at: CGPoint(x: left, y: y), font: .systemFont(ofSize: 9), color: .gray, width: blockWidth)
            y += 16
        }

        UIColor(white: 0.85, alpha: 1).setFill()
        UIRectFill(CGRect(x: left, y: y, width: blockWidth, height: 0.6))
        y += 10
        row(data.showsVAT ? "Total TTC" : "Total", data.totalTTC, bold: true, color: data.template == .minimal ? .black : data.accentColor)

        if let paid = data.alreadyPaid, let remaining = data.remaining {
            row("Déjà réglé", paid)
            row("Reste à payer", remaining, bold: true, color: .black)
        }
        return y + 16
    }

    private static func drawFooterBlocks(_ data: PDFDocumentData, top: CGFloat, context: UIGraphicsPDFRendererContext) {
        var y = max(top, pageSize.height - 250)
        if y > pageSize.height - 150 {
            context.beginPage()
            y = margin
        }
        let width = pageSize.width - margin * 2

        if !data.notes.isEmpty {
            draw(text: "NOTES", at: CGPoint(x: margin, y: y), font: .systemFont(ofSize: 8, weight: .semibold), color: .gray, kerning: 1.2)
            y += 13
            y += draw(text: data.notes, at: CGPoint(x: margin, y: y), font: .systemFont(ofSize: 9.5), color: UIColor(white: 0.3, alpha: 1), width: width) + 12
        }

        if !data.paymentInfo.isEmpty {
            draw(text: "RÈGLEMENT", at: CGPoint(x: margin, y: y), font: .systemFont(ofSize: 8, weight: .semibold), color: .gray, kerning: 1.2)
            y += 13
            for line in data.paymentInfo {
                draw(text: line, at: CGPoint(x: margin, y: y), font: .systemFont(ofSize: 9.5), color: UIColor(white: 0.3, alpha: 1), width: width)
                y += 13
            }
            y += 6
        }

        if !data.legalNotice.isEmpty {
            y += draw(text: data.legalNotice, at: CGPoint(x: margin, y: y), font: .systemFont(ofSize: 8), color: .gray, width: width) + 8
        }

        if !data.footer.isEmpty {
            let footerY = pageSize.height - margin - 12
            UIColor(white: 0.9, alpha: 1).setFill()
            UIRectFill(CGRect(x: margin, y: footerY - 10, width: width, height: 0.5))
            draw(text: data.footer, at: CGPoint(x: margin, y: footerY), font: .systemFont(ofSize: 8), color: .gray, width: width, alignment: .center)
        }
    }

    // MARK: - Drawing primitives

    @discardableResult
    private static func draw(text: String, at point: CGPoint, font: UIFont, color: UIColor, width: CGFloat? = nil, kerning: CGFloat = 0, alignment: NSTextAlignment = .left) -> CGFloat {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = alignment
        paragraph.lineBreakMode = .byWordWrapping
        var attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: color,
            .paragraphStyle: paragraph
        ]
        if kerning > 0 { attributes[.kern] = kerning }
        let bounding = CGSize(width: width ?? (pageSize.width - point.x - margin), height: 400)
        let attributed = NSAttributedString(string: text, attributes: attributes)
        let rect = attributed.boundingRect(with: bounding, options: [.usesLineFragmentOrigin], context: nil)
        attributed.draw(with: CGRect(origin: point, size: CGSize(width: bounding.width, height: ceil(rect.height))), options: [.usesLineFragmentOrigin], context: nil)
        return ceil(rect.height)
    }

    private static func drawRight(text: String, rightEdge: CGFloat, y: CGFloat, font: UIFont, color: UIColor, kerning: CGFloat = 0) {
        var attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color]
        if kerning > 0 { attributes[.kern] = kerning }
        let attributed = NSAttributedString(string: text, attributes: attributes)
        let size = attributed.size()
        attributed.draw(at: CGPoint(x: rightEdge - size.width, y: y))
    }

    private static func draw(logo: UIImage, in rect: CGRect) {
        let ratio = min(rect.width / max(logo.size.width, 1), rect.height / max(logo.size.height, 1))
        let size = CGSize(width: logo.size.width * ratio, height: logo.size.height * ratio)
        logo.draw(in: CGRect(origin: rect.origin, size: size))
    }

    // MARK: - Helpers

    private static func columnLayout(showsVAT: Bool) -> (quantity: CGFloat, unitPrice: CGFloat, vat: CGFloat, total: CGFloat) {
        let width = pageSize.width - margin * 2
        if showsVAT {
            return (width - 230, width - 150, width - 80, width)
        }
        return (width - 200, width - 110, width - 110, width)
    }

    private static func line(from item: InvoiceItem) -> PDFDocumentData.Line {
        PDFDocumentData.Line(
            title: item.itemDescription.isEmpty ? "Prestation" : item.itemDescription,
            quantity: "\(Formatters.quantity(item.quantity)) \(item.unit)",
            unitPrice: Formatters.money(item.unitPriceHT, fractionDigits: 2),
            vatRate: Formatters.percent(item.vatRate),
            total: Formatters.money(item.math.netHT, fractionDigits: 2)
        )
    }

    private static func line(from item: QuoteItem) -> PDFDocumentData.Line {
        PDFDocumentData.Line(
            title: item.itemDescription.isEmpty ? "Prestation" : item.itemDescription,
            quantity: "\(Formatters.quantity(item.quantity)) \(item.unit)",
            unitPrice: Formatters.money(item.unitPriceHT, fractionDigits: 2),
            vatRate: Formatters.percent(item.vatRate),
            total: Formatters.money(item.math.netHT, fractionDigits: 2)
        )
    }

    private static func vatRows(_ totals: DocumentTotals, currency: String, showsVAT: Bool) -> [(String, String)] {
        guard showsVAT else { return [] }
        return totals.vatByRate
            .sorted { $0.key > $1.key }
            .map { ("TVA \(Formatters.percent($0.key))", Formatters.money($0.value, currency: currency, fractionDigits: 2)) }
    }

    private static func issuerParty(_ company: Company) -> PDFDocumentData.Party {
        var lines: [String] = []
        if !company.legalName.isEmpty, company.legalName != company.displayName { lines.append(company.legalName) }
        lines.append(contentsOf: company.fullAddress.split(separator: "\n").map(String.init))
        if !company.email.isEmpty { lines.append(company.email) }
        if !company.phone.isEmpty { lines.append(company.phone) }
        if !company.siret.isEmpty { lines.append("SIRET \(company.siret)") }
        else if !company.siren.isEmpty { lines.append("SIREN \(company.siren)") }
        if !company.vatNumber.isEmpty { lines.append("TVA \(company.vatNumber)") }
        return PDFDocumentData.Party(name: company.displayName, lines: lines)
    }

    private static func recipientParty(_ customer: Customer?, fallback: String) -> PDFDocumentData.Party {
        guard let customer else {
            return PDFDocumentData.Party(name: fallback.isEmpty ? "Client" : fallback, lines: [])
        }
        var lines: [String] = []
        if customer.kind == .business, !customer.name.isEmpty, customer.name != customer.displayName {
            lines.append("À l'attention de \(customer.name)")
        }
        lines.append(contentsOf: customer.fullAddress.split(separator: "\n").map(String.init))
        if !customer.email.isEmpty { lines.append(customer.email) }
        if !customer.siret.isEmpty { lines.append("SIRET \(customer.siret)") }
        if !customer.vatNumber.isEmpty { lines.append("TVA \(customer.vatNumber)") }
        return PDFDocumentData.Party(name: customer.displayName, lines: lines)
    }

    private static func paymentInfo(_ company: Company) -> [String] {
        var lines: [String] = []
        if !company.bankName.isEmpty { lines.append("Banque : \(company.bankName)") }
        if !company.iban.isEmpty { lines.append("IBAN : \(company.iban)") }
        if !company.bic.isEmpty { lines.append("BIC : \(company.bic)") }
        return lines
    }

    private static func legalNotice(company: Company, custom: String) -> String {
        custom.isEmpty ? company.paymentTermsText : custom
    }

    private static func logo(_ company: Company) -> UIImage? {
        guard let data = company.logoData else { return nil }
        return UIImage(data: data)
    }

    private static func accent(for template: DocumentTemplate) -> UIColor {
        switch template {
        case .minimal: UIColor(hex: 0x17201C)
        case .classic: UIColor(hex: 0x0A5546)
        case .premium: UIColor(hex: 0x0E6F5C)
        }
    }
}
