import Foundation

struct ScoreEntry: Codable, Identifiable, Equatable {
    var id = UUID()
    var score: Int
    var date: Date
    var levelReached: Int
    var rankReached: Int
    var levelsCleared: Int

    var levelName: String { Levels.level(levelReached).name }
    var rankName: String { Ranks.name(rankReached) }
}

struct SaveData: Codable {
    var scores: [ScoreEntry] = []
    var highestLevelUnlocked: Int = 0
    var totalGames: Int = 0
    var soundOn: Bool = true
    var musicOn: Bool = true
    var hapticsOn: Bool = true
}

/// Persists the leaderboard and unlock progress as JSON in Application Support.
///
/// Writes are atomic and every failure is survivable: if the file is missing or
/// corrupt we start from defaults rather than losing the app to a crash loop.
@Observable
final class ScoreStore {
    private(set) var data = SaveData()

    private let url: URL = {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory,
                                           in: .userDomainMask)[0]
            .appendingPathComponent("SpaceCadet", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("save.json")
    }()

    init() { load() }

    var highScore: Int { data.scores.first?.score ?? 0 }
    var topScores: [ScoreEntry] { data.scores }

    func isUnlocked(_ level: Int) -> Bool { level <= data.highestLevelUnlocked }

    func load() {
        guard let raw = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode(SaveData.self, from: raw)
        else { return }
        data = decoded
    }

    private func save() {
        guard let raw = try? JSONEncoder().encode(data) else { return }
        try? raw.write(to: url, options: .atomic)
    }

    /// Records a finished game. Returns true if it made the top of the table.
    @discardableResult
    func record(score: Int, level: Int, rank: Int, levelsCleared: Int) -> Bool {
        guard score > 0 else { return false }
        let wasBest = score > highScore
        data.totalGames += 1
        data.scores.append(ScoreEntry(score: score, date: Date(),
                                      levelReached: level, rankReached: rank,
                                      levelsCleared: levelsCleared))
        data.scores.sort { $0.score > $1.score }
        if data.scores.count > 10 { data.scores.removeLast(data.scores.count - 10) }
        save()
        return wasBest
    }

    func unlock(level: Int) {
        guard level > data.highestLevelUnlocked, level < Levels.count else { return }
        data.highestLevelUnlocked = level
        save()
    }

    func setSound(_ on: Bool)   { data.soundOn = on;   save() }
    func setMusic(_ on: Bool)   { data.musicOn = on;   save() }
    func setHaptics(_ on: Bool) { data.hapticsOn = on; save() }

    func resetAll() {
        data = SaveData()
        save()
    }
}
