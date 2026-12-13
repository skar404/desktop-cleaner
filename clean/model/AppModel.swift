import AppKit
import Foundation
import ServiceManagement
import SwiftUI
import UserNotifications

/// How cleaned items are grouped.
enum Grouping: String, Codable, CaseIterable, Identifiable {
    case none, byMonth, byDay
    var id: String { rawValue }

    var title: String {
        switch self {
        case .none:    return "All in one folder"
        case .byMonth: return "By month (YYYY-MM)"
        case .byDay:   return "By day (YYYY-MM-DD)"
        }
    }

    var dateFormat: String? {
        switch self {
        case .none:    return nil
        case .byMonth: return "yyyy-MM"
        case .byDay:   return "yyyy-MM-dd"
        }
    }
}

/// How often the agent cleans automatically.
enum Frequency: String, Codable, CaseIterable, Identifiable {
    case daily, weekly
    var id: String { rawValue }

    var title: String {
        switch self {
        case .daily:  return "Every day"
        case .weekly: return "Every week"
        }
    }
}

/// The agent's decision: is it time to clean?
/// daily: the last clean was not today; weekly: 7 or more days have passed.
func shouldClean(lastRun: Date?, now: Date, frequency: Frequency, calendar: Calendar = .current) -> Bool {
    guard let lastRun else { return true }
    switch frequency {
    case .daily:
        return !calendar.isDate(lastRun, inSameDayAs: now)
    case .weekly:
        return now.timeIntervalSince(lastRun) >= 7 * 24 * 60 * 60
    }
}

private enum DefaultsKey {
    static let settings  = "Clean.Settings.v2"
    static let lastRun   = "Clean.LastRun"
    static let lastMoves = "Clean.LastMoves.v1"
}

struct CleanSettings: Codable {
    var sourceBookmark: Data?
    var destinationBookmark: Data?
    var grouping: Grouping = .byMonth
    var frequency: Frequency = .daily
    var skipTagged: Bool = true
    /// The background agent is on (the "Start & Hide" button).
    var agentEnabled: Bool = false
}

@MainActor
final class AppModel: ObservableObject {
    /// How often the agent checks whether it is time to clean.
    static let checkInterval: TimeInterval = 60 * 60

    @Published private(set) var settings: CleanSettings = AppModel.loadSettings()
    @Published private(set) var lastRun: Date?
    @Published private(set) var canUndoLastRun = false
    @Published private(set) var sourceURL: URL?
    @Published private(set) var destinationURL: URL?
    @Published private(set) var launchAtLogin = SMAppService.mainApp.status == .enabled

    private let cleaner = DesktopCleaner()
    private var timer: Timer?

