import Foundation
import SwiftData

/// Writes the append-only audit trail. Every mutation that touches money,
/// documents, access or banking must go through here.
nonisolated enum AuditService {
    static func record(
        _ action: AuditAction,
        companyID: UUID,
        user: UserAccount?,
        entityType: String,
        entityID: UUID?,
        entityLabel: String,
        metadata: String = "",
        context: ModelContext
    ) {
        let entry = AuditLog(
            companyID: companyID,
            userID: user?.id,
            userLabel: user?.displayName ?? "Système",
            action: action,
            entityType: entityType,
            entityID: entityID,
            entityLabel: entityLabel,
            metadata: metadata
        )
        context.insert(entry)
    }

    static func entries(companyID: UUID, limit: Int = 200, context: ModelContext) -> [AuditLog] {
        var descriptor = FetchDescriptor<AuditLog>(
            predicate: #Predicate { $0.companyID == companyID },
            sortBy: [SortDescriptor(\.timestamp, order: .reverse)]
        )
        descriptor.fetchLimit = limit
        return (try? context.fetch(descriptor)) ?? []
    }
}
