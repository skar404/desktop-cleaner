import SwiftUI

@main
struct CleanMacApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        MenuBarExtra("Desktop Cleaner", systemImage: "wand.and.stars") {
            MenuContent()
                .environmentObject(model)
        }

        Settings {
            PreferencesView()
                .environmentObject(model)
        }
    }
}

private struct MenuContent: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        Button("Clean Now") { model.cleanNow() }
            .keyboardShortcut("k")

        if model.canUndoLastRun {
            Button("Undo Last Clean") { model.undoLastRun() }
        }

        Button("Open Cleaned Items Folder") { model.openDestinationFolder() }
            .disabled(model.destinationURL == nil)

        Divider()

        Text(model.lastRun.map { "Last clean: \($0.formatted(date: .abbreviated, time: .shortened))" }
             ?? "Not cleaned yet")
        Text(model.settings.agentEnabled
             ? "Agent: \(model.settings.frequency.title.lowercased())"
             : "Agent stopped")

        Divider()

        Button("Settings…") {
            NSApp.activate()
            openSettings()
        }
        .keyboardShortcut(",")

        Button("Quit") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }
}
