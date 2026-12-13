import AppKit
import Foundation

/// Security-scoped bookmarks: choosing folders and keeping sandbox access to them.
enum BookmarkManager {

    /// Shows an NSOpenPanel for choosing a single folder.
    @MainActor
    static func pickFolder(panelTitle: String, startingAt directory: URL? = nil) -> URL? {
        let panel = NSOpenPanel()
        panel.message = panelTitle
        panel.prompt = "Choose"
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

    /// Resolves a bookmark and starts accessing its URL.
    /// `isStale == true` means the bookmark should be recreated.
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
