import Foundation

/// One counted run, as kept for the stats. Saved on the phone, so don't rename the fields.
public struct RunRecord: Codable, Equatable, Sendable {
    public let mode: Mode
    /// Not shown yet. Saved because it can't be added to old runs later.
    public let date: Date
    public let hundredths: Int
    /// Milliseconds from each letter to the next: A to B first, Y to Z last. Includes the space.
    public let waits: [Int]
    /// Wrong keys pressed on the way to each of the 26 letters.
    public let misses: [Int]

    public init(_ result: RunResult, date: Date) {
        mode = result.mode
        self.date = date
        hundredths = result.hundredths
        waits = result.letterWaits
        misses = result.letterMisses
    }

    fileprivate var isBelievable: Bool {
        mode.believableTimes.contains(hundredths)
            && waits.count == 25 && waits.allSatisfy { $0 >= 0 }
            && misses.count == 26 && misses.allSatisfy { $0 >= 0 }
    }
}

/// Every counted run, oldest first. A file on this phone with one run per line, never sent anywhere.
public struct RunHistory: Sendable {
    private let file: URL

    public init(file: URL) {
        self.file = file
    }

    /// Adds a line without reading the file, so it stays quick however long the history gets.
    public func add(_ run: RunRecord) throws {
        // The line break comes first, so a line cut short by a crash can't damage the next one.
        let line = try Data("\n".utf8) + JSONEncoder().encode(run)
        if let handle = try? FileHandle(forWritingTo: file) {
            defer { try? handle.close() }
            try handle.seekToEnd()
            try handle.write(contentsOf: line)
        } else {
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            // Never replaces a history that exists but couldn't be opened.
            try line.write(to: file, options: .withoutOverwriting)
        }
    }

    /// Lines that can't be read are skipped.
    public func runs() -> [RunRecord] {
        guard let data = try? Data(contentsOf: file) else { return [] }
        let decoder = JSONDecoder()
        return data.split(separator: UInt8(ascii: "\n"))
            .compactMap { try? decoder.decode(RunRecord.self, from: Data($0)) }
            .filter(\.isBelievable)
    }

    /// Reads the file away from the main thread.
    public func stats() async -> [Mode: Stats] {
        let runs = Dictionary(grouping: runs(), by: \.mode)
        return Dictionary(uniqueKeysWithValues: Mode.allCases.map { ($0, Stats(runs: runs[$0] ?? [])) })
    }
}
