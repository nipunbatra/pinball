import Foundation

/// A tour of duty. Clear the target score within your balls and you're posted
/// to the next one, with a fresh set of balls and a table that fights back a
/// little harder.
struct Level: Identifiable {
    let id: Int
    let name: String
    let callsign: String
    let target: Int
    /// Playfield gravity. The web build runs at 1000; higher is faster and
    /// leaves less time to react at the flippers.
    let gravity: Double
    let ballSave: Double
    let balls: Int
    /// Locks needed to start multiball.
    let locksForMultiball: Int
    let twist: String

    var targetText: String { Format.score(target) }
}

enum Levels {
    static let all: [Level] = [
        Level(id: 0, name: "Basic Training", callsign: "LUNA ORBIT",
              target: 150_000, gravity: 880, ballSave: 12, balls: 3,
              locksForMultiball: 2,
              twist: "Long ball save. Two locks light multiball."),
        Level(id: 1, name: "First Posting", callsign: "MARS TRANSFER",
              target: 300_000, gravity: 950, ballSave: 9, balls: 3,
              locksForMultiball: 2,
              twist: "The table speeds up."),
        Level(id: 2, name: "Deep Patrol", callsign: "BELT SWEEP",
              target: 550_000, gravity: 1000, ballSave: 7, balls: 3,
              locksForMultiball: 3,
              twist: "Standard gravity. Three locks for multiball now."),
        Level(id: 3, name: "Contact", callsign: "JOVIAN GATE",
              target: 900_000, gravity: 1060, ballSave: 5, balls: 3,
              locksForMultiball: 3,
              twist: "Faster still, and the ball save is short."),
        Level(id: 4, name: "Running Battle", callsign: "SATURN RUN",
              target: 1_400_000, gravity: 1120, ballSave: 4, balls: 3,
              locksForMultiball: 3,
              twist: "No margin for error at the flippers."),
        Level(id: 5, name: "The Long Dark", callsign: "OORT PICKET",
              target: 2_000_000, gravity: 1180, ballSave: 3, balls: 4,
              locksForMultiball: 3,
              twist: "Brutal — but you get a fourth ball."),
        Level(id: 6, name: "Fleet Command", callsign: "HOME FLEET",
              target: 3_000_000, gravity: 1240, ballSave: 3, balls: 4,
              locksForMultiball: 3,
              twist: "Final posting. Everything, all at once.")
    ]

    static func level(_ i: Int) -> Level { all[min(max(i, 0), all.count - 1)] }
    static var count: Int { all.count }
}

enum Ranks {
    static let all = ["Cadet", "Ensign", "Lieutenant", "Captain",
                      "Lt. Commander", "Commander", "Commodore",
                      "Admiral", "Fleet Admiral"]
    static func name(_ i: Int) -> String { all[min(max(i, 0), all.count - 1)] }
}

enum Format {
    /// Pinned to en_US grouping. Scores are a game-board convention, not a
    /// locale-formatted quantity — under en_IN the default formatter renders
    /// 150000 as "1,50,000", which reads wrong on a pinball backglass.
    private static let fmt: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.locale = Locale(identifier: "en_US_POSIX")
        f.groupingSeparator = ","
        f.groupingSize = 3
        f.usesGroupingSeparator = true
        return f
    }()
    static func score(_ n: Int) -> String {
        fmt.string(from: NSNumber(value: n)) ?? "\(n)"
    }
}
