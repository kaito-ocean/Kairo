import Foundation
import SwiftData

/// Versioned schema so future model changes can ship with a migration stage
/// instead of breaking existing stores.
nonisolated enum KairoSchemaV1: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }
    static var models: [any PersistentModel.Type] {
        [Habit.self, HabitCompletion.self, TodoTask.self, TaskTimeSession.self]
    }
}

nonisolated enum KairoMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [KairoSchemaV1.self] }
    static var stages: [MigrationStage] { [] }
}

enum PersistenceController {
    /// `-KairoDemoData YES` launches with an in-memory store filled with demo
    /// data (for development and screenshots only; never touches real data).
    static var isDemoMode: Bool { UserDefaults.standard.bool(forKey: "KairoDemoData") }

    static func makeContainer(inMemory: Bool = false) -> ModelContainer {
        let schema = Schema(versionedSchema: KairoSchemaV1.self)
        let configuration = ModelConfiguration(
            "Kairo",
            schema: schema,
            isStoredInMemoryOnly: inMemory || isDemoMode,
            cloudKitDatabase: .none
        )
        do {
            let container = try ModelContainer(for: schema, migrationPlan: KairoMigrationPlan.self, configurations: configuration)
            if isDemoMode && !inMemory { DemoData.populate(container.mainContext) }
            return container
        } catch {
            // Never delete or replace an unreadable store automatically: that would discard history.
            fatalError("Kairo could not open its data store: \(error.localizedDescription)")
        }
    }
}
