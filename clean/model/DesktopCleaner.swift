import Foundation

/// One moved item (used for undo).
struct MoveRecord: Codable, Equatable {
    let fromPath: String
    let toPath: String
}

/// Moves items out of the source folder.
struct DesktopCleaner {

    /// Moves items from `sourceFolder` into `destinationRoot` (into a dated subfolder when grouping is set).
    /// Returns the moves that were made.
    func clean(sourceFolder: URL,
               destinationRoot: URL,
               grouping: Grouping,
               skipTagged: Bool,
               date: Date = Date()) throws -> [MoveRecord] {
        let fm = FileManager.default
        let keys: [URLResourceKey] = [.tagNamesKey]
        let items = try fm.contentsOfDirectory(at: sourceFolder,
                                               includingPropertiesForKeys: keys,
                                               options: [.skipsHiddenFiles])
        let destPath = destinationRoot.standardizedFileURL.resolvingSymlinksInPath().path

        let candidates = items.filter { item in
            // Never move the destination folder or a folder that contains it.
            let path = item.standardizedFileURL.resolvingSymlinksInPath().path
            if destPath == path || destPath.hasPrefix(path + "/") { return false }
            if skipTagged {
                let tags = (try? item.resourceValues(forKeys: Set(keys)))?.tagNames ?? []
                if !tags.isEmpty { return false }
            }
            return true
        }
        if candidates.isEmpty { return [] }

        let target = try makeTargetFolder(in: destinationRoot, for: date, grouping: grouping)

        var moves: [MoveRecord] = []
        for item in candidates {
            let dest = uniquedDestination(for: item, in: target, fileManager: fm)
            do {
                try fm.moveItem(at: item, to: dest)
                moves.append(MoveRecord(fromPath: item.path, toPath: dest.path))
            } catch {
                continue
            }
        }
        return moves
    }

    /// Moves items back. Returns how many were restored.
    func undo(_ moves: [MoveRecord]) -> Int {
        let fm = FileManager.default
        var undone = 0
        for m in moves.reversed() {
            guard fm.fileExists(atPath: m.toPath), !fm.fileExists(atPath: m.fromPath) else { continue }
            do {
                try fm.moveItem(atPath: m.toPath, toPath: m.fromPath)
                undone += 1
            } catch {
                continue
            }
        }
        return undone
    }

    /// Target folder: the root, YYYY-MM, or YYYY-MM-DD.
    private func makeTargetFolder(in root: URL, for date: Date, grouping: Grouping) throws -> URL {
        guard let format = grouping.dateFormat else { return root }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        formatter.dateFormat = format
        let target = root.appending(path: formatter.string(from: date), directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)
        return target
    }

    /// Adds a " (n)" suffix when the name is taken.
    private func uniquedDestination(for src: URL, in folder: URL, fileManager: FileManager) -> URL {
        var candidate = folder.appending(path: src.lastPathComponent)
        let ext = src.pathExtension
        let base = src.deletingPathExtension().lastPathComponent
        var counter = 1
        while fileManager.fileExists(atPath: candidate.path) {
            let name = ext.isEmpty ? "\(base) (\(counter))" : "\(base) (\(counter)).\(ext)"
            candidate = folder.appending(path: name)
            counter += 1
        }
        return candidate
    }
}
