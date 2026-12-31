import SwiftData
import SwiftUI

@main
struct PiloteApp: App {
    @State private var appState = AppState()

    /// One local store holding every entity, including the V2/V3 tables so no
    /// migration is required when those features are switched on.
    private let container: ModelContainer = {
        let schema = Schema([
            UserAccount.self,
            Company.self,
            CompanyMember.self,
            Customer.self,
            Product.self,
            Quote.self,
            QuoteItem.self,
            Invoice.self,
            InvoiceItem.self,
            Payment.self,
            Reminder.self,
            AuditLog.self,
            AppNotification.self,
            TaxDeadline.self,
            BankConnection.self,
            BankAccount.self,
            BankTransaction.self,
            TransactionMatch.self,
            AccountingCategory.self,
            CategorizationRule.self,
            AIConversation.self,
            AIMessage.self,
            Chantier.self,
            ChantierLot.self,
            ChantierPhoto.self,
            StockItem.self,
            StockMovement.self,
            StockRequest.self,
            ChantierExpense.self,
            ChantierTimeEntry.self,
            ChantierAmendment.self
        ])
        do {
            return try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)])
        } catch {
            print("[Pilote] persistent store unavailable, falling back to memory: \(error.localizedDescription)")
            // Never crash on launch: fall back to an in-memory store so the user
            // still reaches a usable screen and can be informed.
            return try! ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)])
        }
    }()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(appState)
                .tint(Theme.emerald)
        }
        .modelContainer(container)
    }
}
