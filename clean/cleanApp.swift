import SwiftUI

@main
struct CleanMacApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        MenuBarExtra("Clean", systemImage: "wand.and.stars") {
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
        Button("Убрать сейчас") { model.cleanNow() }
            .keyboardShortcut("k")

        if model.canUndoLastRun {
            Button("Отменить последнюю уборку") { model.undoLastRun() }
        }

        Button("Открыть папку с убранным") { model.openDestinationFolder() }
            .disabled(model.destinationURL == nil)

        Divider()

        Text(model.lastRun.map { "Последняя уборка: \($0.formatted(date: .abbreviated, time: .shortened))" }
             ?? "Ещё не убирали")
        Text(model.settings.agentEnabled
             ? "Агент: \(model.settings.frequency.title.lowercased())"
             : "Агент остановлен")

        Divider()

        Button("Настройки…") {
            NSApp.activate()
            openSettings()
        }
        .keyboardShortcut(",")

        Button("Выход") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }
}
