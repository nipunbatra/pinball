import CoreGraphics
import Foundation

struct Vec2 {
    var x: Double, y: Double
    init(_ x: Double, _ y: Double) { self.x = x; self.y = y }

    static let zero = Vec2(0, 0)
    var length: Double { (x * x + y * y).squareRoot() }
    var cg: CGPoint { CGPoint(x: x, y: y) }

    static func + (a: Vec2, b: Vec2) -> Vec2 { Vec2(a.x + b.x, a.y + b.y) }
    static func - (a: Vec2, b: Vec2) -> Vec2 { Vec2(a.x - b.x, a.y - b.y) }
    static func * (a: Vec2, s: Double) -> Vec2 { Vec2(a.x * s, a.y * s) }
    static func += (a: inout Vec2, b: Vec2) { a = a + b }
    func dot(_ o: Vec2) -> Double { x * o.x + y * o.y }
    /// Rotate 90°, matching the screen's y-down handedness.
    var perp: Vec2 { Vec2(-y, x) }
}

final class Ball {
    var p: Vec2
    var v: Vec2
    let radius = Playfield.ballRadius
    var alive = true
    var inLane: Bool
    var stuckTime: Double = 0
    var trail: [Vec2] = []

    init(_ p: Vec2, _ v: Vec2 = .zero) {
        self.p = p; self.v = v
        self.inLane = p.x > Playfield.laneX
    }
}

final class Flipper {
    let pivot: Vec2
    let length = Playfield.flipperLength
    let radius = Playfield.flipperRadius
    let restAngle: Double
    let upAngle: Double
    var angle: Double
    var omega: Double = 0
    var pressed = false
    var glow: Double = 0

    init(pivot: Vec2, restDeg: Double, upDeg: Double) {
        self.pivot = pivot
        self.restAngle = restDeg * .pi / 180
        self.upAngle = upDeg * .pi / 180
        self.angle = self.restAngle
    }

    var tip: Vec2 { pivot + Vec2(cos(angle), sin(angle)) * length }

    func step(_ dt: Double, tilted: Bool) {
        let target = (pressed && !tilted) ? upAngle : restAngle
        let speed = pressed ? 24.0 : 15.0        // snaps up fast, falls back slower
        let prev = angle
        let diff = target - angle
        angle += min(max(diff, -speed * dt), speed * dt)
        omega = dt > 0 ? (angle - prev) / dt : 0
        glow = max(0, glow - dt * 3.2)
    }
}

/// Per-substep tangential retention for a *resting* contact.
///
/// Friction is only charged on a real impact. Charging it on every resting
/// contact costs the ball its tangential velocity 480× a second and welds it
/// to any slope — which is exactly how the ball used to park on the guides.
private let rollRetention = 0.9999
private let impactThreshold = -30.0

enum Collide {
    /// Resolves the ball against a segment. Returns the impact speed if a real
    /// (non-resting) hit occurred, so callers can trigger sound and scoring.
    @discardableResult
    static func segment(_ ball: Ball, _ w: Segment) -> Double? {
        let d = w.b - w.a
        let len2 = d.dot(d)
        var t = len2 > 0 ? (ball.p - w.a).dot(d) / len2 : 0
        t = min(max(t, 0), 1)
        let closest = w.a + d * t
        var n = ball.p - closest
        var dist = n.length
        let rad = ball.radius + w.radius
        guard dist < rad else { return nil }
        if dist < 1e-6 { n = Vec2(-d.y, d.x); dist = max(n.length, 1e-6) }
        n = n * (1 / dist)
        ball.p += n * (rad - dist)

        let vn = ball.v.dot(n)
        guard vn < 0 else { return nil }
        let speed = ball.v.length
        let tangent = ball.v - n * vn
        let f = vn < impactThreshold ? 1 - w.friction : rollRetention
        ball.v = tangent * f - n * (vn * w.restitution)
        return speed
    }

    @discardableResult
    static func circle(_ ball: Ball, _ c: CircleBody) -> Bool {
        var n = ball.p - c.center
        var dist = n.length
        let rad = ball.radius + c.radius
        guard dist < rad else { return false }
        if dist < 1e-6 { n = Vec2(0, -1); dist = 1 }
        n = n * (1 / dist)
        ball.p = c.center + n * rad

        let vn = ball.v.dot(n)
        if vn < 0 {
            let tangent = ball.v - n * vn
            ball.v = tangent * 0.96 - n * (vn * c.restitution)
        }
        if c.kick > 0 { ball.v += n * c.kick }
        return true
    }

    static func arc(_ ball: Ball, _ a: Arc) {
        let d = ball.p - a.center
        let dist = max(d.length, 1e-6)
        var theta = atan2(-d.y, d.x) * 180 / .pi
        if theta < 0 { theta += 360 }
        guard theta >= a.from, theta <= a.to else { return }

        let inside = dist < a.radius
        if inside && a.side == .outside { return }
        if !inside && a.side == .inside { return }

        let rad = a.thickness + ball.radius
        var n: Vec2
        var penetration: Double
        if inside {
            guard dist > a.radius - rad else { return }
            n = d * (-1 / dist)
            penetration = dist - (a.radius - rad)
        } else {
            guard dist < a.radius + rad else { return }
            n = d * (1 / dist)
            penetration = (a.radius + rad) - dist
        }
        ball.p += n * penetration

        let vn = ball.v.dot(n)
        guard vn < 0 else { return }
        let tangent = ball.v - n * vn
        let f = vn < impactThreshold ? 0.99 : rollRetention
        ball.v = tangent * f - n * (vn * a.restitution)
    }

    /// Flipper is a rotating capsule. The surface velocity at the contact point
    /// is what actually launches the ball, so where and when you catch it on
    /// the blade changes the shot.
    @discardableResult
    static func flipper(_ ball: Ball, _ f: Flipper) -> Bool {
        let end = f.tip
        let d = end - f.pivot
        let len2 = d.dot(d)
        var t = (ball.p - f.pivot).dot(d) / len2
        t = min(max(t, 0), 1)
        let closest = f.pivot + d * t
        var n = ball.p - closest
        var dist = n.length
        let rad = ball.radius + f.radius
        guard dist < rad else { return false }
        if dist < 1e-6 { n = Vec2(0, -1); dist = 1 }
        n = n * (1 / dist)
        ball.p += n * (rad - dist)

        let r = closest - f.pivot
        let surface = r.perp * f.omega
        let rel = ball.v - surface
        let vn = rel.dot(n)
        guard vn < 0 else { return false }

        let tangent = rel - n * vn
        let e = 0.36 + min(0.42, abs(f.omega) * 0.02)
        let ft = vn < impactThreshold ? 0.86 : rollRetention   // let a resting ball roll to the tip
        ball.v = surface + tangent * ft - n * (vn * e)
        if abs(f.omega) > 6 { f.glow = 1; return true }
        return false
    }
}
