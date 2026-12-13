import SwiftUI

/// Settings window with three tabs: Status, Settings, Info.
struct PreferencesView: View {
    var body: some View {
        TabView {
            Tab("Status", systemImage: "power") { StatusTab() }
            Tab("Settings", systemImage: "gearshape") { SettingsTab() }
            Tab("Info", systemImage: "info.circle") { InfoTab() }
        }
        .frame(width: 480)
    }
}

private struct StatusTab: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        Form {
            Section {
                LabeledContent("Agent") {
                    Text(model.settings.agentEnabled ? "Running" : "Stopped")
                        .foregroundStyle(model.settings.agentEnabled ? .green : .secondary)
                }
                LabeledContent("Last clean") {
                    Text(model.lastRun?.formatted(date: .abbreviated, time: .shortened) ?? "Never")
                }
            }
            Section {
                HStack {
                    if model.settings.agentEnabled {
                        Button("Stop") { model.setAgentEnabled(false) }
                    } else {
                        Button("Start & Hide") {
                            model.setAgentEnabled(true)
                            NSApp.keyWindow?.close()
                        }
                        .keyboardShortcut(.defaultAction)
                    }
                    Button("Clean Now") { model.cleanNow() }
                    Spacer()
                    if model.canUndoLastRun {
                        Button("Undo Last Clean") { model.undoLastRun() }
                    }
                }
            }
        }
        .formStyle(.grouped)
    }
}

private struct SettingsTab: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        Form {
            Section("Folders") {
                folderRow("Folder to clean", url: model.sourceURL) { model.pickSourceFolder() }
                folderRow("Folder for cleaned items", url: model.destinationURL) { model.pickDestinationFolder() }
            }
            Section("Cleaning") {
                Picker("Group items", selection: binding(\.grouping, model.setGrouping)) {
                    ForEach(Grouping.allCases) { Text($0.title).tag($0) }
                }
                Picker("Clean frequency", selection: binding(\.frequency, model.setFrequency)) {
                    ForEach(Frequency.allCases) { Text($0.title).tag($0) }
                }
                Toggle("Skip items with tags", isOn: binding(\.skipTagged, model.setSkipTagged))
            }
            Section {
                Toggle("Launch at login", isOn: Binding(
                    get: { model.launchAtLogin },
                    set: { model.setLaunchAtLogin($0) }
                ))
            }
        }
        .formStyle(.grouped)
    }

    private func folderRow(_ title: String, url: URL?, pick: @escaping () -> Void) -> some View {
        LabeledContent(title) {
            HStack {
                Text(url.map { ($0.path as NSString).abbreviatingWithTildeInPath } ?? "Not selected")
                    .foregroundStyle(url == nil ? .secondary : .primary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Button("Choose…", action: pick)
            }
        }
    }

    private func binding<T>(_ key: KeyPath<CleanSettings, T>, _ set: @escaping (T) -> Void) -> Binding<T> {
        Binding(get: { model.settings[keyPath: key] }, set: set)
    }
}

private struct InfoTab: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("While the agent is running, it checks once an hour whether it is time to clean: for daily cleaning, whether a new day has started; for weekly cleaning, whether 7 days have passed since the last clean. It also checks when your Mac wakes from sleep, so a missed clean happens as soon as possible.")
            Text("Files are never deleted. They are moved into the folder you choose: all into one folder, grouped by month, or grouped by day. You can undo the last clean from the menu.")
            Text("Items with Finder tags can be left in place.")
        }
        .foregroundStyle(.secondary)
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
