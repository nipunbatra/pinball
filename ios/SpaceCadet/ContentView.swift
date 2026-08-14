import SwiftUI

struct ContentView: View {
    @State private var store = ScoreStore()
    @State private var engine: GameEngine?
    @State private var audio = AudioEngine()
    @State private var haptics = Haptics()
    @State private var screen: Screen = .menu

    enum Screen { case menu, levels, scores, game }

    var body: some View {
        ZStack {
            SpaceBackground()

            if let engine {
                switch screen {
                case .game:
                    GameScreen(engine: engine, exit: { leaveGame(engine) })
                        .transition(.opacity)
                case .menu:
                    MenuScreen(engine: engine, store: store,
                               play: { start(engine, level: 0) },
                               levels: { screen = .levels },
                               scores: { screen = .scores })
                        .transition(.opacity)
                case .levels:
                    LevelSelectScreen(store: store,
                                      start: { start(engine, level: $0) },
                                      back: { screen = .menu })
                        .transition(.move(edge: .trailing).combined(with: .opacity))
                case .scores:
                    ScoresScreen(store: store, back: { screen = .menu })
                        .transition(.move(edge: .trailing).combined(with: .opacity))
                }
            }
        }
        .preferredColorScheme(.dark)
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .animation(.easeInOut(duration: 0.28), value: screen)
        .task {
            if engine == nil {
                audio.soundOn = store.data.soundOn
                audio.musicOn = store.data.musicOn
                haptics.enabled = store.data.hapticsOn
                audio.startEngine()
                let e = GameEngine(store: store, audio: audio, haptics: haptics)
                e.start()
                engine = e
            }
        }
    }

    private func start(_ engine: GameEngine, level: Int) {
        engine.newGame(level: level)
        screen = .game
    }

    private func leaveGame(_ engine: GameEngine) {
        engine.mode = .attract
        audio.stopMusic()
        screen = .menu
    }
}

/// Slow-drifting nebula behind every screen.
struct SpaceBackground: View {
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 20)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            Canvas { ctx, size in
                ctx.fill(Path(CGRect(origin: .zero, size: size)),
                         with: .color(Color(red: 0.016, green: 0.024, blue: 0.055)))
                let clouds: [(CGFloat, CGFloat, Color)] = [
                    (0.22, 0.14, Color(red: 0.38, green: 0.20, blue: 0.75)),
                    (0.82, 0.26, Color(red: 0.00, green: 0.52, blue: 0.75)),
                    (0.50, 1.06, Color(red: 0.48, green: 0.13, blue: 0.55))
                ]
                for (i, (fx, fy, col)) in clouds.enumerated() {
                    let drift = sin(t * 0.08 + Double(i) * 2) * 26
                    let c = CGPoint(x: size.width * fx + drift, y: size.height * fy)
                    let r = max(size.width, size.height) * 0.62
                    ctx.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)),
                             with: .radialGradient(
                                Gradient(colors: [col.opacity(0.30), col.opacity(0)]),
                                center: c, startRadius: 0, endRadius: r))
                }
            }
        }
        .ignoresSafeArea()
    }
}

// MARK: - Shared chrome

struct GameTitle: View {
    var compact = false
    var body: some View {
        VStack(spacing: compact ? 1 : 4) {
            Text("3 D   P I N B A L L")
                .font(.system(size: compact ? 9 : 11, weight: .semibold, design: .rounded))
                .tracking(4)
                .foregroundStyle(Color(red: 0.50, green: 0.65, blue: 0.87))
            Text("SPACE CADET")
                .font(.system(size: compact ? 26 : 42, weight: .black, design: .rounded))
                .tracking(1.5)
                .foregroundStyle(
                    LinearGradient(colors: [.white,
                                            Color(red: 1, green: 0.91, blue: 0.66),
                                            Color(red: 1, green: 0.69, blue: 0.12),
                                            Color(red: 0.64, green: 0.35, blue: 0)],
                                   startPoint: .top, endPoint: .bottom))
                .shadow(color: .orange.opacity(0.5), radius: 16)
        }
    }
}

struct PanelButton: View {
    let title: String
    var subtitle: String? = nil
    var kind: Kind = .normal
    var enabled = true
    let action: () -> Void

    enum Kind { case primary, normal, quiet }

    var body: some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Text(title)
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .tracking(1.4)
                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 10, weight: .medium, design: .rounded))
                        .opacity(0.75)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 13)
            .background(background)
            .foregroundStyle(foreground)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(kind == .primary ? Color.white.opacity(0.6) : Color.blue.opacity(0.35),
                            lineWidth: 1))
            .opacity(enabled ? 1 : 0.38)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }

    private var background: some ShapeStyle {
        switch kind {
        case .primary:
            return AnyShapeStyle(LinearGradient(
                colors: [Color(red: 1, green: 0.85, blue: 0.44), Color(red: 0.94, green: 0.64, blue: 0.10)],
                startPoint: .top, endPoint: .bottom))
        case .normal:
            return AnyShapeStyle(LinearGradient(
                colors: [Color(red: 0.16, green: 0.20, blue: 0.32), Color(red: 0.08, green: 0.11, blue: 0.18)],
                startPoint: .top, endPoint: .bottom))
        case .quiet:
            return AnyShapeStyle(Color.white.opacity(0.06))
        }
    }
    private var foreground: Color {
        kind == .primary ? Color(red: 0.11, green: 0.06, blue: 0) : Color(red: 0.80, green: 0.87, blue: 1)
    }
}
