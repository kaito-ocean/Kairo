import SwiftUI
import SwiftData

@main
struct KairoApp: App {
    @State private var appState = AppState()
    @State private var dataStore = DataStore()

    var body: some Scene {
        Window("Kairo", id: "main") {
            RootView()
                .environment(appState)
                .environment(dataStore)
                .modelContainer(dataStore.container)
                // Rebuild every view (and its queries) when switching between real and demo data.
                .id(dataStore.isDemo)
                .frame(minWidth: KLayout.minWindowWidth, minHeight: KLayout.minWindowHeight)
        }
        .defaultSize(width: 1400, height: 900)
        .windowResizability(.contentMinSize)
        .windowStyle(.hiddenTitleBar)
        .commands { AppCommands(appState: appState) }
    }
}
