import SwiftUI

// MARK: - Menu

struct MenuScreen: View {
    let engine: GameEngine
    let store: ScoreStore
    let play: () -> Void
    let levels: () -> Void
    let scores: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 12)
            GameTitle()

            // The table keeps playing behind the menu.
            PlayfieldView(engine: engine)
                .aspectRatio(Playfield.width / Playfield.height, contentMode: .fit)
                .frame(maxHeight: 300)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.blue.opacity(0.35), lineWidth: 1))
                .overlay(
                    LinearGradient(colors: [.clear, Color(red: 0.016, green: 0.024, blue: 0.055)],
                                   startPoint: .center, endPoint: .bottom)
                        .allowsHitTesting(false))
                .padding(.horizontal, 34)
                .padding(.top, 10)

            if store.highScore > 0 {
                VStack(spacing: 1) {
                    Text("HIGH SCORE").font(.system(size: 9, weight: .bold, design: .rounded))
                        .tracking(2.5).foregroundStyle(Color.blue.opacity(0.8))
                    Text(Format.score(store.highScore))
                        .font(.system(size: 26, weight: .bold, design: .monospaced))
                        .foregroundStyle(Color(red: 1, green: 0.79, blue: 0.29))
                        .shadow(color: .orange.opacity(0.6), radius: 10)
                }
                .padding(.top, 12)
            }

            Spacer(minLength: 10)

            VStack(spacing: 9) {
                PanelButton(title: "PLAY", subtitle: Levels.level(0).name, kind: .primary, action: play)
                HStack(spacing: 9) {
                    PanelButton(title: "TOURS",
                                subtitle: "\(store.data.highestLevelUnlocked + 1) of \(Levels.count)",
                                action: levels)
                    PanelButton(title: "SCORES",
                                subtitle: store.topScores.isEmpty ? "none yet" : "top \(store.topScores.count)",
                                action: scores)
                }
                HStack(spacing: 9) {
                    ToggleChip(label: "SOUND", on: store.data.soundOn) {
                        store.setSound(!store.data.soundOn)
                        engine.audio.soundOn = store.data.soundOn
                    }
                    ToggleChip(label: "MUSIC", on: store.data.musicOn) {
                        store.setMusic(!store.data.musicOn)
                        engine.audio.musicOn = store.data.musicOn
                        if !store.data.musicOn { engine.audio.stopMusic() }
                    }
                    ToggleChip(label: "HAPTICS", on: store.data.hapticsOn) {
                        store.setHaptics(!store.data.hapticsOn)
                        engine.haptics.enabled = store.data.hapticsOn
                    }
                }
            }
            .padding(.horizontal, 22)
            .padding(.bottom, 18)
        }
    }
}

struct ToggleChip: View {
    let label: String
    let on: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .tracking(1.2)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .background(on ? AnyShapeStyle(LinearGradient(
                    colors: [Color(red: 0.56, green: 0.90, blue: 1), Color(red: 0.16, green: 0.66, blue: 0.88)],
                    startPoint: .top, endPoint: .bottom)) : AnyShapeStyle(Color.white.opacity(0.06)))
                .foregroundStyle(on ? Color(red: 0.01, green: 0.07, blue: 0.11) : Color.blue.opacity(0.7))
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Level select

struct LevelSelectScreen: View {
    let store: ScoreStore
    let start: (Int) -> Void
    let back: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            ScreenHeader(title: "TOURS OF DUTY", back: back)
            ScrollView {
                VStack(spacing: 9) {
                    ForEach(Levels.all) { level in
                        let unlocked = store.isUnlocked(level.id)
                        Button { if unlocked { start(level.id) } } label: {
                            HStack(spacing: 12) {
                                ZStack {
                                    Circle().fill(unlocked
                                        ? AnyShapeStyle(LinearGradient(colors: [Color(red: 1, green: 0.85, blue: 0.44),
                                                                                Color(red: 0.94, green: 0.60, blue: 0.10)],
                                                                       startPoint: .top, endPoint: .bottom))
                                        : AnyShapeStyle(Color.white.opacity(0.08)))
                                    if unlocked {
                                        Text("\(level.id + 1)")
                                            .font(.system(size: 15, weight: .black, design: .rounded))
                                            .foregroundStyle(Color(red: 0.11, green: 0.06, blue: 0))
                                    } else {
                                        Image(systemName: "lock.fill")
                                            .font(.system(size: 13, weight: .bold))
                                            .foregroundStyle(Color.blue.opacity(0.55))
                                    }
                                }
                                .frame(width: 36, height: 36)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(level.name)
                                        .font(.system(size: 15, weight: .bold, design: .rounded))
                                        .foregroundStyle(unlocked ? Color(red: 0.87, green: 0.92, blue: 1)
                                                                  : Color.blue.opacity(0.5))
                                    Text(level.callsign)
                                        .font(.system(size: 9, weight: .semibold, design: .rounded))
                                        .tracking(2)
                                        .foregroundStyle(Color.cyan.opacity(unlocked ? 0.8 : 0.35))
                                    Text(level.twist)
                                        .font(.system(size: 11, design: .rounded))
                                        .foregroundStyle(Color.blue.opacity(unlocked ? 0.75 : 0.4))
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                Spacer(minLength: 4)
                                VStack(alignment: .trailing, spacing: 1) {
                                    Text("TARGET").font(.system(size: 8, weight: .bold, design: .rounded))
                                        .tracking(1.4).foregroundStyle(Color.blue.opacity(0.6))
                                    Text(level.targetText)
                                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                                        .foregroundStyle(unlocked ? Color(red: 1, green: 0.79, blue: 0.29)
                                                                  : Color.blue.opacity(0.45))
                                }
                            }
                            .padding(12)
                            .background(Color.white.opacity(unlocked ? 0.06 : 0.03))
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(Color.blue.opacity(unlocked ? 0.35 : 0.15), lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                        .disabled(!unlocked)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 24)
            }
        }
    }
}

// MARK: - Scores

struct ScoresScreen: View {
    let store: ScoreStore
    let back: () -> Void