    init() {
        lastRun = UserDefaults.standard.object(forKey: DefaultsKey.lastRun) as? Date
        canUndoLastRun = !loadMoves().isEmpty
        resolveFolders()
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert]) { _, _ in }
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.agentTick() }
        }
        restartAgent()
    }

    // MARK: - Persistence

    private static func loadSettings() -> CleanSettings {
        guard let data = UserDefaults.standard.data(forKey: DefaultsKey.settings),
              let cfg = try? JSONDecoder().decode(CleanSettings.self, from: data) else {
            return CleanSettings()
        }
        return cfg
    }

    private func update(_ change: (inout CleanSettings) -> Void) {
        change(&settings)
        if let data = try? JSONEncoder().encode(settings) {
            UserDefaults.standard.set(data, forKey: DefaultsKey.settings)
        }
    }

    private func loadMoves() -> [MoveRecord] {
        guard let data = UserDefaults.standard.data(forKey: DefaultsKey.lastMoves),
              let moves = try? JSONDecoder().decode([MoveRecord].self, from: data) else { return [] }
        return moves
    }

    private func saveMoves(_ moves: [MoveRecord]) {
        if let data = try? JSONEncoder().encode(moves) {
            UserDefaults.standard.set(data, forKey: DefaultsKey.lastMoves)
        }
        canUndoLastRun = !moves.isEmpty
    }

    // MARK: - Folders

    private func resolveFolders() {
        sourceURL?.stopAccessingSecurityScopedResource()
        destinationURL?.stopAccessingSecurityScopedResource()
        sourceURL = resolve(\.sourceBookmark)
        destinationURL = resolve(\.destinationBookmark)
    }

    private func resolve(_ key: WritableKeyPath<CleanSettings, Data?>) -> URL? {
        guard let data = settings[keyPath: key],
              let (url, isStale) = BookmarkManager.resolve(scopedBookmark: data) else { return nil }
        if isStale, let fresh = BookmarkManager.makeScopedBookmark(for: url) {
            update { $0[keyPath: key] = fresh }
        }
        return url
    }

    @discardableResult
    func pickSourceFolder() -> Bool {
        let desktop = FileManager.default.homeDirectoryForCurrentUser.appending(path: "Desktop")
        guard let url = BookmarkManager.pickFolder(panelTitle: "Which folder should be cleaned? Usually this is your Desktop.",
                                                   startingAt: sourceURL ?? desktop),
              let data = BookmarkManager.makeScopedBookmark(for: url) else { return false }
        update { $0.sourceBookmark = data }
        resolveFolders()
        return true
    }

    @discardableResult
    func pickDestinationFolder() -> Bool {
        let documents = FileManager.default.homeDirectoryForCurrentUser.appending(path: "Documents")
        guard let url = BookmarkManager.pickFolder(panelTitle: "Where should cleaned items go?",
                                                   startingAt: destinationURL ?? documents),
              let data = BookmarkManager.makeScopedBookmark(for: url) else { return false }
        update { $0.destinationBookmark = data }
        resolveFolders()
        return true
    }

    func openDestinationFolder() {
        guard let destinationURL else { return }
        NSWorkspace.shared.activateFileViewerSelecting([destinationURL])
    }

    // MARK: - Settings

    func setGrouping(_ value: Grouping) { update { $0.grouping = value } }
    func setFrequency(_ value: Frequency) { update { $0.frequency = value } }
    func setSkipTagged(_ value: Bool) { update { $0.skipTagged = value } }

    func setAgentEnabled(_ value: Bool) {
        update { $0.agentEnabled = value }
        restartAgent()
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            notify("Could not change launch at login", error.localizedDescription)
        }
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }

    // MARK: - Agent

    private func restartAgent() {
        timer?.invalidate()
        timer = nil
        guard settings.agentEnabled else { return }
        timer = Timer.scheduledTimer(withTimeInterval: Self.checkInterval, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.agentTick() }
        }
        agentTick()
    }

    private func agentTick() {
        guard settings.agentEnabled,
              shouldClean(lastRun: lastRun, now: Date(), frequency: settings.frequency) else { return }
        // The agent never shows dialogs: without chosen folders it just waits.
        guard sourceURL != nil, destinationURL != nil else { return }
        cleanNow()
    }

    // MARK: - Cleaning

    func cleanNow() {
        if sourceURL == nil, !pickSourceFolder() { return }
        if destinationURL == nil, !pickDestinationFolder() { return }
        guard let src = sourceURL, let dst = destinationURL else { return }

        do {
            let moves = try cleaner.clean(sourceFolder: src,
                                          destinationRoot: dst,
                                          grouping: settings.grouping,
                                          skipTagged: settings.skipTagged)
            let now = Date()
            lastRun = now
            UserDefaults.standard.set(now, forKey: DefaultsKey.lastRun)
            if moves.isEmpty {
                notify("Already clean", "Nothing to move.")
            } else {
                saveMoves(moves)
                notify("Clean finished", "Items moved: \(moves.count)")
            }
        } catch {
            notify("Clean failed", error.localizedDescription)
        }
    }

    func undoLastRun() {
        let moves = loadMoves()
        guard !moves.isEmpty else { return }
        let undone = cleaner.undo(moves)
        saveMoves([])
        notify("Clean undone", "Items restored: \(undone) of \(moves.count)")
    }

    private func notify(_ title: String, _ body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }
}
