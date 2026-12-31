import Foundation

/// French reminder templates with a simple `{{token}}` substitution engine.
/// Users can override the body per level in settings.
nonisolated enum ReminderTemplates {
    nonisolated struct Context: Sendable {
        let clientName: String
        let invoiceNumber: String
        let amount: String
        let remaining: String
        let dueDate: String
        let daysLate: Int
        let companyName: String
        let senderName: String
    }

    nonisolated static let availableTokens: [String] = [
        "client_name", "invoice_number", "amount", "remaining",
        "due_date", "days_late", "company_name", "sender_name"
    ]

    static func defaultSubject(level: ReminderLevel, invoiceNumber: String) -> String {
        switch level {
        case .friendly: "Facture \(invoiceNumber) — petit rappel"
        case .second: "Facture \(invoiceNumber) — relance"
        case .final: "Facture \(invoiceNumber) — dernier rappel avant recouvrement"
        }
    }

    static func defaultBody(level: ReminderLevel) -> String {
        switch level {
        case .friendly:
            """
            Bonjour {{client_name}},

            Sauf erreur de notre part, la facture {{invoice_number}} d'un montant de {{amount}} arrivée à échéance le {{due_date}} reste à ce jour en attente de règlement.

            Il s'agit très probablement d'un simple oubli. Vous trouverez la facture en pièce jointe.

            Bien cordialement,
            {{sender_name}}
            {{company_name}}
            """
        case .second:
            """
            Bonjour {{client_name}},

            Malgré notre précédent message, la facture {{invoice_number}} d'un montant de {{amount}} reste impayée depuis {{days_late}} jours (échéance : {{due_date}}). Le solde restant dû s'élève à {{remaining}}.

            Pourriez-vous nous indiquer la date de règlement prévue ?

            Bien cordialement,
            {{sender_name}}
            {{company_name}}
            """
        case .final:
            """
            Bonjour {{client_name}},

            La facture {{invoice_number}}, échue le {{due_date}}, demeure impayée à ce jour, soit un retard de {{days_late}} jours. Le solde restant dû est de {{remaining}}.

            Nous vous remercions de bien vouloir procéder au règlement sous 8 jours. À défaut, nous serons contraints d'engager une procédure de recouvrement.

            Bien cordialement,
            {{sender_name}}
            {{company_name}}
            """
        }
    }

    static func shortBody(level: ReminderLevel) -> String {
        switch level {
        case .friendly:
            "Bonjour {{client_name}}, petit rappel : la facture {{invoice_number}} ({{amount}}) est arrivée à échéance le {{due_date}}. Merci de votre règlement. {{sender_name}}, {{company_name}}"
        case .second:
            "Bonjour {{client_name}}, la facture {{invoice_number}} reste impayée ({{remaining}}, {{days_late}} jours de retard). Pouvez-vous me confirmer la date de règlement ? {{sender_name}}, {{company_name}}"
        case .final:
            "{{client_name}}, la facture {{invoice_number}} ({{remaining}}) est impayée depuis {{days_late}} jours. Sans règlement sous 8 jours, je lancerai la procédure de recouvrement. {{sender_name}}, {{company_name}}"
        }
    }

    static let formalNoticeBody = """
    Madame, Monsieur {{client_name}},

    Sauf erreur de ma part, la facture {{invoice_number}} d'un montant de {{amount}}, échue le {{due_date}}, reste impayée à ce jour (solde dû : {{remaining}}, soit {{days_late}} jours de retard), malgré mes précédentes relances.

    Par la présente, je vous mets en demeure de régler cette somme sous huit (8) jours à compter de la réception de ce courrier.

    Conformément à l'article L441-10 du Code de commerce, des pénalités de retard sont exigibles de plein droit, ainsi qu'une indemnité forfaitaire de 40 € pour frais de recouvrement.

    À défaut de règlement dans ce délai, je me réserverai le droit d'engager toute procédure de recouvrement, y compris judiciaire, à vos frais.

    Veuillez agréer, Madame, Monsieur, l'expression de mes salutations distinguées.

    {{sender_name}}
    {{company_name}}
    """

    static func render(_ template: String, context: Context) -> String {
        var output = template
        let values: [String: String] = [
            "client_name": context.clientName,
            "invoice_number": context.invoiceNumber,
            "amount": context.amount,
            "remaining": context.remaining,
            "due_date": context.dueDate,
            "days_late": String(context.daysLate),
            "company_name": context.companyName,
            "sender_name": context.senderName
        ]
        for (key, value) in values {
            output = output.replacingOccurrences(of: "{{\(key)}}", with: value)
        }
        return output
    }

    static func context(invoice: Invoice, company: Company, senderName: String) -> Context {
        Context(
            clientName: invoice.clientLabel,
            invoiceNumber: invoice.number,
            amount: Formatters.money(invoice.totals.totalTTC, currency: invoice.currency),
            remaining: Formatters.money(invoice.remainingAmount, currency: invoice.currency),
            dueDate: Formatters.dayMonthYear(invoice.dueDate),
            daysLate: max(invoice.daysOverdue, 0),
            companyName: company.displayName,
            senderName: senderName
        )
    }

    /// Suggests the next escalation level based on what has already been sent.
    static func suggestedLevel(for invoice: Invoice) -> ReminderLevel {
        let sent = invoice.sortedReminders.filter { $0.status == .sent }
        if sent.contains(where: { $0.level == .second }) { return .final }
        if sent.contains(where: { $0.level == .friendly }) { return .second }
        return .friendly
    }
}
