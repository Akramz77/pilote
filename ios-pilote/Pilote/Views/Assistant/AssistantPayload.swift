import Foundation

/// Persistable form of an assistant answer, so a conversation can be reopened
/// with its metric cards, charts and pending action intact.
nonisolated struct AssistantPayload: Codable, Sendable {
    nonisolated struct Metric: Codable, Sendable {
        let title: String
        let value: String
        let caption: String?
        let tone: String
    }

    nonisolated struct Bar: Codable, Sendable {
        let label: String
        let value: Double
    }

    nonisolated struct DocumentRef: Codable, Sendable {
        let id: UUID
        let title: String
        let subtitle: String
        let amount: String
        let statusLabel: String
        let tone: String
    }

    nonisolated struct Action: Codable, Sendable {
        let kind: String
        let label: String
        let invoiceIDs: [UUID]
        let customerID: UUID?
        let customerName: String?
        let amount: Double?
        let quoteID: UUID?
        let quoteNumber: String?
    }

    var metrics: [Metric] = []
    var bars: [Bar] = []
    var documents: [DocumentRef] = []
    var action: Action?
    var disclaimer: String?

    var isEmpty: Bool {
        metrics.isEmpty && bars.isEmpty && documents.isEmpty && action == nil && disclaimer == nil
    }

    init(response: AssistantResponse) {
        metrics = response.metrics.map { Metric(title: $0.title, value: $0.value, caption: $0.caption, tone: Self.encode($0.tone)) }
        bars = response.bars.map { Bar(label: $0.label, value: $0.value.doubleValue) }
        documents = response.documents.map {
            DocumentRef(id: $0.id, title: $0.title, subtitle: $0.subtitle, amount: $0.amount, statusLabel: $0.statusLabel, tone: Self.encode($0.tone))
        }
        disclaimer = response.disclaimer
        switch response.action {
        case .prepareReminders(let ids, let label):
            action = Action(kind: "reminders", label: label, invoiceIDs: ids, customerID: nil, customerName: nil, amount: nil, quoteID: nil, quoteNumber: nil)
        case .createQuote(let customerID, let name, let amount, let label):
            action = Action(kind: "quote", label: label, invoiceIDs: [], customerID: customerID, customerName: name, amount: amount.doubleValue, quoteID: nil, quoteNumber: nil)
        case .convertQuote(let quoteID, let number, let label):
            action = Action(kind: "convert", label: label, invoiceIDs: [], customerID: nil, customerName: nil, amount: nil, quoteID: quoteID, quoteNumber: number)
        case .none:
            action = nil
        }
    }

    nonisolated static func encode(_ tone: StatusTone) -> String {
        switch tone {
        case .neutral: "neutral"
        case .info: "info"
        case .positive: "positive"
        case .warning: "warning"
        case .danger: "danger"
        }
    }

    nonisolated static func decode(_ raw: String) -> StatusTone {
        switch raw {
        case "info": .info
        case "positive": .positive
        case "warning": .warning
        case "danger": .danger
        default: .neutral
        }
    }

    nonisolated func encoded() -> String {
        guard let data = try? JSONEncoder().encode(self) else { return "" }
        return String(data: data, encoding: .utf8) ?? ""
    }

    nonisolated static func decoded(_ raw: String) -> AssistantPayload? {
        guard !raw.isEmpty, let data = raw.data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(AssistantPayload.self, from: data)
    }
}
