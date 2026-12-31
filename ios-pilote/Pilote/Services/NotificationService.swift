import Foundation
import SwiftData
import UserNotifications

nonisolated enum NotificationCategoryKey: String, CaseIterable, Sendable {
    case paymentReceived = "payment_received"
    case invoiceDue = "invoice_due"
    case bankTransaction = "bank_transaction"
    case weeklySummary = "weekly_summary"
    case deadline = "deadline"

    nonisolated var label: String {
        switch self {
        case .paymentReceived: "Paiements reçus"
        case .invoiceDue: "Factures à échéance"
        case .bankTransaction: "Transactions détectées"
        case .weeklySummary: "Résumé hebdomadaire"
        case .deadline: "Échéances administratives"
        }
    }

    nonisolated var detail: String {
        switch self {
        case .paymentReceived: "Quand un règlement est enregistré."
        case .invoiceDue: "La veille et le jour de l'échéance."
        case .bankTransaction: "Quand une transaction semble correspondre à une facture."
        case .weeklySummary: "Chaque lundi matin."
        case .deadline: "Avant vos échéances configurées."
        }
    }

    nonisolated var defaultsKey: String { "notifications.\(rawValue)" }
}

/// Local + push notification architecture. V1 schedules local notifications for
/// due invoices; the same payload shape is what a server push would deliver.
@Observable
final class NotificationService {
    static let shared = NotificationService()

    var authorizationGranted: Bool = false
    var lastPermissionError: String?

    private init() {}

    func isEnabled(_ key: NotificationCategoryKey) -> Bool {
        UserDefaults.standard.object(forKey: key.defaultsKey) as? Bool ?? true
    }

    func setEnabled(_ enabled: Bool, for key: NotificationCategoryKey) {
        UserDefaults.standard.set(enabled, forKey: key.defaultsKey)
    }

    func requestAuthorization() async {
        do {
            let granted = try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
            authorizationGranted = granted
            lastPermissionError = nil
        } catch {
            authorizationGranted = false
            lastPermissionError = "Les notifications n'ont pas pu être activées."
        }
    }

    func refreshAuthorizationStatus() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        authorizationGranted = settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional
    }

    /// Creates an in-app feed entry and, when possible, a local notification.
    func post(title: String, body: String, symbol: String, category: NotificationCategoryKey, companyID: UUID, relatedEntityID: UUID? = nil, context: ModelContext, fireAt: Date? = nil) {
        guard isEnabled(category) else { return }
        let entry = AppNotification(companyID: companyID, title: title, bodyText: body, symbol: symbol, categoryKey: category.rawValue, relatedEntityID: relatedEntityID)
        context.insert(entry)

        guard authorizationGranted else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default

        var trigger: UNNotificationTrigger?
        if let fireAt, fireAt > Date() {
            let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: fireAt)
            trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        }
        let request = UNNotificationRequest(identifier: entry.id.uuidString, content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request) { error in
            if let error { print("[Notifications] scheduling failed: \(error.localizedDescription)") }
        }
    }

    /// Schedules a due-date alert for an invoice, replacing any previous one.
    func scheduleDueReminder(for invoice: Invoice, context: ModelContext) {
        guard isEnabled(.invoiceDue), authorizationGranted else { return }
        let identifier = "invoice-due-\(invoice.id.uuidString)"
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [identifier])
        guard invoice.status == .sent || invoice.status == .partiallyPaid else { return }
        guard let fireDate = Calendar.current.date(bySettingHour: 9, minute: 0, second: 0, of: invoice.dueDate), fireDate > Date() else { return }

        let content = UNMutableNotificationContent()
        content.title = "Facture arrivée à échéance"
        content.body = "\(invoice.number) · \(Formatters.money(invoice.remainingAmount, currency: invoice.currency)) — \(invoice.clientLabel)"
        content.sound = .default
        let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: fireDate)
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: UNCalendarNotificationTrigger(dateMatching: components, repeats: false))
        UNUserNotificationCenter.current().add(request) { error in
            if let error { print("[Notifications] due reminder failed: \(error.localizedDescription)") }
        }
    }

    func unreadCount(companyID: UUID, context: ModelContext) -> Int {
        let descriptor = FetchDescriptor<AppNotification>(predicate: #Predicate { $0.companyID == companyID && $0.readAt == nil })
        return (try? context.fetchCount(descriptor)) ?? 0
    }
}
