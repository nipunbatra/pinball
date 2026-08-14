import CoreGraphics
import Foundation

/// Table geometry, in playfield units. The whole game is authored in a fixed
/// 460 × 916 space and scaled to the screen at draw time, so the layout is
/// identical on every device.
///
/// These numbers are a direct port of the web build's validated layout — the
/// lower guides, slingshot placement and bumper offsets in particular are the
/// result of fixing real trap/blocking bugs, so they should not be nudged
/// without re-checking that a ball can still reach every scoring feature.
enum Playfield {
    static let width: Double = 460
    static let height: Double = 916

    static let ballRadius: Double = 9

    /// The dome the plunger lane feeds into. Both arcs share a centre.
    static let domeCenter = Vec2(230, 250)
    static let domeOuterR: Double = 210     // outer wall: spans x 20…440
    static let domeInnerR: Double = 166     // inner guide: spans x 64…396

    /// Inner guide stops here, spilling the ball into the upper-left playfield.
    static let domeInnerEndDeg: Double = 155

    static let drainY: Double = 838         // below this, on the playfield, is lost
    static let laneX: Double = 396          // playfield / shooter-lane divide

    // MARK: - Static bodies

    static let walls: [Segment] = {
        var out: [Segment] = []

        func chain(_ pts: [Vec2], restitution: Double = 0.42,
                   friction: Double = 0.02, sling: Int? = nil) {
            for i in 0..<(pts.count - 1) {
                out.append(Segment(a: pts[i], b: pts[i + 1],
                                   radius: 4, restitution: restitution,
                                   friction: friction, sling: sling))
            }
        }

        // Outer guides. The tails are progressive curves that bend a ball
        // coming down either orbit from vertical to horizontal and hand it to
        // the flipper; they must end PAST the pivot, over the blade, or the
        // corner between guide and hub swallows the ball.
        chain([Vec2(20, 250), Vec2(20, 596), Vec2(30, 630),
               Vec2(52, 652), Vec2(86, 668), Vec2(152, 692)], restitution: 0.26)
        chain([Vec2(396, 250), Vec2(396, 596), Vec2(386, 630),
               Vec2(364, 652), Vec2(330, 668), Vec2(264, 692)], restitution: 0.26)

        // Shooter lane
        chain([Vec2(396, 600), Vec2(396, height)])
        chain([Vec2(440, 250), Vec2(440, height)])

        // A-C-E lane bank: four dividers, three even lanes. The outer two seal
        // against the dome so the lanes have to be shot.
        chain([Vec2(118, 134), Vec2(118, 202)], restitution: 0.3)
        chain([Vec2(178, 120), Vec2(178, 198)], restitution: 0.3)
        chain([Vec2(238, 118), Vec2(238, 196)], restitution: 0.3)
        chain([Vec2(298, 110), Vec2(298, 202)], restitution: 0.3)

        // Slingshots — kept clear of the flipper shot lanes. One overhanging
        // the lane catches outgoing shots on its underside and spikes them down.
        for (i, p) in [slingLeft, slingRight].enumerated() {
            out.append(Segment(a: p[0], b: p[1], radius: 4, restitution: 0.35, friction: 0.02))
            out.append(Segment(a: p[1], b: p[2], radius: 4, restitution: 0.55, friction: 0.02, sling: i))
            out.append(Segment(a: p[2], b: p[0], radius: 4, restitution: 0.35, friction: 0.02))
        }
        return out
    }()

    static let slingLeft  = [Vec2(110, 570), Vec2(98, 636), Vec2(168, 612)]
    static let slingRight = [Vec2(306, 570), Vec2(318, 636), Vec2(248, 612)]

    static let arcs: [Arc] = [
        Arc(center: domeCenter, radius: domeOuterR, from: 0, to: 180,
            thickness: 4, restitution: 0.42, side: .inside),
        Arc(center: domeCenter, radius: domeInnerR, from: 0, to: domeInnerEndDeg,
            thickness: 4, restitution: 0.42, side: .both)
    ]

    /// Rounded cap so the ball can't clip the open end of the inner guide.
    static let arcEndCap = CircleBody(
        center: Vec2(domeCenter.x + domeInnerR * cos(domeInnerEndDeg * .pi / 180),
                     domeCenter.y - domeInnerR * sin(domeInnerEndDeg * .pi / 180)),
        radius: 4, restitution: 0.5)

    static let posts: [CircleBody] = [
        CircleBody(center: Vec2(56, 404), radius: 9, restitution: 0.75),
        CircleBody(center: Vec2(360, 404), radius: 9, restitution: 0.75)
    ]

    /// Offset from the lane corridors — a bumper under a lane mouth makes that
    /// lane unshootable.
    static let bumperPositions = [Vec2(120, 318), Vec2(176, 254), Vec2(300, 330)]
    static let bumperRadius: Double = 19
    static let bumperKick: Double = 640

    // MARK: - Scoring features

    /// Rollovers use a band across the whole lane, not a small disc — a disc
    /// lets a ball ride up the lane edge without ever registering.
    struct LaneSpec { let letter: String; let center: Vec2; let band: CGRect }
    static let laneSpecs = [
        LaneSpec(letter: "A", center: Vec2(148, 168), band: CGRect(x: 124, y: 148, width: 48, height: 40)),
        LaneSpec(letter: "C", center: Vec2(208, 168), band: CGRect(x: 184, y: 148, width: 48, height: 40)),
        LaneSpec(letter: "E", center: Vec2(268, 168), band: CGRect(x: 244, y: 148, width: 48, height: 40))
    ]
    static let laneLensRadius: Double = 15

    static let fuelSpecs = [("F", Vec2(334, 452)), ("U", Vec2(334, 496)), ("L", Vec2(334, 540))]
    static let fuelRadius: Double = 13

    static let lockSpecs = [("1", Vec2(82, 452)), ("2", Vec2(82, 496)), ("3", Vec2(82, 540))]
    static let lockRadius: Double = 12

    static let saucerCenter = Vec2(160, 452)
    static let saucerRadius: Double = 18

    // MARK: - Moving parts

    static let flipperLength: Double = 62
    static let flipperRadius: Double = 8
    static let leftPivot = Vec2(134, 700)
    static let rightPivot = Vec2(282, 700)
    static let leftRestDeg: Double = 30,  leftUpDeg: Double = -32
    static let rightRestDeg: Double = 150, rightUpDeg: Double = 212

    static let plungerRestY: Double = 842
    static let plungerTravel: Double = 40
    static let ballRestInLane = Vec2(418, 826)

    /// The lane climb needs ~1240 u/s. The whole plunger range clears it —
    /// power only decides how hard the ball whips round the dome, and the
    /// skill-shot band. A plunge that can't make the loop strands the ball.
    static func launchSpeed(power: Double) -> Double { 1340 + 165 * min(max(power, 0), 1) }

    static let skillShotRange: ClosedRange<Double> = 0.62...0.80
}

// MARK: - Collision primitives

struct Segment {
    var a: Vec2, b: Vec2
    var radius: Double
    var restitution: Double
    var friction: Double
    var sling: Int? = nil
}

struct CircleBody {
    var center: Vec2
    var radius: Double
    var restitution: Double
    var kick: Double = 0
}

struct Arc {
    enum Side { case inside, outside, both }
    var center: Vec2
    var radius: Double
    var from: Double        // degrees, 0 = +x, measured counter-clockwise on screen
    var to: Double
    var thickness: Double
    var restitution: Double
    var side: Side
}
