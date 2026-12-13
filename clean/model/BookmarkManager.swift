import AppKit
import Foundation

/// Работа с security-scoped bookmarks: выбор папки, сохранение и восстановление доступа в Sandbox.
enum BookmarkManager {

    /// Показывает NSOpenPanel для выбора одной папки.
    @MainActor
    static func pickFolder(panelTitle: String, startingAt directory: URL? = nil) -> URL? {
        let panel = NSOpenPanel()
        panel.message = panelTitle
        panel.prompt = "Выбрать"
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.directoryURL = directory
        NSApp.activate()
        return panel.runModal() == .OK ? panel.url : nil
    }

    static func makeScopedBookmark(for url: URL) -> Data? {
        try? url.bookmarkData(options: .withSecurityScope,
                              includingResourceValuesForKeys: nil,
                              relativeTo: nil)
    }

    /// Восстанавливает URL из закладки и открывает к нему доступ.
    /// `isStale == true` означает, что закладку нужно пересоздать.
    static func resolve(scopedBookmark data: Data) -> (url: URL, isStale: Bool)? {
        var isStale = false
        guard let url = try? URL(resolvingBookmarkData: data,
                                 options: .withSecurityScope,
                                 relativeTo: nil,
                                 bookmarkDataIsStale: &isStale) else { return nil }
        _ = url.startAccessingSecurityScopedResource()
        return (url, isStale)
    }
}
