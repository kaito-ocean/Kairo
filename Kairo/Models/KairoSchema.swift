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
    /// `-KairoDemoData YES` launches straight into the demo account (handy for screenshots).
    static var launchInDemoMode: Bool { UserDefaults.standard.bool(forKey: "KairoDemoData") }

    /// The user's real store on disk, or a throwaway in-memory store when `inMemory` is true.
    static func makeContainer(inMemory: Bool = false, name: String = "Kairo") -> ModelContainer {
        let schema = Schema(versionedSchema: KairoSchemaV1.self)
        let configuration = ModelConfiguration(name, schema: schema, isStoredInMemoryOnly: inMemory, cloudKitDatabase: .none)
        do {
            return try ModelContainer(for: schema, migrationPlan: KairoMigrationPlan.self, configurations: configuration)
        } catch {
            // Never delete or replace an unreadable store automatically: that would discard history.
            fatalError("Kairo could not open its data store: \(error.localizedDescription)")
        }
    }

    /// A fresh in-memory store filled with sample data. Nothing in it is ever saved to disk.
    static func makeDemoContainer() -> ModelContainer {
        let container = makeContainer(inMemory: true, name: "KairoDemo")
        DemoData.populate(container.mainContext)
        return container
    }
}

/// Owns the active data store and switches between the user's real data and
/// the demo account. The real store stays open and untouched while in demo mode.
@Observable
final class DataStore {
    private let realContainer: ModelContainer
    private(set) var container: ModelContainer
    private(set) var isDemo: Bool

    init() {
        realContainer = PersistenceController.makeContainer()
        let demo = PersistenceController.launchInDemoMode
        isDemo = demo
        container = demo ? PersistenceController.makeDemoContainer() : realContainer
    }

    /// Switches to a freshly generated demo account (any earlier demo changes are discarded).
    func enterDemo() {
        container = PersistenceController.makeDemoContainer()
        isDemo = true
    }

    /// Returns to the user's own data and throws the demo store away.
    func exitDemo() {
        container = realContainer
        isDemo = false
    }
}
