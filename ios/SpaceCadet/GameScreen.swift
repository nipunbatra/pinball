import CoreMotion
import SwiftUI

/// The table plus its controls.
///
/// Touch model: the bottom-left and bottom-right thirds are the flippers, the
/// bottom-right corner strip is the plunger (hold to charge, release to fire),
/// and shaking the phone nudges. Flipper zones are deliberately large — on a
/// phone you are aiming with your thumbs, not a mouse.
struct GameScreen: View {
    let engine: GameEngine
    let exit: () -> Void

    @State private var leftTouch = false
    @State private var rightTouch = false
    @State private var plungerTouch = false
    @State private var motion = MotionNudger()

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height

            ZStack {
                VStack(spacing: 0) {
                    StatusBar(engine: engine, exit: exit)
                    PlayfieldView(engine: engine)
                        .aspectRatio(Playfield.width / Playfield.height, contentMode: .fit)
                        .frame(maxWidth: .infinity)
                    Spacer(minLength: 0)
                }

                // Control overlay — invisible, sits above the table.
                HStack(spacing: 0) {
                    touchZone(active: $leftTouch) { engine.setFlipper(left: true, pressed: $0) }
                    touchZone(active: $rightTouch) { engine.setFlipper(left: false, pressed: $0) }
                }
                .frame(height: h * 0.55)
                .frame(maxHeight: .infinity, alignment: .bottom)

                // Plunger strip, bottom-right
                plungerZone
                    .frame(width: w * 0.26, height: h * 0.20)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)

                overlays
            }
            .onAppear { motion.start { engine.nudge($0) } }
            .onDisappear { motion.stop() }
        }
        .ignoresSafeArea(edges: .bottom)
    }

    private func touchZone(active: Binding<Bool>, set: @escaping (Bool) -> Void) -> some View {
        Color.clear
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { _ in if !active.wrappedValue { active.wrappedValue = true; set(true) } }
                .onEnded { _ in active.wrappedValue = false; set(false) })
    }

    private var plungerZone: some View {
        ZStack(alignment: .bottomTrailing) {
            Color.clear.contentShape(Rectangle())
            if engine.mode == .serve && !engine.plungerCharging {
                Text("HOLD\nTO LAUNCH")
                    .multilineTextAlignment(.center)
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .tracking(1.4)
                    .foregroundStyle(Color.green.opacity(0.55 + 0.35 * sin(engine.time * 5)))
                    .padding(10)
            }
        }
        .gesture(DragGesture(minimumDistance: 0)
            .onChanged { _ in if !plungerTouch { plungerTouch = true; engine.beginPlunge() } }
            .onEnded { _ in plungerTouch = false; engine.releasePlunge() })
    }

    // MARK: - Overlays

    @ViewBuilder
    private var overlays: some View {
        switch engine.mode {
        case .paused:
            ModalCard(title: "PAUSED") {
                PanelButton(title: "RESUME", kind: .primary) { engine.togglePause() }
                PanelButton(title: "END GAME") { engine.abandonGame() }
            }
        case .levelCleared:
            ModalCard(title: "TOUR COMPLETE",
                      subtitle: "\(engine.level.name) cleared with \(Format.score(engine.score))") {
                if engine.levelIndex + 1 < Levels.count {
                    Text("Next: \(Levels.level(engine.levelIndex + 1).name)")
                        .font(.system(size: 12, design: .rounded))
                        .foregroundStyle(Color.cyan.opacity(0.85))
                    Text(Levels.level(engine.levelIndex + 1).twist)
                        .font(.system(size: 11, design: .rounded))
                        .multilineTextAlignment(.center)
                        .foregroundStyle(Color.blue.opacity(0.75))
                }
                PanelButton(title: engine.levelIndex + 1 < Levels.count ? "CONTINUE" : "FINISH",
                            kind: .primary) { engine.advanceLevel() }
                PanelButton(title: "QUIT") { exit() }
            }
        case .over:
            ModalCard(title: engine.newHighScore ? "NEW HIGH SCORE" : "GAME OVER",
                      subtitle: Format.score(engine.score)) {
                VStack(spacing: 3) {
                    Text(verbatim: "Rank reached: \(Ranks.name(engine.rank))")
                    Text(verbatim: "Tours cleared: \(engine.levelsCleared)")
                }
                .font(.system(size: 12, design: .rounded))
                .foregroundStyle(Color.blue.opacity(0.8))
                PanelButton(title: "PLAY AGAIN", kind: .primary) {
                    engine.newGame(level: engine.levelIndex)
                }
                PanelButton(title: "MENU") { exit() }
            }
        default:
            EmptyView()
        }
    }
}

// MARK: - Status bar

struct StatusBar: View {
    let engine: GameEngine
    let exit: () -> Void

    /// Built as a plain String and drawn with `Text(verbatim:)`.
    ///
    /// `Text("… \(someInt) …")` resolves to the LocalizedStringKey overload,
    /// which formats integers for the current locale — under en_IN that turns
    /// a 120000-point goal into "1,20,000".
    private var missionText: String {
        guard let m = engine.mission else { return "" }
        let done = min(engine.missionProgress, m.goal)
        return "\(m.name.uppercased()) · \(Format.score(done))/\(Format.score(m.goal))"
    }

