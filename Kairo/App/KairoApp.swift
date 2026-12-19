import SwiftUI
import SwiftData

@main
struct KairoApp: App {
    @State private var appState = AppState()
    private let container = PersistenceController.makeContainer()

    var body: some Scene {
        Window("Kairo", id: "main") {
            RootView()
                .environment(appState)
                .frame(minWidth: KLayout.minWindowWidth, minHeight: KLayout.minWindowHeight)
        }
        .modelContainer(container)
        .defaultSize(width: 1400, height: 900)
        .windowResizability(.contentMinSize)
        .windowStyle(.hiddenTitleBar)
        .commands { AppCommands(appState: appState) }
    }
}
