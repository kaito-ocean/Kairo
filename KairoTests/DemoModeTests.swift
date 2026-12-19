import Testing
import Foundation
import SwiftData
@testable import Kairo

@Suite("Demo account")
@MainActor
struct DemoModeTests {
    @Test("Demo data is separate, resettable and discarded on exit")
    func switchingKeepsRealDataSeparate() throws {
        let store = DataStore()
        let real = store.container
        let realHabitsBefore = try real.mainContext.fetchCount(FetchDescriptor<Habit>())

        store.enterDemo()
        #expect(store.isDemo)
        #expect(store.container !== real)
        let demoHabits = try store.container.mainContext.fetch(FetchDescriptor<Habit>())
        #expect(demoHabits.count == 5)
        #expect(try store.container.mainContext.fetchCount(FetchDescriptor<HabitCompletion>()) > 100)
        #expect(try store.container.mainContext.fetchCount(FetchDescriptor<TodoTask>()) > 0)

        // Changes inside the demo never reach the real store.
        HabitService(context: store.container.mainContext).delete(demoHabits[0])
        #expect(try real.mainContext.fetchCount(FetchDescriptor<Habit>()) == realHabitsBefore)

        // Resetting the demo starts from fresh sample data.
        store.enterDemo()
        #expect(try store.container.mainContext.fetchCount(FetchDescriptor<Habit>()) == 5)

        store.exitDemo()
        #expect(!store.isDemo)
        #expect(store.container === real)
        #expect(try real.mainContext.fetchCount(FetchDescriptor<Habit>()) == realHabitsBefore)
    }
}
