import Foundation
import QuartzCore
import SwiftUI

enum GameMode { case attract, serve, play, drained, levelCleared, over, paused }

struct ScorePop: Identifiable {
    let id = UUID()
    var p: Vec2
    var text: String
    var life: Double = 1
    var gold: Bool
}

struct Particle {
    var p: Vec2
    var v: Vec2
    var life: Double = 1
    var color: Color
    var size: Double
}

struct Mission {
    let name: String
    let detail: String
    let kind: Kind
    let goal: Int
    let award: Int
    enum Kind { case bumper, fuel, ace, saucer, sling, stand, points }
}

let missions: [Mission] = [
    Mission(name: "Practice Run",    detail: "Hit 8 pop bumpers.",              kind: .bumper, goal: 8,       award: 30_000),
    Mission(name: "Re-Fuel",         detail: "Drop the F-U-L target bank.",     kind: .fuel,   goal: 1,       award: 45_000),
    Mission(name: "Recon",           detail: "Complete the A-C-E lanes twice.", kind: .ace,    goal: 2,       award: 50_000),
    Mission(name: "Wormhole Survey", detail: "Enter the wormhole 2 times.",     kind: .saucer, goal: 2,       award: 60_000),
    Mission(name: "Ramp Assault",    detail: "Hit the slingshots 12 times.",    kind: .sling,  goal: 12,      award: 35_000),
    Mission(name: "Space Race",      detail: "Score 120,000 this ball.",        kind: .points, goal: 120_000, award: 75_000),
    Mission(name: "Beat the Clock",  detail: "Hit 6 stand-up targets.",         kind: .stand,  goal: 6,       award: 40_000)
]

// MARK: - Mutable feature state

final class LaneLamp { let spec: Playfield.LaneSpec; var lit = false; var flash: Double = 0
    init(_ s: Playfield.LaneSpec) { spec = s } }
final class DropTarget { let letter: String; let p: Vec2; var down = false; var flash: Double = 0
    init(_ l: String, _ p: Vec2) { letter = l; self.p = p } }
final class StandTarget { let letter: String; let p: Vec2; var hit = false; var flash: Double = 0
    init(_ l: String, _ p: Vec2) { letter = l; self.p = p } }
final class Bumper { let p: Vec2; var flash: Double = 0
    init(_ p: Vec2) { self.p = p } }

/// The whole game. Physics is stepped from a display link at a fixed substep,
/// and every mutation happens on the main actor so SwiftUI can observe it.
@MainActor
@Observable
final class GameEngine {

    // MARK: Published state
    var mode: GameMode = .attract
    var score = 0
    var ball = 1
    var ballsTotal = 3
    var rank = 0
    var bonusMultiplier = 1
    var bonusPoints = 0
    var levelIndex = 0
    var levelsCleared = 0
    var multiball = false
    var ballSave: Double = 0
    var tilted = false
    var tiltWarning = false
    var message = ""
    var messageTime: Double = 0
    var mission: Mission?
    var missionProgress = 0
    var missionDone = false
    var newHighScore = false

    var balls: [Ball] = []
    var lanes = Playfield.laneSpecs.map(LaneLamp.init)
    var fuel = Playfield.fuelSpecs.map { DropTarget($0.0, $0.1) }
    var locks = Playfield.lockSpecs.map { StandTarget($0.0, $0.1) }
    var bumpers = Playfield.bumperPositions.map(Bumper.init)
    var slingFlash: [Double] = [0, 0]
    var locksMade = 0
    var lockLit = false

    var saucerBall = false
    var saucerHold: Double = 0
    var saucerCooldown: Double = 0
    var saucerFlash: Double = 0
    var saucerStartsMultiball = false
    var saucerLocksAway = false

    var flipperL = Flipper(pivot: Playfield.leftPivot, restDeg: Playfield.leftRestDeg, upDeg: Playfield.leftUpDeg)
    var flipperR = Flipper(pivot: Playfield.rightPivot, restDeg: Playfield.rightRestDeg, upDeg: Playfield.rightUpDeg)

    var plungerY = Playfield.plungerRestY
    var plungerPower: Double = 0
    var plungerCharging = false
    var laneIdle: Double = 0

