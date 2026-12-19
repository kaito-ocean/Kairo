import SwiftUI

/// Native menu bar commands and keyboard shortcuts.
struct AppCommands: Commands {
    let appState: AppState

    var body: some Commands {
        CommandGroup(replacing: .appSettings) {
            Button("Settings…") { appState.navigate(to: .settings) }
                .keyboardShortcut(",", modifiers: .command)
        }

        CommandGroup(replacing: .newItem) {
            Button("New Task") { appState.showNewTask = true }
                .keyboardShortcut("n", modifiers: .command)
            Button("New Habit") { appState.showNewHabit = true }
                .keyboardShortcut("n", modifiers: [.command, .shift])
        }

        CommandGroup(after: .textEditing) {
            Button("Search Habits and Tasks…") { appState.showSearch = true }
                .keyboardShortcut("f", modifiers: .command)
        }

        CommandMenu("Go") {
            ForEach(AppSection.allCases.filter { $0.shortcut != nil }) { section in
                Button(section.title) { appState.navigate(to: section) }
                    .keyboardShortcut(section.shortcut!, modifiers: .command)
            }
        }
    }
}
