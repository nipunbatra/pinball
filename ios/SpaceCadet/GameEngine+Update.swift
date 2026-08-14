import Foundation
import SwiftUI

extension GameEngine {

    func update(_ dt: Double) {
        guard mode != .paused else { return }
        time += dt

        // Plunger
        if plungerCharging {
            plungerPower = min(1, plungerPower + dt * 1.25)
            plungerY = Playfield.plungerRestY + plungerPower * Playfield.plungerTravel
        } else if plungerY > Playfield.plungerRestY {
            plungerY = max(Playfield.plungerRestY, plungerY - dt * 900)
        }

        if mode != .over && mode != .levelCleared {
            flipperL.step(dt, tilted: tilted)
            flipperR.step(dt, tilted: tilted)

            let substeps = 8
            let h = dt / Double(substeps)
            for _ in 0..<substeps { physics(h) }

            updateSaucer(dt)

            // A ball loose on the playfield means the ball is in play; the
            // saucer and multiball can put one there without going via launch.
            if mode == .serve && balls.contains(where: { $0.p.x < 392 || $0.p.y < 600 }) {
                mode = .play
                if ballSave <= 0 { ballSave = level.ballSave }
            }

            // A ball can loop the dome the wrong way and coast back into the
            // shooter lane. Rather than stall, the auto-plunger sends it out.
            if isLive, !plungerCharging, laneBallForIdle() != nil {
                laneIdle += dt
                let limit = mode == .serve ? 12.0 : 3.2
                if laneIdle > limit {
                    autoPlunge()
                    laneIdle = 0
                }
            } else { laneIdle = 0 }

            if ballSave > 0 && mode == .play { ballSave -= dt }
            if tiltMeter > 0 { tiltMeter = max(0, tiltMeter - dt * 0.35) }
        }

        // Visual decay
        for b in bumpers { b.flash = max(0, b.flash - dt * 3) }
        for i in slingFlash.indices { slingFlash[i] = max(0, slingFlash[i] - dt * 4) }
        for l in lanes { l.flash = max(0, l.flash - dt * 2.4) }
        for f in fuel  { f.flash = max(0, f.flash - dt * 2.4) }
        for l in locks { l.flash = max(0, l.flash - dt * 2.4) }
        saucerFlash = max(0, saucerFlash - dt * 1.6)
        shake = max(0, shake - dt * 22)
        flash = max(0, flash - dt * 2.2)
        messageTime = max(0, messageTime - dt)

        for i in pops.indices.reversed() {
            pops[i].life -= dt * 0.9
            pops[i].p.y -= dt * 34
            if pops[i].life <= 0 { pops.remove(at: i) }
        }
        for i in particles.indices.reversed() {
            particles[i].life -= dt * 1.5
            particles[i].p += particles[i].v * dt
            particles[i].v.y += 500 * dt
            particles[i].v.x *= 0.97
            if particles[i].life <= 0 { particles.remove(at: i) }
        }

        // Attract mode keeps the table alive behind the menu
        if mode == .attract {
            if balls.isEmpty || balls[0].p.y > 700 {
                balls = [Ball(Vec2(.random(in: 120...300), 180),
                              Vec2(.random(in: -200...200), 60))]
            }
            if Int(time * 1.4) % 3 == 0 { flipperL.pressed = time.truncatingRemainder(dividingBy: 2) < 0.4 }
            if Int(time * 1.7) % 3 == 1 { flipperR.pressed = time.truncatingRemainder(dividingBy: 2.3) < 0.4 }
        }
    }

    // MARK: - Physics step