    var body: some View {
        VStack(spacing: 5) {
            HStack(alignment: .center, spacing: 10) {
                Button { engine.togglePause() } label: {
                    Image(systemName: engine.mode == .paused ? "play.fill" : "pause.fill")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(Color(red: 0.80, green: 0.87, blue: 1))
                        .frame(width: 30, height: 30)
                        .background(Color.white.opacity(0.08), in: Circle())
                }
                .buttonStyle(.plain)

                VStack(alignment: .leading, spacing: 0) {
                    Text(Format.score(engine.score))
                        .font(.system(size: 21, weight: .bold, design: .monospaced))
                        .foregroundStyle(Color(red: 1, green: 0.79, blue: 0.29))
                        .shadow(color: .orange.opacity(0.6), radius: 8)
                        .lineLimit(1).minimumScaleFactor(0.6)
                    Text("\(engine.level.name.uppercased())  ·  \(Ranks.name(engine.rank).uppercased())")
                        .font(.system(size: 8.5, weight: .bold, design: .rounded))
                        .tracking(1.2)
                        .foregroundStyle(Color.blue.opacity(0.8))
                        .lineLimit(1)
                }
                Spacer(minLength: 4)

                VStack(alignment: .trailing, spacing: 2) {
                    HStack(spacing: 4) {
                        ForEach(0..<engine.ballsTotal, id: \.self) { i in
                            Circle()
                                .fill(i < engine.ball - 1
                                      ? AnyShapeStyle(Color.white.opacity(0.14))
                                      : AnyShapeStyle(RadialGradient(
                                            colors: [.white, Color(white: 0.55), Color(white: 0.2)],
                                            center: .init(x: 0.33, y: 0.3), startRadius: 0, endRadius: 7)))
                                .frame(width: 9, height: 9)
                        }
                    }
                    Text(verbatim: "BONUS \(engine.bonusMultiplier)×")
                        .font(.system(size: 8.5, weight: .bold, design: .rounded))
                        .tracking(1)
                        .foregroundStyle(Color.blue.opacity(0.8))
                }
            }

            // Progress toward the tour's target score
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.08))
                    Capsule()
                        .fill(LinearGradient(colors: [Color(red: 0.16, green: 0.80, blue: 0.65),
                                                      Color(red: 1, green: 0.79, blue: 0.29)],
                                             startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(2, g.size.width * engine.progressToTarget))
                }
            }
            .frame(height: 4)

            HStack {
                Text(verbatim: missionText)
                    .lineLimit(1)
                    .foregroundStyle(Color(red: 1, green: 0.66, blue: 0.90).opacity(0.9))
                Spacer()
                Text(verbatim: "TARGET \(engine.level.targetText)")
                    .foregroundStyle(Color.blue.opacity(0.75))
            }
            .font(.system(size: 9, weight: .semibold, design: .rounded))
            .tracking(0.8)
        }
        .padding(.horizontal, 14)
        .padding(.top, 4)
        .padding(.bottom, 6)
    }
}

// MARK: - Modal

struct ModalCard<Content: View>: View {
    let title: String
    var subtitle: String? = nil
    @ViewBuilder let content: Content

    var body: some View {
        ZStack {
            Color.black.opacity(0.72).ignoresSafeArea()
            VStack(spacing: 12) {
                Text(title)
                    .font(.system(size: 17, weight: .black, design: .rounded))
                    .tracking(3)
                    .foregroundStyle(Color(red: 1, green: 0.82, blue: 0.44))
                    .shadow(color: .orange.opacity(0.5), radius: 12)
                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 27, weight: .bold, design: .monospaced))
                        .foregroundStyle(.white)
                        .lineLimit(1).minimumScaleFactor(0.5)
                }
                content
            }
            .padding(22)
            .frame(maxWidth: 320)
            .background(LinearGradient(colors: [Color(red: 0.08, green: 0.10, blue: 0.19),
                                                Color(red: 0.03, green: 0.05, blue: 0.10)],
                                       startPoint: .top, endPoint: .bottom))
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Color.blue.opacity(0.4), lineWidth: 1))
            .shadow(color: .black.opacity(0.7), radius: 30, y: 12)
            .padding(28)
        }
        .transition(.opacity)
    }
}

// MARK: - Shake to nudge

/// Watches the accelerometer for a sharp lateral jolt and reports its
/// direction. Rate-limited, because the tilt penalty should punish repeated
/// shoving rather than a single sustained wobble.
@Observable
final class MotionNudger {
    private let manager = CMMotionManager()
    private var lastNudge: TimeInterval = 0

    func start(_ onNudge: @escaping (Double) -> Void) {
        guard manager.isAccelerometerAvailable, !manager.isAccelerometerActive else { return }
        manager.accelerometerUpdateInterval = 1 / 40
        manager.startAccelerometerUpdates(to: .main) { [weak self] data, _ in
            guard let self, let a = data?.acceleration else { return }
            let lateral = a.x
            guard abs(lateral) > 1.35 else { return }
            let now = CACurrentMediaTime()
            guard now - self.lastNudge > 0.45 else { return }
            self.lastNudge = now
            onNudge(lateral > 0 ? -1 : 1)
        }
    }

    func stop() { manager.stopAccelerometerUpdates() }
}
