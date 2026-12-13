import SwiftUI

/// Окно настроек с тремя вкладками, как в оригинале: Статус, Настройки, Инфо.
struct PreferencesView: View {
    var body: some View {
        TabView {
            Tab("Статус", systemImage: "power") { StatusTab() }
            Tab("Настройки", systemImage: "gearshape") { SettingsTab() }
            Tab("Инфо", systemImage: "info.circle") { InfoTab() }
        }
        .frame(width: 480)
    }
}

private struct StatusTab: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        Form {
            Section {
                LabeledContent("Агент") {
                    Text(model.settings.agentEnabled ? "Работает" : "Остановлен")
                        .foregroundStyle(model.settings.agentEnabled ? .green : .secondary)
                }
                LabeledContent("Последняя уборка") {
                    Text(model.lastRun?.formatted(date: .abbreviated, time: .shortened) ?? "Ещё не было")
                }
            }
            Section {
                HStack {
                    if model.settings.agentEnabled {
                        Button("Остановить") { model.setAgentEnabled(false) }
                    } else {
                        Button("Запустить и скрыть") {
                            model.setAgentEnabled(true)
                            NSApp.keyWindow?.close()
                        }
                        .keyboardShortcut(.defaultAction)
                    }
                    Button("Убрать сейчас") { model.cleanNow() }
                    Spacer()
                    if model.canUndoLastRun {
                        Button("Отменить последнюю") { model.undoLastRun() }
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
            Section("Папки") {
                folderRow("Что убирать", url: model.sourceURL) { model.pickSourceFolder() }
                folderRow("Куда складывать", url: model.destinationURL) { model.pickDestinationFolder() }
            }
            Section("Уборка") {
                Picker("Группировать", selection: binding(\.grouping, model.setGrouping)) {
                    ForEach(Grouping.allCases) { Text($0.title).tag($0) }
                }
                Picker("Частота", selection: binding(\.frequency, model.setFrequency)) {
                    ForEach(Frequency.allCases) { Text($0.title).tag($0) }
                }
                Toggle("Пропускать файлы с метками", isOn: binding(\.skipTagged, model.setSkipTagged))
            }
            Section {
                Toggle("Запускать при входе в систему", isOn: Binding(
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
                Text(url.map { ($0.path as NSString).abbreviatingWithTildeInPath } ?? "Не выбрано")
                    .foregroundStyle(url == nil ? .secondary : .primary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Button("Выбрать…", action: pick)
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
            Text("Когда агент запущен, он раз в час проверяет, не пора ли убирать: при ежедневной уборке — наступил ли новый день, при еженедельной — прошло ли 7 дней с прошлой уборки. Проверка выполняется и после выхода Mac из сна, поэтому пропущенная уборка состоится при первой возможности.")
            Text("Файлы не удаляются, а переносятся в выбранную папку: все в одну, по месяцам или по дням. Последнюю уборку можно отменить из меню.")
            Text("Файлы с метками Finder можно оставлять на месте.")
        }
        .foregroundStyle(.secondary)
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
