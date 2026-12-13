import Foundation
import Testing
@testable import clean

@Suite struct DesktopCleanerTests {
    let root: URL
    let source: URL
    let dest: URL
    let date = Date(timeIntervalSince1970: 1_765_000_000) // 2025-12-06 (UTC)

    init() throws {
        root = FileManager.default.temporaryDirectory.appending(path: "clean-tests-\(UUID().uuidString)")
        source = root.appending(path: "Desktop")
        dest = root.appending(path: "Archive")
        try FileManager.default.createDirectory(at: source, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: dest, withIntermediateDirectories: true)
    }

    private func touch(_ name: String, in folder: URL? = nil) throws -> URL {
        let url = (folder ?? source).appending(path: name)
        try Data("x".utf8).write(to: url)
        return url
    }

    private func subfolder(_ format: String) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = format
        return f.string(from: date)
    }

    @Test(arguments: [Grouping.byMonth, .byDay, .none])
    func movesIntoGroupedFolder(grouping: Grouping) throws {
        _ = try touch("a.txt")
        let moves = try DesktopCleaner().clean(sourceFolder: source, destinationRoot: dest,
                                               grouping: grouping, skipTagged: false, date: date)
        let target = grouping.dateFormat.map { dest.appending(path: subfolder($0)) } ?? dest
        #expect(moves.count == 1)
        #expect(FileManager.default.fileExists(atPath: target.appending(path: "a.txt").path))
        #expect(try FileManager.default.contentsOfDirectory(atPath: source.path).isEmpty)
    }

    @Test func skipsTaggedItems() throws {
        let tagged = try touch("tagged.txt")
        _ = try touch("plain.txt")
        try (tagged as NSURL).setResourceValue(["Red"], forKey: .tagNamesKey)

        let moves = try DesktopCleaner().clean(sourceFolder: source, destinationRoot: dest,
                                               grouping: .none, skipTagged: true, date: date)
        #expect(moves.map { URL(fileURLWithPath: $0.fromPath).lastPathComponent } == ["plain.txt"])
        #expect(FileManager.default.fileExists(atPath: source.appending(path: "tagged.txt").path))
    }

    @Test func renamesOnCollision() throws {
        _ = try touch("a.txt")
        _ = try touch("a.txt", in: dest)
        let moves = try DesktopCleaner().clean(sourceFolder: source, destinationRoot: dest,
                                               grouping: .none, skipTagged: false, date: date)
        #expect(moves.first.map { URL(fileURLWithPath: $0.toPath).lastPathComponent } == "a (1).txt")
    }

    @Test func doesNotMoveDestinationOrItsParent() throws {
        let inner = source.appending(path: "Box/Archive")
        try FileManager.default.createDirectory(at: inner, withIntermediateDirectories: true)
        _ = try touch("a.txt")
        let moves = try DesktopCleaner().clean(sourceFolder: source, destinationRoot: inner,
                                               grouping: .none, skipTagged: false, date: date)
        #expect(moves.count == 1)
        #expect(FileManager.default.fileExists(atPath: source.appending(path: "Box").path))
    }

    @Test func undoRestoresFiles() throws {
        _ = try touch("a.txt")
        let cleaner = DesktopCleaner()
        let moves = try cleaner.clean(sourceFolder: source, destinationRoot: dest,
                                      grouping: .byDay, skipTagged: false, date: date)
        #expect(cleaner.undo(moves) == 1)
        #expect(FileManager.default.fileExists(atPath: source.appending(path: "a.txt").path))
    }
}

@Suite struct ScheduleTests {
    let cal = Calendar(identifier: .gregorian)
    let now = Date(timeIntervalSince1970: 1_765_000_000)

    @Test func firstRunAlwaysCleans() {
        #expect(shouldClean(lastRun: nil, now: now, frequency: .daily, calendar: cal))
        #expect(shouldClean(lastRun: nil, now: now, frequency: .weekly, calendar: cal))
    }

    @Test func dailyCleansOncePerDay() {
        let startOfDay = cal.startOfDay(for: now)
        #expect(!shouldClean(lastRun: startOfDay, now: now, frequency: .daily, calendar: cal))
        #expect(shouldClean(lastRun: startOfDay.addingTimeInterval(-1), now: now, frequency: .daily, calendar: cal))
    }

    @Test func weeklyWaitsSevenDays() {
        let day: TimeInterval = 86_400
        #expect(!shouldClean(lastRun: now.addingTimeInterval(-6 * day), now: now, frequency: .weekly, calendar: cal))
        #expect(shouldClean(lastRun: now.addingTimeInterval(-7 * day), now: now, frequency: .weekly, calendar: cal))
    }
}
