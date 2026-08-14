import SwiftUI

/// Draws the live table. Everything is authored in playfield units and scaled
/// by a single transform, so the layout is identical on every screen size.
struct PlayfieldView: View {
    let engine: GameEngine

    var body: some View {
        Canvas(opaque: true, rendersAsynchronously: false) { ctx, size in
            // Ball/flipper positions live in plain classes, so mutating them
            // doesn't notify Observation. Reading the frame counter here is what
            // registers the dependency that drives the redraw.
            _ = engine.frame

            let scale = min(size.width / Playfield.width, size.height / Playfield.height)
            let ox = (size.width - Playfield.width * scale) / 2
            let oy = (size.height - Playfield.height * scale) / 2

            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(white: 0.02)))

            ctx.translateBy(x: ox, y: oy)
            ctx.scaleBy(x: scale, y: scale)

            if engine.shake > 0.1 {
                ctx.translateBy(x: .random(in: -engine.shake...engine.shake) * 0.4,
                                y: .random(in: -engine.shake...engine.shake) * 0.4)
            }

            draw(&ctx, scale: scale)
        }
    }

    private func draw(_ ctx: inout GraphicsContext, scale: CGFloat) {
        let art = PlayfieldArt.image(scale: scale * UIScreen.main.scale)
        ctx.draw(Image(uiImage: art),
                 in: CGRect(x: 0, y: 0, width: Playfield.width, height: Playfield.height))

        drawInserts(&ctx)
        drawShooterLane(&ctx)
        drawLanes(&ctx)
        drawTargets(&ctx)
        drawSaucer(&ctx)
        drawSlingshots(&ctx)
        drawWalls(&ctx)
        drawBumpers(&ctx)
        drawFlippers(&ctx)
        drawParticles(&ctx)
        drawBalls(&ctx)
        drawApron(&ctx)
        drawPops(&ctx)
        drawGlass(&ctx)
    }

    // MARK: - Helpers

    private func circlePath(_ c: Vec2, _ r: Double) -> Path {
        Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
    }
    private func roundRect(_ c: Vec2, _ w: Double, _ h: Double, _ r: Double) -> Path {
        Path(roundedRect: CGRect(x: c.x - w / 2, y: c.y - h / 2, width: w, height: h),
             cornerRadius: r)
    }
    private func label(_ ctx: inout GraphicsContext, _ s: String, _ p: Vec2,
                       size: CGFloat, color: Color, weight: Font.Weight = .bold,
                       tracking: CGFloat = 0) {
        ctx.draw(Text(s).font(.system(size: size, weight: weight, design: .rounded))
                    .tracking(tracking).foregroundColor(color),
                 at: p.cg, anchor: .center)
    }

    // MARK: - Layers

    /// Lamp inserts glowing under the hardware.
    private func drawInserts(_ ctx: inout GraphicsContext) {
        func insert(_ p: Vec2, _ r: Double, _ color: Color, on: Bool, pulse: Bool = false) {
            let a = on ? (pulse ? 0.55 + 0.45 * sin(engine.time * 5) : 1.0) : 0.16
            ctx.fill(circlePath(p, r),
                     with: .radialGradient(Gradient(colors: [color.opacity(a * 0.55),
                                                             color.opacity(0)]),
                                           center: p.cg, startRadius: 0, endRadius: r))
        }
        for l in engine.lanes {
            insert(Vec2(l.spec.center.x, l.spec.center.y + 30), 20, .orange, on: l.lit)
        }
        insert(Vec2(Playfield.saucerCenter.x, Playfield.saucerCenter.y + 42), 26,
               .cyan, on: engine.lockLit, pulse: true)
        for b in engine.bumpers { insert(Vec2(b.p.x, b.p.y), 30, .blue, on: true) }
        if engine.multiball { insert(Vec2(208, 560), 60, .cyan, on: true, pulse: true) }
    }

    private func drawShooterLane(_ ctx: inout GraphicsContext) {
        let lane = CGRect(x: 396, y: 250, width: 44, height: Playfield.height - 250)
        ctx.fill(Path(lane), with: .linearGradient(
            Gradient(colors: [Color(red: 0.15, green: 0.22, blue: 0.45).opacity(0.9),
                              Color(red: 0.04, green: 0.06, blue: 0.14).opacity(0.95)]),
            startPoint: CGPoint(x: 396, y: 0), endPoint: CGPoint(x: 440, y: 0)))

        // power meter
        let mx = 402.0, my = 556.0, mw = 9.0, mh = 244.0
        ctx.fill(Path(roundedRect: CGRect(x: mx, y: my, width: mw, height: mh), cornerRadius: 5),
                 with: .color(Color(red: 0.02, green: 0.03, blue: 0.07).opacity(0.9)))
        ctx.stroke(Path(roundedRect: CGRect(x: mx, y: my, width: mw, height: mh), cornerRadius: 5),
                   with: .color(Color.blue.opacity(0.45)), lineWidth: 1)
        // skill-shot band
        ctx.fill(Path(CGRect(x: mx, y: my + mh * 0.20, width: mw, height: mh * 0.18)),
                 with: .color(Color.yellow.opacity(0.34)))
        if engine.plungerPower > 0 {
            let h = mh * engine.plungerPower
            ctx.fill(Path(CGRect(x: mx + 1, y: my + mh - h, width: mw - 2, height: h)),
                     with: .linearGradient(
                        Gradient(colors: [.red, .yellow, .green]),
                        startPoint: CGPoint(x: 0, y: my), endPoint: CGPoint(x: 0, y: my + mh)))
        }

        // shooter rod + knob
        var rod = Path()
        rod.move(to: CGPoint(x: 418, y: engine.plungerY + 8))
        rod.addLine(to: CGPoint(x: 418, y: Playfield.height))
        ctx.stroke(rod, with: .color(Color(white: 0.55)), style: StrokeStyle(lineWidth: 7, lineCap: .round))
        ctx.fill(Path(roundedRect: CGRect(x: 400, y: engine.plungerY - 5, width: 36, height: 13),
                      cornerRadius: 6),
                 with: .linearGradient(Gradient(colors: [Color(white: 0.42), Color(white: 0.92),
                                                          Color(white: 0.66), Color(white: 0.32)]),
                                       startPoint: CGPoint(x: 400, y: 0), endPoint: CGPoint(x: 436, y: 0)))

        if engine.laneIdle > 0.8 && !engine.plungerCharging &&
            (engine.mode == .serve || engine.mode == .play) {
            let a = 0.4 + 0.5 * sin(engine.time * 6)
            ctx.drawLayer { l in
                l.translateBy(x: 420, y: 700)
                l.rotate(by: .radians(-.pi / 2))
                l.draw(Text("HOLD & RELEASE")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .tracking(2).foregroundColor(.green.opacity(a)),
                       at: .zero, anchor: .center)
            }
        }
    }

    private func drawLanes(_ ctx: inout GraphicsContext) {
        for l in engine.lanes {
            let p = l.spec.center, r = Playfield.laneLensRadius
            ctx.fill(circlePath(Vec2(p.x + 1, p.y + 3), r), with: .color(.black.opacity(0.55)))
            let colors: [Color] = l.lit
                ? [Color(red: 1, green: 0.98, blue: 0.91), Color(red: 1, green: 0.82, blue: 0.29),
                   Color(red: 0.69, green: 0.42, blue: 0)]
                : [Color(red: 0.29, green: 0.37, blue: 0.55), Color(red: 0.17, green: 0.23, blue: 0.37),
                   Color(red: 0.08, green: 0.12, blue: 0.22)]
            ctx.fill(circlePath(p, r), with: .radialGradient(
                Gradient(colors: colors),
                center: CGPoint(x: p.x - 4, y: p.y - 5), startRadius: 1, endRadius: r))
            if l.lit || l.flash > 0 {
                ctx.fill(circlePath(p, r * 0.95),
                         with: .color((l.lit ? Color.orange : Color.cyan)
                            .opacity(0.35 + 0.4 * l.flash)))
            }
            ctx.stroke(circlePath(p, r),
                       with: .color(l.lit ? .white.opacity(0.95) : .blue.opacity(0.5)),
                       lineWidth: 1.6)
            label(&ctx, l.spec.letter, p, size: 14,
                  color: l.lit ? Color(red: 0.29, green: 0.17, blue: 0) : Color(white: 0.72))
        }
        label(&ctx, "ADVANCE RANK", Vec2(208, 226), size: 9,
              color: .blue.opacity(0.65), tracking: 2)
    }

    private func drawTargets(_ ctx: inout GraphicsContext) {
        // F-U-L drop targets
        for t in engine.fuel {
            let r = Playfield.fuelRadius
            if t.down {
                ctx.fill(roundRect(Vec2(t.p.x, t.p.y + 8), r * 2, 6, 3),
                         with: .color(Color(red: 0.12, green: 0.35, blue: 0.26).opacity(0.7)))
                continue
            }
            ctx.fill(roundRect(Vec2(t.p.x + 1, t.p.y + 4), r * 2, r * 2 - 2, 4),
                     with: .color(.black.opacity(0.55)))
            ctx.fill(roundRect(t.p, r * 2, r * 2 - 2, 4), with: .linearGradient(
                Gradient(colors: [Color(red: 0.92, green: 0.99, blue: 1),
                                  Color(red: 0.44, green: 0.82, blue: 0.95),
                                  Color(red: 0.11, green: 0.42, blue: 0.61)]),
                startPoint: CGPoint(x: 0, y: t.p.y - r), endPoint: CGPoint(x: 0, y: t.p.y + r)))
            if t.flash > 0 {
                ctx.fill(roundRect(t.p, r * 2, r * 2 - 2, 4),
                         with: .color(.green.opacity(0.5 * t.flash)))
            }
            label(&ctx, t.letter, t.p, size: 15, color: Color(red: 0.02, green: 0.19, blue: 0.25))
        }
        // 1-2-3 stand-ups
        for t in engine.locks {
            let r = Playfield.lockRadius
            ctx.fill(roundRect(Vec2(t.p.x + 1, t.p.y + 4), r * 2, r * 2, 4),
                     with: .color(.black.opacity(0.55)))
            let colors: [Color] = t.hit
                ? [Color(red: 0.89, green: 0.97, blue: 1), Color(red: 0.30, green: 0.76, blue: 1),
                   Color(red: 0.06, green: 0.36, blue: 0.62)]
                : [Color(red: 0.58, green: 0.63, blue: 0.74), Color(red: 0.35, green: 0.39, blue: 0.52),
                   Color(red: 0.16, green: 0.19, blue: 0.29)]
            ctx.fill(roundRect(t.p, r * 2, r * 2, 4), with: .linearGradient(
                Gradient(colors: colors),
                startPoint: CGPoint(x: 0, y: t.p.y - r), endPoint: CGPoint(x: 0, y: t.p.y + r)))
            if t.flash > 0 {
                ctx.fill(roundRect(t.p, r * 2, r * 2, 4), with: .color(.cyan.opacity(0.5 * t.flash)))
            }
            label(&ctx, t.letter, t.p, size: 14,
                  color: t.hit ? Color(red: 0, green: 0.15, blue: 0.22) : Color(white: 0.78))
        }
    }

    private func drawSaucer(_ ctx: inout GraphicsContext) {
        let s = Playfield.saucerCenter, r = Playfield.saucerRadius
        let lit = engine.lockLit
        ctx.fill(circlePath(Vec2(s.x, s.y + 3), r + 3), with: .color(.black.opacity(0.75)))
        ctx.fill(circlePath(s, r), with: .radialGradient(
            Gradient(colors: [.black,
                              lit ? Color(red: 0.08, green: 0.43, blue: 0.75)
                                  : Color(red: 0.29, green: 0.10, blue: 0.59),
                              lit ? Color(red: 0.39, green: 0.83, blue: 1)
                                  : Color(red: 0.63, green: 0.36, blue: 1)]),
            center: s.cg, startRadius: 1, endRadius: r))

        // swirl
        let swirlColor = lit ? Color.white.opacity(0.9) : Color(red: 0.87, green: 0.73, blue: 1).opacity(0.75)
        for k in 0..<3 {
            var path = Path()
            for i in 0...30 {
                let a = Double(i) / 30 * 2 * .pi + engine.time * 2.3 + Double(k) * 2.09
                let rad = r * (0.16 + 0.76 * Double(i) / 30)
                let pt = CGPoint(x: s.x + cos(a) * rad, y: s.y + sin(a) * rad)
                if i == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
            }
            ctx.stroke(path, with: .color(swirlColor), lineWidth: 1.7)
        }
        ctx.stroke(circlePath(s, r + 1.5), with: .color(.white.opacity(0.7)), lineWidth: 2)
        label(&ctx, lit ? "LOCK IS LIT" : "WORMHOLE", Vec2(s.x, s.y + r + 15), size: 9,
              color: lit ? .cyan : Color(red: 0.81, green: 0.66, blue: 1).opacity(0.85), tracking: 2)

        if engine.saucerBall {
            drawBall(&ctx, at: s, radius: 9 * max(0.3, min(engine.saucerHold, 1)), trail: [])
        }
    }

    private func drawSlingshots(_ ctx: inout GraphicsContext) {
        for (i, pts) in [Playfield.slingLeft, Playfield.slingRight].enumerated() {
            var body = Path()
            body.move(to: pts[0].cg); body.addLine(to: pts[1].cg)
            body.addLine(to: pts[2].cg); body.closeSubpath()
            ctx.fill(body.offsetBy(dx: 1, dy: 4), with: .color(.black.opacity(0.5)))
            ctx.fill(body, with: .linearGradient(
                Gradient(colors: [Color(red: 0.56, green: 0.66, blue: 0.86),
                                  Color(red: 0.30, green: 0.38, blue: 0.60),
                                  Color(red: 0.14, green: 0.18, blue: 0.34)]),
                startPoint: pts[0].cg, endPoint: pts[2].cg))
            ctx.stroke(body, with: .color(.white.opacity(0.4)), lineWidth: 1.6)

            var face = Path()
            face.move(to: pts[1].cg); face.addLine(to: pts[2].cg)
            let f = engine.slingFlash[i]
            ctx.stroke(face, with: .color(Color(red: 0.48, green: 0.12, blue: 0.09)),
                       style: StrokeStyle(lineWidth: 7, lineCap: .round))
            ctx.stroke(face, with: .color(f > 0.05 ? Color(red: 1, green: 0.95, blue: 0.69)
                                                   : Color(red: 0.89, green: 0.33, blue: 0.29)),
                       style: StrokeStyle(lineWidth: 5, lineCap: .round))
        }
    }

    private func drawWalls(_ ctx: inout GraphicsContext) {
        var path = Path()
        for w in Playfield.walls {
            path.move(to: w.a.cg); path.addLine(to: w.b.cg)
        }
        for a in Playfield.arcs {
            // Detach from the previous subpath first — addArc draws a line from
            // the current point to the arc's start otherwise.
            let start = CGPoint(x: a.center.x + a.radius * cos(-a.to * .pi / 180),
                                y: a.center.y + a.radius * sin(-a.to * .pi / 180))
            path.move(to: start)
            path.addArc(center: a.center.cg, radius: a.radius,
                        startAngle: .degrees(-a.to), endAngle: .degrees(-a.from), clockwise: false)
        }
        let round = StrokeStyle(lineWidth: 0, lineCap: .round, lineJoin: .round)
        // cast shadow, then steel body, then a specular offset up-left
        ctx.stroke(path.offsetBy(dx: 0, dy: 3.5), with: .color(.black.opacity(0.55)),
                   style: round.width(11))
        ctx.stroke(path, with: .color(.blue.opacity(0.20)), style: round.width(13))
        ctx.stroke(path, with: .color(Color(red: 0.22, green: 0.27, blue: 0.37)), style: round.width(9))
        ctx.stroke(path, with: .color(Color(red: 0.56, green: 0.64, blue: 0.78)), style: round.width(6))
        ctx.stroke(path.offsetBy(dx: -0.8, dy: -1.6), with: .color(Color(white: 0.96)),
                   style: round.width(2.2))

        for p in Playfield.posts {
            ctx.fill(circlePath(Vec2(p.center.x + 1, p.center.y + 3), p.radius),
                     with: .color(.black.opacity(0.6)))
            ctx.fill(circlePath(p.center, p.radius), with: .radialGradient(
                Gradient(colors: [Color(red: 1, green: 0.61, blue: 0.53),
                                  Color(red: 0.89, green: 0.33, blue: 0.29),
                                  Color(red: 0.56, green: 0.13, blue: 0.09)]),
                center: CGPoint(x: p.center.x - p.radius * 0.35, y: p.center.y - p.radius * 0.4),
                startRadius: 1, endRadius: p.radius))
        }
    }

    private func drawBumpers(_ ctx: inout GraphicsContext) {
        for b in engine.bumpers {
            let r = Playfield.bumperRadius, f = b.flash
            ctx.fill(circlePath(Vec2(b.p.x, b.p.y + 5), r + 5), with: .color(.black.opacity(0.65)))
            ctx.fill(circlePath(b.p, r + 5), with: .radialGradient(
                Gradient(colors: [.white,
                                  f > 0.1 ? Color(red: 1, green: 0.94, blue: 0.71)
                                          : Color(red: 0.84, green: 0.93, blue: 1),
                                  Color(red: 0.25, green: 0.59, blue: 0.89),
                                  Color(red: 0.04, green: 0.11, blue: 0.23)]),
                center: CGPoint(x: b.p.x - 6, y: b.p.y - 7), startRadius: 2, endRadius: r + 5))
            ctx.stroke(circlePath(b.p, r + 5),
                       with: .color(f > 0.1 ? .white : .white.opacity(0.85)),
                       lineWidth: 2.4 + f * 2.2)
            ctx.fill(circlePath(b.p, r * 0.66), with: .radialGradient(
                Gradient(colors: [.white, Color(red: 1, green: 0.84, blue: 0.39),
                                  Color(red: 0.88, green: 0.49, blue: 0.06),
                                  Color(red: 0.54, green: 0.24, blue: 0)]),
                center: CGPoint(x: b.p.x - 5, y: b.p.y - 6), startRadius: 1, endRadius: r * 0.66))
            if f > 0.05 {
                ctx.stroke(circlePath(b.p, r + 7 + (1 - f) * 20),
                           with: .color(.white.opacity(f)), lineWidth: 3)
            }
        }
    }

    private func drawFlippers(_ ctx: inout GraphicsContext) {
        for f in [engine.flipperL, engine.flipperR] {
            var path = Path()
            path.move(to: f.pivot.cg); path.addLine(to: f.tip.cg)
            let cap = StrokeStyle(lineWidth: 0, lineCap: .round)
            ctx.stroke(path.offsetBy(dx: 0, dy: 5), with: .color(.black.opacity(0.55)),
                       style: cap.width(f.radius * 2))
            ctx.stroke(path, with: .color(Color(red: 0.05, green: 0.08, blue: 0.16)),
                       style: cap.width((f.radius + 2.5) * 2))
            ctx.stroke(path, with: .linearGradient(
                Gradient(colors: [f.glow > 0.1 ? Color(red: 1, green: 0.95, blue: 0.77) : .white,
                                  Color(red: 0.66, green: 0.75, blue: 0.93),
                                  Color(red: 0.26, green: 0.35, blue: 0.56)]),
                startPoint: CGPoint(x: f.pivot.x, y: f.pivot.y - 9),
                endPoint: CGPoint(x: f.tip.x, y: f.tip.y + 9)),
                style: cap.width(f.radius * 2))
            ctx.stroke(path.offsetBy(dx: 0, dy: -3.4), with: .color(.white.opacity(0.8)),
                       style: cap.width(2.6))
            ctx.fill(circlePath(f.pivot, 4.5), with: .radialGradient(
                Gradient(colors: [Color(white: 0.92), Color(red: 0.17, green: 0.23, blue: 0.37)]),
                center: CGPoint(x: f.pivot.x - 2, y: f.pivot.y - 2), startRadius: 0.5, endRadius: 5))
        }
    }

    private func drawBall(_ ctx: inout GraphicsContext, at p: Vec2, radius r: Double, trail: [Vec2]) {
        for (i, t) in trail.enumerated() {
            let a = Double(i) / Double(max(trail.count, 1)) * 0.22
            ctx.fill(circlePath(t, r * (0.3 + 0.6 * Double(i) / Double(max(trail.count, 1)))),
                     with: .color(Color(red: 0.56, green: 0.78, blue: 1).opacity(a)))
        }
        ctx.fill(Path(ellipseIn: CGRect(x: p.x - r * 1.02 + 2.5, y: p.y - r * 0.72 + 5,
                                        width: r * 2.04, height: r * 1.44)),
                 with: .color(.black.opacity(0.5)))
        ctx.fill(circlePath(p, r), with: .radialGradient(
            Gradient(colors: [.white, Color(red: 0.92, green: 0.95, blue: 0.99),
                              Color(red: 0.66, green: 0.73, blue: 0.83),
                              Color(red: 0.40, green: 0.46, blue: 0.60),
                              Color(red: 0.09, green: 0.12, blue: 0.20)]),
            center: CGPoint(x: p.x - r * 0.40, y: p.y - r * 0.46),
            startRadius: r * 0.06, endRadius: r * 1.14))
        ctx.fill(Path(ellipseIn: CGRect(x: p.x - r * 0.59, y: p.y - r * 0.60,
                                        width: r * 0.46, height: r * 0.32)),
                 with: .color(.white.opacity(0.95)))
    }

    private func drawBalls(_ ctx: inout GraphicsContext) {
        for b in engine.balls { drawBall(&ctx, at: b.p, radius: b.radius, trail: b.trail) }
    }

    private func drawParticles(_ ctx: inout GraphicsContext) {
        for p in engine.particles {
            ctx.fill(Path(CGRect(x: p.p.x - p.size / 2, y: p.p.y - p.size / 2,
                                 width: p.size, height: p.size)),
                     with: .color(p.color.opacity(max(0, min(p.life, 1)))))
        }
    }

    private func drawPops(_ ctx: inout GraphicsContext) {
        for pop in engine.pops {
            let a = max(0, min(pop.life, 1))
            ctx.draw(Text(pop.text)
                        .font(.system(size: pop.text.count > 8 ? 14 : 18,
                                      weight: .heavy, design: .rounded))
                        .foregroundColor((pop.gold ? Color.yellow : Color.white).opacity(a)),
                     at: pop.p.cg, anchor: .center)
        }
    }

    private func drawApron(_ ctx: inout GraphicsContext) {
        let top = 836.0
        ctx.fill(Path(CGRect(x: 0, y: top, width: 396, height: Playfield.height - top)),
                 with: .linearGradient(
                    Gradient(colors: [Color(red: 0.20, green: 0.24, blue: 0.37),
                                      Color(red: 0.11, green: 0.15, blue: 0.25),
                                      Color(red: 0.03, green: 0.04, blue: 0.09)]),
                    startPoint: CGPoint(x: 0, y: 830), endPoint: CGPoint(x: 0, y: Playfield.height)))
        var mouth = Path()
        mouth.move(to: CGPoint(x: 138, y: top)); mouth.addLine(to: CGPoint(x: 172, y: 798))
        mouth.addLine(to: CGPoint(x: 244, y: 798)); mouth.addLine(to: CGPoint(x: 278, y: top))
        mouth.closeSubpath()
        ctx.fill(mouth, with: .color(Color(red: 0.04, green: 0.05, blue: 0.11)))
        ctx.stroke(mouth, with: .color(.white.opacity(0.45)), lineWidth: 2.4)
        ctx.stroke(Path { p in
            p.move(to: CGPoint(x: 0, y: top)); p.addLine(to: CGPoint(x: 396, y: top))
        }, with: .color(.white.opacity(0.6)), lineWidth: 1.6)

        ctx.draw(Text("SCORE").font(.system(size: 9, weight: .bold, design: .rounded))
                    .tracking(2).foregroundColor(.blue.opacity(0.85)),
                 at: CGPoint(x: 14, y: 856), anchor: .leading)
        ctx.draw(Text(Format.score(engine.score))
                    .font(.system(size: 24, weight: .bold, design: .monospaced))
                    .foregroundColor(Color(red: 1, green: 0.79, blue: 0.29)),
                 at: CGPoint(x: 14, y: 884), anchor: .leading)
        ctx.draw(Text("BALL \(engine.ball) OF \(engine.ballsTotal)")
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .tracking(2).foregroundColor(.blue.opacity(0.85)),
                 at: CGPoint(x: 382, y: 856), anchor: .trailing)
        ctx.draw(Text(engine.multiball ? "MULTIBALL" : Ranks.name(engine.rank).uppercased())
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundColor(engine.multiball ? .cyan : .green),
                 at: CGPoint(x: 382, y: 880), anchor: .trailing)

        if engine.tilted {
            ctx.draw(Text("TILT").font(.system(size: 19, weight: .heavy, design: .rounded))
                        .tracking(6).foregroundColor(.red),
                     at: CGPoint(x: 250, y: 908), anchor: .center)
        } else if engine.ballSave > 0 && engine.mode == .play {
            let a = 0.45 + 0.55 * abs(sin(engine.time * 7))
            ctx.draw(Text("BALL SAVE  \(Int(ceil(engine.ballSave)))s")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundColor(.green.opacity(a)),
                     at: CGPoint(x: 250, y: 908), anchor: .center)
        }
    }

    private func drawGlass(_ ctx: inout GraphicsContext) {
        let full = CGRect(x: 0, y: 0, width: Playfield.width, height: Playfield.height)
        if engine.flash > 0.01 {
            ctx.fill(Path(full), with: .color(.white.opacity(engine.flash * 0.26)))
        }
        ctx.fill(Path(full), with: .radialGradient(
            Gradient(colors: [.clear, .black.opacity(0.62)]),
            center: CGPoint(x: Playfield.width / 2, y: Playfield.height * 0.45),
            startRadius: 110, endRadius: Playfield.height * 0.78))

        if engine.messageTime > 0 && !engine.message.isEmpty &&
            (engine.mode == .play || engine.mode == .serve || engine.mode == .drained) {
            let a = max(0, min(engine.messageTime * 1.4, 1))
            let box = CGRect(x: 34, y: 376, width: Playfield.width - 108, height: 32)
            ctx.fill(Path(roundedRect: box, cornerRadius: 9),
                     with: .color(Color(red: 0.03, green: 0.05, blue: 0.12).opacity(0.92 * a)))
            ctx.stroke(Path(roundedRect: box, cornerRadius: 9),
                       with: .color(.blue.opacity(0.8 * a)), lineWidth: 1.4)
            ctx.draw(Text(engine.message)
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundColor(Color(red: 1, green: 0.85, blue: 0.44).opacity(a)),
                     at: CGPoint(x: box.midX, y: box.midY), anchor: .center)
        }
    }
}

private extension StrokeStyle {
    func width(_ w: CGFloat) -> StrokeStyle {
        StrokeStyle(lineWidth: w, lineCap: lineCap, lineJoin: lineJoin)
    }
}
