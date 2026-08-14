import SwiftUI
import UIKit

/// The printed playfield — everything that never moves. Rendered once into a
/// bitmap and blitted each frame, so the detail costs nothing per frame.
enum PlayfieldArt {

    private static var cache: [Int: UIImage] = [:]

    static func image(scale: CGFloat) -> UIImage {
        let key = Int((scale * 10).rounded())
        if let hit = cache[key] { return hit }
        let img = render(scale: scale)
        if cache.count > 4 { cache.removeAll() }
        cache[key] = img
        return img
    }

    private static func render(scale: CGFloat) -> UIImage {
        let size = CGSize(width: Playfield.width, height: Playfield.height)
        let format = UIGraphicsImageRendererFormat()
        format.scale = max(1, min(scale, 3))
        format.opaque = true
        return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            let c = ctx.cgContext
            let W = Playfield.width, H = Playfield.height

            func rgba(_ r: Double, _ g: Double, _ b: Double, _ a: Double = 1) -> CGColor {
                UIColor(red: r/255, green: g/255, blue: b/255, alpha: a).cgColor
            }
            func linear(_ stops: [(CGColor, CGFloat)], from: CGPoint, to: CGPoint) {
                let cols = stops.map(\.0) as CFArray
                let locs = stops.map(\.1)
                guard let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                         colors: cols, locations: locs) else { return }
                c.drawLinearGradient(g, start: from, end: to, options: [])
            }
            func radial(_ inner: CGColor, _ outer: CGColor, at p: CGPoint, radius: CGFloat) {
                guard let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                         colors: [inner, outer] as CFArray,
                                         locations: [0, 1]) else { return }
                c.drawRadialGradient(g, startCenter: p, startRadius: 0,
                                     endCenter: p, endRadius: radius, options: [])
            }

            // 1. base laminate
            c.saveGState()
            c.clip(to: CGRect(x: 0, y: 0, width: W, height: H))
            linear([(rgba(16, 28, 68), 0), (rgba(10, 19, 48), 0.30),
                    (rgba(11, 17, 48), 0.62), (rgba(4, 6, 15), 1)],
                   from: .zero, to: CGPoint(x: 0, y: H))

            // 2. nebula clouds
            let clouds: [(CGFloat, CGFloat, CGFloat, CGColor)] = [
                (200, 300, 260, rgba(88, 52, 190, 0.30)),
                (330, 170, 190, rgba(24, 110, 190, 0.26)),
                (90,  520, 210, rgba(150, 40, 140, 0.16)),
                (300, 620, 200, rgba(30, 80, 180, 0.16))
            ]
            for (x, y, r, col) in clouds {
                radial(col, col.copy(alpha: 0)!, at: CGPoint(x: x, y: y), radius: r)
            }

            // 3. ringed planet printed behind the bumpers
            c.saveGState()
            c.translateBy(x: 268, y: 232); c.rotate(by: -0.34)
            c.saveGState()
            c.addEllipse(in: CGRect(x: -64, y: -64, width: 128, height: 128)); c.clip()
            radial(rgba(255, 214, 150, 0.5), rgba(30, 16, 40, 0.20),
                   at: CGPoint(x: -22, y: -24), radius: 96)
            c.setStrokeColor(rgba(255, 190, 130, 0.14)); c.setLineWidth(5)
            for i in -3...3 {
                c.strokeEllipse(in: CGRect(x: -64, y: CGFloat(i) * 17 - 6, width: 128, height: 12))
            }
            c.restoreGState()
            c.setStrokeColor(rgba(190, 220, 255, 0.30)); c.setLineWidth(7)
            c.strokeEllipse(in: CGRect(x: -104, y: -26, width: 208, height: 52))
            c.setStrokeColor(rgba(255, 240, 210, 0.20)); c.setLineWidth(2.5)
            c.strokeEllipse(in: CGRect(x: -116, y: -29, width: 232, height: 58))
            c.restoreGState()

            // 4. printed orbit arcs and spokes from the dome centre
            let dc = CGPoint(x: Playfield.domeCenter.x, y: Playfield.domeCenter.y)
            c.setStrokeColor(rgba(110, 170, 255, 0.13)); c.setLineWidth(1.2)
            for i in 1...6 {
                c.addArc(center: dc, radius: CGFloat(46 + i * 27),
                         startAngle: .pi * 1.04, endAngle: .pi * 1.96, clockwise: false)
                c.strokePath()
            }
            c.setStrokeColor(rgba(110, 170, 255, 0.07)); c.setLineWidth(1.2)
            for a in stride(from: 10.0, through: 170.0, by: 20.0) {
                let t = a * .pi / 180
                c.move(to: CGPoint(x: dc.x + cos(t) * 60, y: dc.y - sin(t) * 60))
                c.addLine(to: CGPoint(x: dc.x + cos(t) * 204, y: dc.y - sin(t) * 204))
                c.strokePath()
            }

            // 5. hazard chevrons in the lower playfield
            c.setStrokeColor(rgba(90, 140, 240, 0.14)); c.setLineWidth(3); c.setLineCap(.round)
            for i in 0..<6 {
                let y = CGFloat(646 + i * 26)
                c.move(to: CGPoint(x: 84, y: y))
                c.addLine(to: CGPoint(x: 208, y: y - 26))
                c.addLine(to: CGPoint(x: 332, y: y))
                c.strokePath()
            }

            // 6. printed lane bed under the A-C-E bank
            c.saveGState()
            c.clip(to: CGRect(x: 118, y: 120, width: 180, height: 86))
            linear([(rgba(80, 150, 255, 0.02), 0), (rgba(90, 170, 255, 0.14), 0.55),
                    (rgba(80, 150, 255, 0.02), 1)],
                   from: CGPoint(x: 0, y: 120), to: CGPoint(x: 0, y: 206))
            c.restoreGState()

            // 7. printed target-bank plates
            for (x, col) in [(CGFloat(334), rgba(60, 220, 170, 0.13)),
                             (CGFloat(82),  rgba(70, 180, 255, 0.13))] {
                c.setFillColor(col)
                let r = CGRect(x: x - 24, y: 422, width: 48, height: 148)
                c.addPath(UIBezierPath(roundedRect: r, cornerRadius: 14).cgPath)
                c.fillPath()
            }

            // 8. navigation reticle printed mid-deck
            c.saveGState()
            c.translateBy(x: 208, y: 470)
            c.setStrokeColor(rgba(159, 208, 255, 0.09))
            c.setLineWidth(2); c.strokeEllipse(in: CGRect(x: -88, y: -88, width: 176, height: 176))
            c.setLineWidth(1); c.strokeEllipse(in: CGRect(x: -74, y: -74, width: 148, height: 148))
            c.setLineWidth(4)
            c.addArc(center: .zero, radius: 40, startAngle: -0.5, endAngle: 0.5, clockwise: false); c.strokePath()
            c.addArc(center: .zero, radius: 40, startAngle: .pi - 0.5, endAngle: .pi + 0.5, clockwise: false); c.strokePath()
            c.setLineWidth(1.4)
            for i in 0..<24 {
                let a = Double(i) * .pi / 12
                let r0: CGFloat = i % 6 == 0 ? 70 : 80
                c.move(to: CGPoint(x: cos(a) * r0, y: sin(a) * r0))
                c.addLine(to: CGPoint(x: cos(a) * 88, y: sin(a) * 88))
                c.strokePath()
            }
            c.setLineWidth(1.6)
            c.move(to: CGPoint(x: -58, y: 0)); c.addLine(to: CGPoint(x: 58, y: 0))
            c.move(to: CGPoint(x: 0, y: -58)); c.addLine(to: CGPoint(x: 0, y: 58))
            c.strokePath()
            c.restoreGState()

            // 9. cabinet lamp wash
            radial(rgba(190, 220, 255, 0.13), rgba(0, 0, 0, 0),
                   at: CGPoint(x: 230, y: 300), radius: 560)

            // 10. clear-coat speckle
            for i in 0..<420 {
                c.setFillColor(i % 3 == 0 ? rgba(127, 176, 255, 0.05) : rgba(255, 255, 255, 0.05))
                c.fill(CGRect(x: .random(in: 0...W), y: .random(in: 0...H), width: 1, height: 1))
            }

            // 11. printed starfield (the live twinkle is drawn on top at runtime)
            for _ in 0..<120 {
                let a = Double.random(in: 0.25...0.75)
                c.setFillColor(rgba(220, 235, 255, a))
                let r = CGFloat.random(in: 0.5...1.6)
                c.fill(CGRect(x: .random(in: 24...436), y: .random(in: 28...820),
                              width: r, height: r))
            }
            c.restoreGState()
        }
    }
}