    private static let dateFmt: DateFormatter = {
        let f = DateFormatter(); f.dateFormat = "d MMM"; return f
    }()

    var body: some View {
        VStack(spacing: 0) {
            ScreenHeader(title: "HIGH SCORES", back: back)
            if store.topScores.isEmpty {
                Spacer()
                VStack(spacing: 8) {
                    Image(systemName: "trophy")
                        .font(.system(size: 34, weight: .light))
                        .foregroundStyle(Color.blue.opacity(0.4))
                    Text("No scores yet, Cadet.")
                        .font(.system(size: 14, design: .rounded))
                        .foregroundStyle(Color.blue.opacity(0.7))
                }
                Spacer()
            } else {
                ScrollView {
                    VStack(spacing: 7) {
                        ForEach(Array(store.topScores.enumerated()), id: \.element.id) { i, entry in
                            HStack(spacing: 12) {
                                Text("\(i + 1)")
                                    .font(.system(size: 14, weight: .black, design: .rounded))
                                    .foregroundStyle(i == 0 ? Color(red: 1, green: 0.79, blue: 0.29)
                                                            : Color.blue.opacity(0.6))
                                    .frame(width: 22)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(Format.score(entry.score))
                                        .font(.system(size: 17, weight: .bold, design: .monospaced))
                                        .foregroundStyle(i == 0 ? Color(red: 1, green: 0.79, blue: 0.29)
                                                                : Color(red: 0.87, green: 0.92, blue: 1))
                                    Text(verbatim: "\(entry.rankName) · \(entry.levelName) · \(entry.levelsCleared) cleared")
                                        .font(.system(size: 10, design: .rounded))
                                        .foregroundStyle(Color.blue.opacity(0.65))
                                }
                                Spacer()
                                Text(Self.dateFmt.string(from: entry.date))
                                    .font(.system(size: 10, weight: .medium, design: .rounded))
                                    .foregroundStyle(Color.blue.opacity(0.5))
                            }
                            .padding(11)
                            .background(Color.white.opacity(i == 0 ? 0.09 : 0.05))
                            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                        }
                        PanelButton(title: "RESET ALL", kind: .quiet) { store.resetAll() }
                            .padding(.top, 14)
                    }
                    .padding(.horizontal, 18)
                    .padding(.bottom, 24)
                }
            }
        }
    }
}

struct ScreenHeader: View {
    let title: String
    let back: () -> Void
    var body: some View {
        HStack {
            Button(action: back) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Color(red: 0.80, green: 0.87, blue: 1))
                    .frame(width: 38, height: 38)
                    .background(Color.white.opacity(0.07), in: Circle())
            }
            .buttonStyle(.plain)
            Spacer()
            Text(title)
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .tracking(2.6)
                .foregroundStyle(Color(red: 0.80, green: 0.87, blue: 1))
            Spacer()
            Color.clear.frame(width: 38, height: 38)
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 12)
    }
}