    private func physics(_ dt: Double) {
        let g = level.gravity
        let live = isLive

        for b in balls {
            b.v.y += g * dt
            b.v = b.v * 0.99993
            let speed = b.v.length
            if speed > 1500 { b.v = b.v * (1500 / speed) }
            b.p += b.v * dt

            for w in Playfield.walls {
                if let impact = Collide.segment(b, w) {
                    if let k = w.sling, impact > 60 { fireSling(k, b, w) }
                    else if impact > 260 { audio.wallHit(impact) }
                }
            }
            for a in Playfield.arcs { Collide.arc(b, a) }
            Collide.circle(b, Playfield.arcEndCap)
            for p in Playfield.posts { Collide.circle(b, p) }

            if b.p.x > 392 {
                let plate = Segment(a: Vec2(398, plungerY), b: Vec2(438, plungerY),
                                    radius: 5, restitution: 0.25, friction: 0.10)
                Collide.segment(b, plate)
            }

            if Collide.flipper(b, flipperL) { audio.wallHit(600) }
            if Collide.flipper(b, flipperR) { audio.wallHit(600) }

            // Pop bumpers
            for bm in bumpers {
                let d = b.p - bm.p
                if d.length < b.radius + Playfield.bumperRadius {
                    Collide.circle(b, CircleBody(center: bm.p, radius: Playfield.bumperRadius,
                                             restitution: 1.0, kick: Playfield.bumperKick))
                    if bm.flash < 0.35 {
                        bm.flash = 1
                        audio.bumper(); haptics.tap(.light)
                        burst(at: bm.p, count: 10, color: .cyan, speed: 260)
                        shake = max(shake, 2)
                        if live {
                            addScore(500 + rank * 120, at: Vec2(bm.p.x, bm.p.y - 24))
                            bumperHits += 1
                            bump(.bumper)
                        }
                    }
                }
            }

            // F-U-L drop targets
            for t in fuel where !t.down {
                if Collide.circle(b, CircleBody(center: t.p, radius: Playfield.fuelRadius, restitution: 0.5)),
                   t.flash < 0.4 {
                    if live { t.down = true }
                    t.flash = 1
                    audio.dropTarget(); haptics.tap(.light)
                    burst(at: t.p, count: 12, color: .green, speed: 200)
                    addScore(1500, at: Vec2(t.p.x, t.p.y - 20), label: t.letter)
                    if fuel.allSatisfy(\.down) {
                        audio.bank(); shake = max(shake, 6)
                        let gen = generation
                        if live {
                            bonusMultiplier = min(9, bonusMultiplier + 1)
                            addScore(25_000, at: Vec2(334, 496), label: "FUEL BANK!")
                            say("FUEL BANK COMPLETE — bonus \(bonusMultiplier)×", big: true)
                            bump(.fuel)
                            haptics.success()
                        }
                        Task { @MainActor in
                            try? await Task.sleep(for: .milliseconds(1500))
                            guard gen == self.generation else { return }
                            self.fuel.forEach { $0.down = false; $0.flash = 0.9 }
                        }
                    }
                }
            }

            // 1-2-3 lock stand-ups
            for t in locks {
                if Collide.circle(b, CircleBody(center: t.p, radius: Playfield.lockRadius, restitution: 0.65)),
                   t.flash < 0.4 {
                    t.flash = 1
                    audio.target(); haptics.tap(.light)
                    if !t.hit {
                        if live { t.hit = true }
                        burst(at: t.p, count: 10, color: .cyan, speed: 200)
                        addScore(2000, at: Vec2(t.p.x, t.p.y - 20), label: t.letter)
                        if live, locks.allSatisfy(\.hit), !lockLit {
                            lockLit = true
                            say("LOCK IS LIT — shoot the wormhole!", big: true)
                            audio.bank()
                            addScore(8000, at: Playfield.saucerCenter, label: "LOCK LIT")
                        }
                    } else {
                        addScore(400, at: Vec2(t.p.x, t.p.y - 20))
                    }
                    if live { standHits += 1; bump(.stand) }
                }
            }

            // A-C-E rollovers
            for l in lanes {
                let band = l.spec.band
                if b.p.x > band.minX && b.p.x < band.maxX &&
                   b.p.y > band.minY && b.p.y < band.maxY && l.flash < 0.4 {
                    l.flash = 1
                    audio.rollover()
                    if !l.lit {
                        if live { l.lit = true }
                        addScore(1000, at: Vec2(l.spec.center.x, l.spec.center.y - 22), label: l.spec.letter)
                        if lanes.allSatisfy(\.lit) {
                            lanes.forEach { $0.lit = false }
                            if live {
                                aceCompletions += 1
                                addScore(10_000, at: Vec2(208, 175), label: "A-C-E!")
                                bump(.ace)
                                rankUp()
                            }
                        }
                    } else {
                        addScore(250, at: Vec2(l.spec.center.x, l.spec.center.y - 22))
                    }
                }
            }

            // Wormhole
            if live, !saucerBall, saucerCooldown <= 0, b.p.y > 300 {
                let d = b.p - Playfield.saucerCenter
                if d.length < Playfield.saucerRadius - 4 && b.v.length < 850 {
                    enterSaucer(b)
                }
            }

            // Drain
            if b.p.y > Playfield.drainY && b.p.x < Playfield.laneX { b.alive = false }
            if b.p.x > Playfield.laneX && b.p.y > 906 { b.p.y = 906; if b.v.y > 0 { b.v.y = 0 } }
            if b.inLane && b.p.y < 240 { b.inLane = false }

            // Nothing may sit still except on the plunger
            let resting = b.v.length < 42
            let onPlunger = b.p.x > 400 && b.p.y > 780
            if resting && !onPlunger {
                b.stuckTime += dt
                if b.stuckTime > 2.4 {
                    b.v += Vec2(.random(in: -260...260), -240)
                    b.stuckTime = 0
                    if live { shake = max(shake, 4) }
                }
            } else { b.stuckTime = 0 }

            b.trail.append(b.p)
            if b.trail.count > 9 { b.trail.removeFirst() }
        }

        for b in balls where !b.alive { ballDrained(b) }
    }