    var pops: [ScorePop] = []
    var particles: [Particle] = []
    var shake: Double = 0
    var flash: Double = 0
    var time: Double = 0
    /// Bumped every frame so SwiftUI's Canvas redraws.
    var frame = 0

    // stats — one per line; @Observable can't expand a comma-separated decl
    var bumperHits = 0
    var slingHits = 0
    var standHits = 0
    var saucerHits = 0
    var aceCompletions = 0

    var level: Level { Levels.level(levelIndex) }
    var progressToTarget: Double {
        min(1, Double(score) / Double(max(level.target, 1)))
    }

    var tiltMeter: Double = 0
    var generation = 0
    private var displayLink: CADisplayLink?
    private var lastTime: CFTimeInterval = 0

    let store: ScoreStore
    let audio: AudioEngine
    let haptics: Haptics

    init(store: ScoreStore, audio: AudioEngine, haptics: Haptics) {
        self.store = store
        self.audio = audio
        self.haptics = haptics
        balls = [Ball(Vec2(208, 300), Vec2(120, 120))]   // attract-mode demo ball
    }

    // MARK: - Loop

    func start() {
        guard displayLink == nil else { return }
        let link = CADisplayLink(target: DisplayLinkProxy { [weak self] dt in
            self?.tick(dt)
        }, selector: #selector(DisplayLinkProxy.fire))
        link.add(to: .main, forMode: .common)
        displayLink = link
    }

    func stop() {
        displayLink?.invalidate()
        displayLink = nil
        audio.stopMusic()
    }

    private func tick(_ dt: Double) {
        let clamped = min(dt, 1.0 / 30)
        update(clamped)
        frame &+= 1
    }

    // MARK: - Game flow

    func newGame(level: Int = 0) {
        generation += 1
        levelIndex = min(level, Levels.count - 1)
        score = 0; rank = 0; bonusMultiplier = 1; bonusPoints = 0
        levelsCleared = 0; newHighScore = false
        bumperHits = 0; slingHits = 0; standHits = 0; saucerHits = 0; aceCompletions = 0
        locksMade = 0; lockLit = false
        ballsTotal = self.level.balls
        ball = 1
        resetTargets(includingLocks: true)
        nextMission()
        pops.removeAll(); particles.removeAll()
        flipperL.pressed = false; flipperR.pressed = false
        serveBall()
        if store.data.musicOn { audio.startMusic() }
        say("\(self.level.name) — reach \(self.level.targetText)", big: true)
    }

    func startLevel(_ index: Int) {
        generation += 1
        levelIndex = min(index, Levels.count - 1)
        ballsTotal = level.balls
        ball = 1
        resetTargets(includingLocks: true)
        nextMission()
        serveBall()
        say("\(level.name) — reach \(level.targetText)", big: true)
    }

    private func serveBall() {
        mode = .serve
        bonusPoints = 0
        tilted = false; tiltMeter = 0; tiltWarning = false
        multiball = false
        balls = [Ball(Playfield.ballRestInLane)]
        plungerY = Playfield.plungerRestY
        plungerPower = 0
        plungerCharging = false
        saucerBall = false; saucerHold = 0; saucerCooldown = 0
        saucerStartsMultiball = false; saucerLocksAway = false
        laneIdle = 0
    }

    private func resetTargets(includingLocks: Bool) {
        lanes.forEach { $0.lit = false }
        fuel.forEach { $0.down = false }
        if includingLocks {
            locks.forEach { $0.hit = false }
            lockLit = false
        }
    }

    private func nextMission() {
        let pool = missions.filter { $0.name != mission?.name }
        mission = pool.randomElement()
        missionProgress = 0
        missionDone = false
    }

    // MARK: - Input

    func setFlipper(left: Bool, pressed: Bool) {
        let f = left ? flipperL : flipperR
        if pressed && !f.pressed {
            audio.flipper()
            haptics.tap(.light)
            laneChange(left ? -1 : 1)
        }
        f.pressed = pressed
    }

    /// Rotates which A-C-E lanes are lit, so the set can be completed from
    /// whichever lane you can actually reach. The centre lane is a near-vertical
    /// shot; without this, promotions would be vanishingly rare.
    private func laneChange(_ dir: Int) {
        guard mode == .play || mode == .serve else { return }
        let s = lanes.map(\.lit)
        guard s.contains(true), s.contains(false) else { return }
        for i in 0..<3 { lanes[i].lit = s[(i + (dir > 0 ? 1 : 2)) % 3] }
    }

    func beginPlunge() {
        guard mode == .serve || mode == .play, laneBall() != nil else { return }
        plungerCharging = true
    }

    func releasePlunge() {
        guard plungerCharging else { return }
        plungerCharging = false
        launch(power: plungerPower)
        plungerPower = 0
    }

    func laneBall() -> Ball? {
        balls.first { $0.p.x > 400 && $0.p.y > 740 && abs($0.v.y) < 90 }
    }

    private func launch(power: Double) {
        guard let b = laneBall() else { return }
        let p = min(max(power, 0.06), 1)
        b.v = Vec2(Double.random(in: -10...10), -Playfield.launchSpeed(power: p))
        b.inLane = true
        audio.launch()
        haptics.tap(.medium)
        if mode == .serve { mode = .play }
        if ballSave <= 0 { ballSave = level.ballSave }
        if Playfield.skillShotRange.contains(p) {
            let gen = generation
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(300))
                guard gen == self.generation, self.mode == .play else { return }
                self.addScore(25_000, at: Vec2(418, 690), label: "SKILL SHOT!")
                self.say("SKILL SHOT!  25,000", big: true)
                self.audio.fanfare()
                self.haptics.thud()
                self.burst(at: Vec2(418, 700), count: 30, color: .yellow, speed: 260)
            }
        }
    }

    func nudge(_ dx: Double) {
        guard mode == .play || mode == .serve, !tilted else { return }
        for b in balls { b.v += Vec2(dx * 150, -40) }
        shake = max(shake, 6)
        tiltMeter += 1
        audio.click()
        haptics.tap(.medium)
        if tiltMeter > 3.4 {
            tilted = true
            audio.tilt(); haptics.thud()
            say("TILT!  Flippers disabled.", big: true)
            shake = 16; flash = 0.6
        } else if tiltMeter > 2.2 && !tiltWarning {
            tiltWarning = true
            say("TILT WARNING!")
        }
    }

    func togglePause() {
        if mode == .paused {
            mode = .play
            if store.data.musicOn { audio.startMusic() }
        } else if mode == .play || mode == .serve {
            mode = .paused
            audio.stopMusic()
        }
    }

    func abandonGame() {
        finishGame()
    }

    // MARK: - Scoring

    var isLive: Bool { mode != .attract }

    func addScore(_ base: Int, at p: Vec2? = nil, label: String? = nil) {
        guard isLive else { return }
        let mult = (1 + Double(rank) * 0.25) * (multiball ? 2 : 1)
        let got = Int((Double(base) * mult).rounded())
        score += got
        bonusPoints += Int(Double(base) * 0.12)
        if let p {
            // stagger and cap, or a rattling slingshot stacks identical numbers
            pops.append(ScorePop(p: Vec2(p.x + .random(in: -9...9), p.y + .random(in: -7...7)),
                                 text: label ?? Format.score(got), gold: label != nil))
            if pops.count > 14 { pops.removeFirst() }
        }
        if let m = mission, m.kind == .points, !missionDone {
            missionProgress = score
            checkMission()
        }
        checkLevelTarget()
    }

    func bump(_ kind: Mission.Kind, _ amount: Int = 1) {
        guard let m = mission, !missionDone, m.kind == kind else { return }
        missionProgress += amount
        checkMission()
    }

    private func checkMission() {
        guard let m = mission, !missionDone, missionProgress >= m.goal else { return }
        missionDone = true
        addScore(m.award, at: Vec2(208, 400), label: "MISSION!")
        say("MISSION COMPLETE: \(m.name)", big: true)
        audio.fanfare(); haptics.success()
        flash = 1; shake = max(shake, 9)
        burst(at: Vec2(208, 400), count: 60, color: .pink, speed: 340)
        let gen = generation
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2.6))
            guard gen == self.generation, self.mode == .play || self.mode == .serve else { return }
            self.nextMission()
            if let n = self.mission { self.say("New orders: \(n.name)") }
        }
    }

    func rankUp() {
        guard isLive else { return }
        if rank < Ranks.all.count - 1 { rank += 1 }
        audio.fanfare(); haptics.success()
        flash = 1; shake = max(shake, 7)
        say("PROMOTED TO \(Ranks.name(rank).uppercased())!", big: true)
        addScore(15_000 + rank * 5_000, at: Vec2(208, 210), label: "PROMOTION")
        burst(at: Vec2(208, 200), count: 46, color: .green, speed: 320)
    }

    private func checkLevelTarget() {
        guard mode == .play || mode == .serve, score >= level.target else { return }
        clearLevel()
    }

    private func clearLevel() {
        mode = .levelCleared
        levelsCleared += 1
        audio.fanfare(); haptics.success()
        flash = 1; shake = 12
        store.unlock(level: levelIndex + 1)
        say("TOUR COMPLETE — \(level.name)", big: true)
        burst(at: Vec2(208, 420), count: 90, color: .cyan, speed: 420)
    }

    /// Called from the level-cleared screen.
    func advanceLevel() {
        if levelIndex + 1 >= Levels.count {
            finishGame(victory: true)
        } else {
            startLevel(levelIndex + 1)
        }
    }

    private func finishGame(victory: Bool = false) {
        mode = .over
        audio.stopMusic()
        audio.gameOver()
        newHighScore = store.record(score: score, level: levelIndex,
                                    rank: rank, levelsCleared: levelsCleared)
        say(victory ? "FLEET ADMIRAL — you cleared every tour!" : "GAME OVER", big: true)
    }

    func say(_ text: String, big: Bool = false) {
        message = text
        messageTime = big ? 2.6 : 1.7
    }

    func burst(at p: Vec2, count: Int, color: Color, speed: Double) {
        for _ in 0..<count {
            let a = Double.random(in: 0...(2 * .pi))
            let s = Double.random(in: 0.3...1) * speed
            particles.append(Particle(p: p, v: Vec2(cos(a) * s, sin(a) * s),
                                      color: color, size: .random(in: 1...3)))
        }
        if particles.count > 400 { particles.removeFirst(particles.count - 400) }
    }

    // MARK: - Ball loss

    func ballDrained(_ b: Ball) {
        balls.removeAll { $0 === b }
        guard isLive else { return }
        burst(at: Vec2(b.p.x, 830), count: 16, color: .blue, speed: 160)

        if !balls.isEmpty {
            if multiball && balls.count == 1 {
                multiball = false
                say("Multiball over")
            }
            audio.drain()
            return
        }
        if saucerBall { audio.drain(); return }   // one still held; not a real drain

        let gen = generation
        if ballSave > 0 {
            audio.ballSaved(); haptics.tap(.medium)
            say("BALL SAVED!", big: true)
            let nb = Ball(Playfield.ballRestInLane)
            balls.append(nb)
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(380))
                guard gen == self.generation, self.balls.contains(where: { $0 === nb }) else { return }
                nb.v = Vec2(Double.random(in: -10...10), -Playfield.launchSpeed(power: 0.75))
                self.audio.launch()
            }
            return
        }

        audio.drain(); haptics.thud()
        mode = .drained
        let bonus = bonusPoints * bonusMultiplier
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(750))
            guard gen == self.generation else { return }
            if bonus > 0 {
                self.addScore(bonus, at: Vec2(208, 500), label: "BONUS")
                self.audio.bank()
                self.say("Bonus \(Format.score(bonus))")
            }
            try? await Task.sleep(for: .seconds(1))
            guard gen == self.generation, self.mode == .drained else { return }
            if self.ball >= self.ballsTotal {
                self.finishGame()
            } else {
                self.ball += 1
                self.resetTargets(includingLocks: false)
                self.serveBall()
                self.say("Ball \(self.ball) — pull the plunger", big: true)
            }
        }
    }
}

/// CADisplayLink needs an ObjC target; this keeps the engine a plain actor.
private final class DisplayLinkProxy: NSObject {
    private let callback: (Double) -> Void
    private var last: CFTimeInterval = 0
    init(_ callback: @escaping (Double) -> Void) { self.callback = callback }
    @objc func fire(_ link: CADisplayLink) {
        if last == 0 { last = link.timestamp }
        let dt = link.timestamp - last
        last = link.timestamp
        callback(dt)
    }
}