    private func fireSling(_ k: Int, _ b: Ball, _ w: Segment) {
        guard slingFlash[k] <= 0.55 else { return }   // one kick per contact, not per substep
        slingFlash[k] = 1
        let d = w.b - w.a
        var n = Vec2(-d.y, d.x)
        n = n * (1 / max(n.length, 1e-6))
        if (b.p - w.a).dot(n) < 0 { n = n * -1 }
        b.v += n * 430 + Vec2(.random(in: -40...40), -60)
        audio.slingshot(); haptics.tap(.light)
        addScore(250, at: b.p)
        if isLive { slingHits += 1; bump(.sling) }
        burst(at: b.p, count: 8, color: .yellow, speed: 200)
        shake = max(shake, 2.5)
    }

    // MARK: - Saucer

    private func enterSaucer(_ b: Ball) {
        saucerBall = true
        saucerHold = 1.0
        saucerFlash = 1
        balls.removeAll { $0 === b }
        audio.saucer(); haptics.tap(.heavy)
        saucerHits += 1
        bump(.saucer)
        burst(at: Playfield.saucerCenter, count: 22, color: .purple, speed: 260)

        if lockLit && !multiball {
            locksMade += 1
            lockLit = false
            locks.forEach { $0.hit = false }
            addScore(25_000, at: Vec2(Playfield.saucerCenter.x, Playfield.saucerCenter.y - 30),
                     label: "BALL \(locksMade) LOCKED")
            say("BALL \(locksMade) LOCKED (\(locksMade)/\(level.locksForMultiball))", big: true)
            if locksMade >= level.locksForMultiball {
                saucerHold = 1.6
                saucerStartsMultiball = true
            } else {
                saucerLocksAway = true
            }
        } else {
            let v = 12_000 + min(6, saucerHits) * 3_000     // caps at 30,000
            addScore(v, at: Vec2(Playfield.saucerCenter.x, Playfield.saucerCenter.y - 30), label: "WORMHOLE")
            say("Wormhole!  \(Format.score(v))")
        }
    }

    private func updateSaucer(_ dt: Double) {
        if saucerCooldown > 0 { saucerCooldown -= dt }
        guard saucerHold > 0 else { return }
        saucerHold -= dt
        guard saucerHold <= 0 else { return }

        saucerBall = false
        saucerCooldown = 1.6

        if saucerStartsMultiball {
            saucerStartsMultiball = false
            let b = Ball(Vec2(Playfield.saucerCenter.x, Playfield.saucerCenter.y - 8),
                         Vec2(.random(in: 140...320), -700))
            balls.append(b)
            startMultiball()
            return
        }
        if saucerLocksAway {
            saucerLocksAway = false
            if balls.isEmpty {
                let nb = Ball(Playfield.ballRestInLane)
                balls.append(nb)
                mode = .play
                let gen = generation
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(500))
                    guard gen == self.generation,
                          self.balls.contains(where: { $0 === nb }) else { return }
                    nb.v = Vec2(0, -Playfield.launchSpeed(power: Double.random(in: 0.5...0.9)))
                    self.audio.launch()
                }
                say("Ball locked — new ball served")
            }
            return
        }

        // Kick back UP the playfield toward the bumpers. Kicking down just fed
        // the slingshots, which lobbed the ball straight back in.
        balls.append(Ball(Vec2(Playfield.saucerCenter.x, Playfield.saucerCenter.y - 8),
                          Vec2(.random(in: 120...340), -Double.random(in: 620...780))))
        audio.launch()
    }

    private func startMultiball() {
        multiball = true
        locksMade = 0
        locks.forEach { $0.hit = false }
        lockLit = false
        addScore(50_000, at: Vec2(208, 430), label: "MULTIBALL!")
        say("MULTIBALL!  ALL SCORES DOUBLED", big: true)
        audio.multiball(); haptics.success()
        flash = 1; shake = 14
        burst(at: Playfield.saucerCenter, count: 90, color: .cyan, speed: 420)
        ballSave = max(ballSave, 10)

        let gen = generation
        for i in 0..<2 {
            let b = Ball(Playfield.ballRestInLane)
            balls.append(b)
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(460 + i * 560))
                guard gen == self.generation,
                      self.balls.contains(where: { $0 === b }) else { return }
                b.v = Vec2(.random(in: -12...12),
                           -Playfield.launchSpeed(power: Double.random(in: 0.4...0.9)))
                self.audio.launch()
            }
        }
    }

    private func autoPlunge() {
        guard let b = laneBallForIdle() else { return }
        let power = mode == .serve ? 0.72 : Double.random(in: 0.55...0.95)
        b.v = Vec2(Double.random(in: -10...10), -Playfield.launchSpeed(power: power))
        b.inLane = true
        audio.launch()
        if mode == .serve { mode = .play }
        if ballSave <= 0 { ballSave = level.ballSave }
    }

    private func laneBallForIdle() -> Ball? {
        balls.first { $0.p.x > 400 && $0.p.y > 740 && abs($0.v.y) < 90 }
    }
}
