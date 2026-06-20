import SwiftUI
import AppKit

private struct PlayerSkin: Identifiable {
    let id: Int
    let name: String
    let headHex: UInt32
    let bodyHex: UInt32
}

struct ContentView: View {
    @StateObject private var game = GameModel()
    @State private var showsMainMenu = true
    @State private var playerID: String
    @State private var selectedSkinIndex: Int
    @State private var isEditingPlayerID = false
    @FocusState private var playerIDFieldFocused: Bool

    init() {
        let defaults = UserDefaults.standard
        let savedID = defaults.string(forKey: "NeonSnakePlayerID")
        let rawIdentity = savedID?.isEmpty == false ? savedID! : Self.makePlayerID()
        let identity = String(rawIdentity.prefix(10))
        defaults.set(identity, forKey: "NeonSnakePlayerID")
        _playerID = State(initialValue: identity)
        _selectedSkinIndex = State(initialValue: min(max(0, defaults.integer(forKey: "NeonSnakePlayerSkin")), Self.playerSkins.count - 1))
    }

    private static let playerSkins = [
        PlayerSkin(id: 0, name: "薄荷", headHex: 0x9EDB76, bodyHex: 0x2E9A63),
        PlayerSkin(id: 1, name: "橘子", headHex: 0xFFD06A, bodyHex: 0xD86B35),
        PlayerSkin(id: 2, name: "樱桃", headHex: 0xFF8A8A, bodyHex: 0xC84855),
        PlayerSkin(id: 3, name: "海洋", headHex: 0x8DDBFF, bodyHex: 0x347EB5),
        PlayerSkin(id: 4, name: "葡萄", headHex: 0xD7A0FF, bodyHex: 0x8752B5),
        PlayerSkin(id: 5, name: "黄金", headHex: 0xFFE57A, bodyHex: 0xC99732)
    ]

    private var selectedSkin: PlayerSkin { Self.playerSkins[selectedSkinIndex] }

    private enum Layout {
        static let sidePadding: CGFloat = 28
        static let verticalPadding: CGFloat = 22
        static let hudGap: CGFloat = 14
        static let headerHeight: CGFloat = 74
        static let leaderboardHeight: CGFloat = 102
        static let footerHeight: CGFloat = 48

        static var boardTopPadding: CGFloat {
            verticalPadding + headerHeight + hudGap
        }

        static var boardBottomPadding: CGFloat {
            verticalPadding + leaderboardHeight + footerHeight + hudGap + 8
        }
    }

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(hex: 0x160D1F), Color(hex: 0x28152C), Color(hex: 0x071917)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            RetroBackdrop()

            if showsMainMenu {
                mainMenu
            } else {
                GameBoard(game: game, playerID: playerID, playerSkin: selectedSkin)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.top, Layout.boardTopPadding)
                    .padding(.bottom, Layout.boardBottomPadding)
                    .padding(.horizontal, Layout.sidePadding)

                VStack(spacing: 8) {
                    header
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(LinearGradient(colors: [Color(hex: 0x3B2519).opacity(0.94), Color(hex: 0x17110E).opacity(0.94)], startPoint: .top, endPoint: .bottom), in: RoundedRectangle(cornerRadius: 7))
                        .overlay(RoundedRectangle(cornerRadius: 7).stroke(Color(hex: 0xE4A853).opacity(0.7), lineWidth: 2))
                        .shadow(color: .orange.opacity(0.2), radius: 8)
                    Spacer()
                    Leaderboard(game: game, playerID: playerID, playerSkin: selectedSkin)
                        .frame(maxWidth: .infinity)
                        .frame(height: Layout.leaderboardHeight)
                        .clipped()
                    footer
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color(hex: 0x17110E).opacity(0.94), in: RoundedRectangle(cornerRadius: 6))
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color(hex: 0x8C6336).opacity(0.7)))
                }
                .padding(.horizontal, Layout.sidePadding)
                .padding(.vertical, Layout.verticalPadding)
            }

            KeyCaptureView(
                enabled: !showsMainMenu || !isEditingPlayerID,
                onKeyDown: { event in handleKey(event, isDown: true) },
                onKeyUp: { event in handleKey(event, isDown: false) }
            )
                .frame(width: 1, height: 1)
        }
        .onReceive(NotificationCenter.default.publisher(for: .toggleGame)) { _ in
            showsMainMenu ? startGame() : game.startOrPause()
        }
        .onReceive(NotificationCenter.default.publisher(for: .restartGame)) { _ in
            showsMainMenu = false
            game.restart()
        }
        .onAppear {
            game.setPlayerColorHex(Int(selectedSkin.bodyHex))
            AudioManager.shared.startMusic()
        }
    }

    private var mainMenu: some View {
        ZStack(alignment: .topLeading) {
            VStack(spacing: 28) {
                Spacer()

            VStack(spacing: 10) {
                HStack(spacing: 9) {
                    ForEach([0xFF5447, 0xFFD35A, 0x63DF74], id: \.self) { color in
                        Circle().fill(Color(hex: UInt32(color))).frame(width: 10, height: 10)
                            .shadow(color: Color(hex: UInt32(color)).opacity(0.8), radius: 7)
                    }
                }
                Text("SNAKE '86")
                    .font(.system(size: 58, weight: .black, design: .monospaced))
                    .tracking(8)
                    .foregroundStyle(Color(hex: 0xFFD765))
                    .shadow(color: .orange.opacity(0.75), radius: 10)
                Text("INSERT COIN · EAT · GROW · REPEAT")
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                    .tracking(3)
                    .foregroundStyle(Color(hex: 0x83D99A).opacity(0.82))
            }

            HStack(spacing: 7) {
                ForEach(0..<9, id: \.self) { index in
                    RoundedRectangle(cornerRadius: 7)
                        .fill(index == 8 ? Color(hex: 0xFFD765) : Color(hex: 0x42B96D))
                        .frame(width: index == 8 ? 38 : 31, height: index == 8 ? 38 : 31)
                        .overlay(index == 8 ? Text("••").font(.system(size: 12, weight: .black)).foregroundStyle(Color(hex: 0x342114)) : nil)
                        .shadow(color: (index == 8 ? Color.orange : Color.green).opacity(0.35), radius: 7)
                }
            }

            VStack(spacing: 18) {
                VStack(spacing: 8) {
                    Text("选择皮肤 · \(selectedSkin.name)")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(Color(hex: selectedSkin.headHex))
                    HStack(spacing: 12) {
                        ForEach(Self.playerSkins) { skin in
                            Button {
                                selectedSkinIndex = skin.id
                                UserDefaults.standard.set(skin.id, forKey: "NeonSnakePlayerSkin")
                                game.setPlayerColorHex(Int(skin.bodyHex))
                            } label: {
                                Circle()
                                    .fill(LinearGradient(colors: [Color(hex: skin.headHex), Color(hex: skin.bodyHex)], startPoint: .topLeading, endPoint: .bottomTrailing))
                                    .frame(width: 28, height: 28)
                                    .overlay(Circle().stroke(.white.opacity(selectedSkinIndex == skin.id ? 0.95 : 0.16), lineWidth: selectedSkinIndex == skin.id ? 3 : 1))
                                    .shadow(color: Color(hex: skin.bodyHex).opacity(0.55), radius: selectedSkinIndex == skin.id ? 7 : 2)
                            }
                            .buttonStyle(.plain)
                            .help(skin.name)
                        }
                    }
                }

                VStack(spacing: 8) {
                    Text("选择速度")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(Color(hex: 0xD6B77D).opacity(0.7))
                    Picker("难度", selection: $game.difficulty) {
                        ForEach(Difficulty.allCases) { level in Text(level.rawValue).tag(level) }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 300)
                }

                Button(action: startGame) {
                    Label("开始游戏", systemImage: "play.fill")
                        .font(.system(size: 17, weight: .black, design: .monospaced))
                        .frame(width: 220, height: 42)
                }
                .buttonStyle(NeonButtonStyle())

                Text("方向键 / WASD 移动  ·  按住 E 冲刺  ·  空格暂停")
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.38))
            }
            .padding(.horizontal, 46)
            .padding(.vertical, 26)
            .background(Color(hex: 0x17110E).opacity(0.9), in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(hex: 0xD79A4E).opacity(0.72), lineWidth: 2))
            .shadow(color: .orange.opacity(0.18), radius: 18)

                Spacer()
                Text("© 1986 NEON ARCADE · 17–23 RANDOM SNAKES")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .tracking(2)
                    .foregroundStyle(Color(hex: 0x8C6336).opacity(0.7))
                    .padding(.bottom, 24)
            }

            playerIdentityCard
                .padding(.leading, 30)
                .padding(.top, 28)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var playerIdentityCard: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 8) {
                Circle()
                    .fill(Color(hex: selectedSkin.bodyHex))
                    .frame(width: 9, height: 9)
                    .shadow(color: Color(hex: selectedSkin.bodyHex).opacity(0.85), radius: 5)
                Text("玩家")
                    .font(.system(size: 16, weight: .black, design: .monospaced))
                    .foregroundStyle(Color(hex: selectedSkin.headHex))
            }

            HStack(spacing: 6) {
                Text("ID")
                    .foregroundStyle(Color(hex: 0xD6B77D).opacity(0.55))

                if isEditingPlayerID {
                    TextField("PLAYER-0000", text: $playerID)
                        .textFieldStyle(.plain)
                        .focused($playerIDFieldFocused)
                        .frame(width: 126)
                        .onSubmit { savePlayerID() }
                        .onChange(of: playerID) { value in
                            if value.count > 10 { playerID = String(value.prefix(10)) }
                        }
                } else {
                    Text(playerID)
                        .frame(minWidth: 92, alignment: .leading)
                    Image(systemName: "pencil")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(Color(hex: 0xFFD765).opacity(0.65))
                }
            }
            .font(.system(size: 11, weight: .bold, design: .monospaced))
            .foregroundStyle(Color(hex: 0xFFD765))
            .contentShape(Rectangle())
            .onTapGesture {
                guard !isEditingPlayerID else { return }
                isEditingPlayerID = true
                DispatchQueue.main.async { playerIDFieldFocused = true }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(Color(hex: 0x17110E).opacity(0.9), in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color(hex: selectedSkin.bodyHex).opacity(0.48), lineWidth: 1.5))
        .shadow(color: Color(hex: selectedSkin.bodyHex).opacity(0.12), radius: 10)
    }

    private func savePlayerID() {
        let cleaned = playerID.trimmingCharacters(in: .whitespacesAndNewlines)
        playerID = cleaned.isEmpty ? Self.makePlayerID() : String(cleaned.prefix(10))
        UserDefaults.standard.set(playerID, forKey: "NeonSnakePlayerID")
        isEditingPlayerID = false
        playerIDFieldFocused = false
    }

    private static func makePlayerID() -> String {
        "SNAKE-\(Int.random(in: 1000...9999))"
    }

    private func startGame() {
        if isEditingPlayerID { savePlayerID() }
        game.setPlayerColorHex(Int(selectedSkin.bodyHex))
        game.restart()
        showsMainMenu = false
    }

    private func returnToMainMenu() {
        if game.state == .running { game.startOrPause() }
        showsMainMenu = true
    }

    private var header: some View {
        HStack(spacing: 16) {
            HStack(spacing: 5) {
                Circle().fill(Color(hex: 0xFF5447)).frame(width: 7, height: 7).shadow(color: .red, radius: 4)
                Circle().fill(Color(hex: 0xFFD35A)).frame(width: 7, height: 7).shadow(color: .yellow, radius: 4)
                Circle().fill(Color(hex: 0x63DF74)).frame(width: 7, height: 7).shadow(color: .green, radius: 4)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text("SNAKE '86")
                    .font(.system(size: 23, weight: .black, design: .monospaced))
                    .tracking(4)
                    .foregroundStyle(Color(hex: 0xFFD765))
                    .shadow(color: .orange.opacity(0.8), radius: 5)
                Text("— INSERT COIN · EAT · GROW · REPEAT —")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundStyle(Color(hex: 0x83D99A).opacity(0.72))
            }

            Spacer()

            Picker("难度", selection: $game.difficulty) {
                ForEach(Difficulty.allCases) { level in Text(level.rawValue).tag(level) }
            }
            .pickerStyle(.segmented)
            .tint(Color(hex: 0xD79A4E))
        .frame(width: 190)
            .disabled(game.state == .running || game.state == .respawning)
        }
    }

    private var footer: some View {
        HStack {
            Label("方向键 / WASD 移动", systemImage: "keyboard")
            Text("·")
            Text("按住 E 冲刺")
            BoostMeter(ratio: game.playerBoostRatio)
            Text("·")
            Text("空格暂停")
            Text("·")
            Text("⌘R 重开")
            Spacer()
            Button {
                returnToMainMenu()
            } label: {
                Image(systemName: "house.fill")
            }
            .buttonStyle(.plain)
            .help("返回主页面")
            Button(action: game.startOrPause) {
                Label(buttonTitle, systemImage: buttonIcon)
                    .frame(minWidth: 94)
            }
            .buttonStyle(NeonButtonStyle())
            .keyboardShortcut(.space, modifiers: [])
            .disabled(game.state == .respawning)
        }
        .font(.system(size: 12, weight: .medium))
        .fontDesign(.monospaced)
        .foregroundStyle(Color(hex: 0xD6B77D).opacity(0.72))
    }

    private var buttonTitle: String {
        switch game.state {
        case .ready: "开始游戏"
        case .running: "暂停"
        case .paused: "继续"
        case .respawning: "重组中"
        case .respawnReady: "重新出发"
        case .gameOver: "再来一局"
        }
    }

    private var buttonIcon: String {
        if game.state == .respawning { "hourglass" }
        else { game.state == .running ? "pause.fill" : "play.fill" }
    }

    private func handleKey(_ event: NSEvent, isDown: Bool) {
        if showsMainMenu {
            if isDown, !event.isARepeat, event.keyCode == 36 || event.charactersIgnoringModifiers == " " {
                startGame()
            }
            return
        }
        let keyDirection: Direction? = switch event.keyCode {
        case 126: .up
        case 125: .down
        case 123: .left
        case 124: .right
        default: switch event.charactersIgnoringModifiers?.lowercased() {
            case "w": .up
            case "s": .down
            case "a": .left
            case "d": .right
            default: nil
        }
        }

        if let keyDirection {
            if isDown { game.press(keyDirection) } else { game.release(keyDirection) }
        } else if event.charactersIgnoringModifiers?.lowercased() == "e" {
            game.setBoosting(isDown)
        } else if isDown, event.charactersIgnoringModifiers == " ", !event.isARepeat {
            game.startOrPause()
        }
    }
}

private struct ActiveEffectsHUD: View {
    @ObservedObject var game: GameModel

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.2)) { _ in
            HStack(spacing: 10) {
                if game.playerKillStreak > 0, game.killStreakSecondsRemaining > 0 {
                    EffectChip(
                        symbol: "flame.fill",
                        title: "\(game.playerKillStreak) 连杀",
                        seconds: game.killStreakSecondsRemaining,
                        color: Color(hex: 0xFF6A43)
                    )
                }
                if game.playerShieldSecondsRemaining > 0 {
                    EffectChip(symbol: "shield.fill", title: "无敌护盾", seconds: game.playerShieldSecondsRemaining, color: Color(hex: 0x5ED9E8))
                }
                if game.doubleFoodSecondsRemaining > 0 {
                    EffectChip(symbol: "xmark", title: "食物 ×2", seconds: game.doubleFoodSecondsRemaining, color: Color(hex: 0xF0A64A), symbolText: "×2")
                }
            }
        }
        .allowsHitTesting(false)
    }
}

private struct EffectChip: View {
    let symbol: String
    let title: String
    let seconds: Int
    let color: Color
    var symbolText: String? = nil

    var body: some View {
        HStack(spacing: 8) {
            ZStack {
                RoundedRectangle(cornerRadius: 6)
                    .fill(color.opacity(0.2))
                    .frame(width: 32, height: 32)
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(color, lineWidth: 1.5))
                if let symbolText {
                    Text(symbolText)
                        .font(.system(size: 13, weight: .black, design: .monospaced))
                        .foregroundStyle(color)
                } else {
                    Image(systemName: symbol)
                        .font(.system(size: 16, weight: .black))
                        .foregroundStyle(color)
                }
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: 10, weight: .black, design: .monospaced))
                    .foregroundStyle(Color(hex: 0xF2DEB0))
                Text("剩余 \(seconds) 秒")
                    .font(.system(size: 12, weight: .black, design: .monospaced))
                    .foregroundStyle(color)
                    .contentTransition(.numericText())
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(Color(hex: 0x120E0B).opacity(0.9), in: RoundedRectangle(cornerRadius: 9))
        .overlay(RoundedRectangle(cornerRadius: 9).stroke(color.opacity(0.72), lineWidth: 1.5))
        .shadow(color: .black.opacity(0.55), radius: 6, y: 3)
    }
}

private struct BoostMeter: View {
    let ratio: Double

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(Color(hex: 0x3A2615).opacity(0.9))
                RoundedRectangle(cornerRadius: 2)
                    .fill(Color(hex: ratio > 0.25 ? 0xD6A742 : 0xB55442))
                    .frame(width: proxy.size.width * max(0, min(1, ratio)))
            }
        }
        .frame(width: 42, height: 7)
        .overlay(RoundedRectangle(cornerRadius: 2).stroke(Color(hex: 0x8C6336).opacity(0.8), lineWidth: 1))
    }
}

private struct RetroBackdrop: View {
    var body: some View {
        GeometryReader { proxy in
            ZStack {
                Canvas { context, size in
                    for index in 0..<36 {
                        let x = CGFloat(sin(Double(index) * 91.17) * 0.5 + 0.5) * size.width
                        let y = CGFloat(sin(Double(index) * 47.53 + 1.7) * 0.5 + 0.5) * size.height
                        let dot = CGRect(x: x, y: y, width: index.isMultiple(of: 7) ? 2 : 1, height: index.isMultiple(of: 7) ? 2 : 1)
                        context.fill(Path(dot), with: .color(index.isMultiple(of: 3) ? .orange.opacity(0.3) : .cyan.opacity(0.2)))
                    }
                    var scanlines = Path()
                    stride(from: 0.0, through: size.height, by: 4).forEach { y in
                        scanlines.move(to: CGPoint(x: 0, y: y))
                        scanlines.addLine(to: CGPoint(x: size.width, y: y))
                    }
                    context.stroke(scanlines, with: .color(.black.opacity(0.13)), lineWidth: 1)
                }
                RadialGradient(colors: [.clear, .black.opacity(0.55)], center: .center, startRadius: 180, endRadius: max(proxy.size.width, proxy.size.height) * 0.72)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

private struct Leaderboard: View {
    @ObservedObject var game: GameModel
    let playerID: String
    let playerSkin: PlayerSkin

    private struct Entry: Identifiable {
        let id: String
        let name: String
        let score: Int
        let style: Int?
        let isPlayer: Bool
    }

    private var entries: [Entry] {
        let player = Entry(id: "player", name: playerID, score: game.score, style: nil, isPlayer: true)
        let bots = game.opponents.map {
            Entry(id: $0.id.uuidString, name: $0.name, score: $0.score, style: $0.style, isPlayer: false)
        }
        return ([player] + bots).sorted {
            if $0.score == $1.score { return $0.isPlayer && !$1.isPlayer }
            return $0.score > $1.score
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: "trophy.fill").foregroundStyle(.yellow)
                Text("HIGH SCORES").font(.system(size: 13, weight: .black, design: .monospaced)).tracking(2)
                Spacer()
                Text("\(entries.count) 位选手 · 实时积分").font(.system(size: 10, weight: .bold)).foregroundStyle(.white.opacity(0.3))
            }

            ScrollView(.horizontal, showsIndicators: true) {
                HStack(spacing: 7) {
                    ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                        VStack(alignment: .leading, spacing: 5) {
                            HStack(spacing: 5) {
                                Text("#\(index + 1)")
                                    .font(.system(size: 9, weight: .black, design: .monospaced))
                                    .foregroundStyle(index < 3 ? .yellow : .white.opacity(0.3))
                                Circle()
                                    .fill(entry.isPlayer ? Color(hex: playerSkin.bodyHex) : botColor(entry.style ?? 0))
                                    .frame(width: 6, height: 6)
                                Text(entry.name)
                                    .font(.system(size: 11, weight: entry.isPlayer ? .bold : .medium, design: .monospaced))
                                    .foregroundStyle(entry.isPlayer ? Color(hex: playerSkin.headHex) : .white.opacity(0.72))
                                    .lineLimit(1)
                            }
                            Text(entry.score.formatted())
                                .font(.system(size: 15, weight: .black, design: .monospaced))
                                .monospacedDigit()
                        }
                        .frame(width: 124, alignment: .leading)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 6)
                        .background(entry.isPlayer ? Color(hex: 0x2D6548).opacity(0.55) : Color(hex: 0x241A13).opacity(0.72), in: RoundedRectangle(cornerRadius: 3))
                        .overlay(RoundedRectangle(cornerRadius: 3).stroke(index < 3 ? Color(hex: 0xB9823D).opacity(0.6) : .white.opacity(0.06)))
                    }
                }
                .padding(.bottom, 7)
            }
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
            .frame(height: 58)
            .clipped()
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .frame(maxHeight: .infinity)
        .clipped()
        .background(LinearGradient(colors: [Color(hex: 0x2D2117).opacity(0.96), Color(hex: 0x100E0C).opacity(0.96)], startPoint: .top, endPoint: .bottom), in: RoundedRectangle(cornerRadius: 6))
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color(hex: 0xC28A48).opacity(0.65), lineWidth: 2))
    }

    private func botColor(_ style: Int) -> Color {
        let colors: [Color] = [Color(hex: 0xD47A4C), Color(hex: 0x9B72B0), Color(hex: 0xD2B45E), Color(hex: 0x72AE72), Color(hex: 0x668CAB), Color(hex: 0xC85A52), Color(hex: 0xA9B965), Color(hex: 0x9B6C9C), Color(hex: 0x65A4A0)]
        return colors[style % colors.count]
    }
}

private struct GameBoard: View {
    @ObservedObject var game: GameModel
    let playerID: String
    let playerSkin: PlayerSkin

    var body: some View {
        GeometryReader { proxy in
            let aspect = max(0.1, proxy.size.width / max(1, proxy.size.height))
            let visibleColumns = aspect >= 2
                ? min(GameModel.columns, max(GameModel.viewportColumns, Int((CGFloat(GameModel.viewportRows) * aspect).rounded())))
                : GameModel.viewportColumns
            let visibleRows = aspect >= 2
                ? GameModel.viewportRows
                : min(GameModel.rows, max(GameModel.viewportRows, Int((CGFloat(GameModel.viewportColumns) / aspect).rounded())))
            let rawCell = min(proxy.size.width / CGFloat(visibleColumns), proxy.size.height / CGFloat(visibleRows))
            let cell = max(4, floor(rawCell))
            let viewportSize = CGSize(width: cell * CGFloat(visibleColumns), height: cell * CGFloat(visibleRows))
            let camera = centeredCameraOrigin(columns: visibleColumns, rows: visibleRows)

            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color(hex: 0x020C08).opacity(0.98))
                ZStack {
                    grid(cell: cell, size: viewportSize, camera: camera, visibleColumns: visibleColumns, visibleRows: visibleRows)
                    hazardLayer(cell: cell, camera: camera, visibleColumns: visibleColumns, visibleRows: visibleRows)
                    snakeLayer(cell: cell, camera: camera, visibleColumns: visibleColumns, visibleRows: visibleRows)
                    computerSnakeLayer(cell: cell, camera: camera, visibleColumns: visibleColumns, visibleRows: visibleRows)
                    foodLayer(cell: cell, camera: camera, visibleColumns: visibleColumns, visibleRows: visibleRows)
                    powerUpLayer(cell: cell, camera: camera, visibleColumns: visibleColumns, visibleRows: visibleRows)
                    podiumIndicatorLayer(cell: cell, size: viewportSize, camera: camera)
                }
                .frame(width: viewportSize.width, height: viewportSize.height, alignment: .topLeading)
                .transaction { transaction in transaction.animation = nil }
                overlay
                VStack {
                    Spacer()
                    ActiveEffectsHUD(game: game)
                        .padding(.bottom, 18)
                }
            }
            .frame(width: viewportSize.width, height: viewportSize.height)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(LinearGradient(colors: [Color(hex: 0xF2C36B), Color(hex: 0x76502C), Color(hex: 0x3F7D4E)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 4))
            .overlay(RoundedRectangle(cornerRadius: 8).inset(by: 7).stroke(Color(hex: 0x21150D).opacity(0.95), lineWidth: 5))
            .overlay(RoundedRectangle(cornerRadius: 8).inset(by: 11).stroke(Color(hex: 0xD39A4C).opacity(0.34), lineWidth: 1))
            .overlay(alignment: .topLeading) { cabinetScrew.padding(10) }
            .overlay(alignment: .topTrailing) { cabinetScrew.padding(10) }
            .overlay(alignment: .bottomLeading) { cabinetScrew.padding(10) }
            .overlay(alignment: .bottomTrailing) { cabinetScrew.padding(10) }
            .shadow(color: .black.opacity(0.72), radius: 22, y: 9)
            .shadow(color: .orange.opacity(0.11), radius: 8)
            .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
            .transaction { transaction in transaction.animation = nil }
        }
    }

    private var cabinetScrew: some View {
        Circle()
            .fill(LinearGradient(colors: [Color(hex: 0xE2B367), Color(hex: 0x50351F)], startPoint: .topLeading, endPoint: .bottomTrailing))
            .frame(width: 8, height: 8)
            .overlay(Rectangle().fill(.black.opacity(0.48)).frame(width: 5, height: 1).rotationEffect(.degrees(-25)))
            .shadow(color: .black.opacity(0.6), radius: 1, y: 1)
    }

    private var crtScanlines: some View {
        Canvas { context, size in
            var lines = Path()
            stride(from: 0.0, through: size.height, by: 4).forEach { y in
                lines.move(to: CGPoint(x: 0, y: y))
                lines.addLine(to: CGPoint(x: size.width, y: y))
            }
            context.stroke(lines, with: .color(.black.opacity(0.16)), lineWidth: 1)
        }
        .allowsHitTesting(false)
    }

    private func centeredCameraOrigin(columns: Int, rows: Int) -> GridPoint {
        guard let head = game.snake.first else { return GridPoint(x: 0, y: 0) }
        let desiredX = head.x - columns / 2
        let desiredY = head.y - rows / 2
        return GridPoint(
            x: min(max(0, desiredX), max(0, GameModel.columns - columns)),
            y: min(max(0, desiredY), max(0, GameModel.rows - rows))
        )
    }

    private func grid(cell: CGFloat, size: CGSize, camera: GridPoint, visibleColumns: Int, visibleRows: Int) -> some View {
        Canvas { context, _ in
            // 复古显像管内场与较窄的胡桃木边界。
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(hex: 0x04140C)))
            let boundaryColor = Color(hex: 0x3A1F16)
            let wall = max(7, cell * 0.42)
            if camera.y == 0 { context.fill(Path(CGRect(x: 0, y: 0, width: size.width, height: wall)), with: .color(boundaryColor)) }
            if camera.y + visibleRows >= GameModel.rows { context.fill(Path(CGRect(x: 0, y: size.height - wall, width: size.width, height: wall)), with: .color(boundaryColor)) }
            if camera.x == 0 { context.fill(Path(CGRect(x: 0, y: 0, width: wall, height: size.height)), with: .color(boundaryColor)) }
            if camera.x + visibleColumns >= GameModel.columns { context.fill(Path(CGRect(x: size.width - wall, y: 0, width: wall, height: size.height)), with: .color(boundaryColor)) }

            var boundaryPath = Path()
            if camera.y == 0 { boundaryPath.move(to: CGPoint(x: 0, y: wall)); boundaryPath.addLine(to: CGPoint(x: size.width, y: wall)) }
            if camera.y + visibleRows >= GameModel.rows { boundaryPath.move(to: CGPoint(x: 0, y: size.height - wall)); boundaryPath.addLine(to: CGPoint(x: size.width, y: size.height - wall)) }
            if camera.x == 0 { boundaryPath.move(to: CGPoint(x: wall, y: 0)); boundaryPath.addLine(to: CGPoint(x: wall, y: size.height)) }
            if camera.x + visibleColumns >= GameModel.columns { boundaryPath.move(to: CGPoint(x: size.width - wall, y: 0)); boundaryPath.addLine(to: CGPoint(x: size.width - wall, y: size.height)) }
            context.stroke(boundaryPath, with: .color(Color(hex: 0xD79A4E).opacity(0.72)), lineWidth: 1.5)

            var path = Path()
            for x in 1..<visibleColumns {
                let p = CGFloat(x) * cell
                path.move(to: CGPoint(x: p, y: 0)); path.addLine(to: CGPoint(x: p, y: size.height))
            }
            for y in 1..<visibleRows {
                let p = CGFloat(y) * cell
                path.move(to: CGPoint(x: 0, y: p)); path.addLine(to: CGPoint(x: size.width, y: p))
            }
            context.stroke(path, with: .color(Color(hex: 0x6DCB83).opacity(0.065)), lineWidth: 0.55)

            let outerBoundary = CGRect(x: 1, y: 1, width: size.width - 2, height: size.height - 2)
            context.stroke(Path(outerBoundary), with: .color(Color(hex: 0xD28D43).opacity(0.9)), lineWidth: 3)
        }
    }

    private func hazardLayer(cell: CGFloat, camera: GridPoint, visibleColumns: Int, visibleRows: Int) -> some View {
        Canvas { context, size in
            let viewport = CGRect(origin: .zero, size: size)
            for zone in game.hazardZones {
                let rect = CGRect(
                    x: CGFloat(zone.origin.x - camera.x) * cell,
                    y: CGFloat(zone.origin.y - camera.y) * cell,
                    width: cell * 4,
                    height: cell * 4
                )
                guard rect.intersects(viewport) else { continue }
                let clipped = rect.intersection(viewport)
                context.fill(Path(clipped), with: .color(Color(hex: 0xE33E35).opacity(0.38)))
                context.stroke(Path(rect), with: .color(Color(hex: 0xFF5A4F).opacity(0.95)), lineWidth: max(2, cell * 0.12))

                var stripes = Path()
                stride(from: rect.minX - rect.height, through: rect.maxX, by: max(6, cell * 0.55)).forEach { x in
                    stripes.move(to: CGPoint(x: x, y: rect.maxY))
                    stripes.addLine(to: CGPoint(x: x + rect.height, y: rect.minY))
                }
                context.drawLayer { layer in
                    layer.clip(to: Path(clipped))
                    layer.stroke(stripes, with: .color(.red.opacity(0.2)), lineWidth: max(2, cell * 0.14))
                }

                let seconds = game.hazardSecondsRemaining(zone)
                let label = Text("\(seconds)")
                    .font(.system(size: max(14, cell * 1.35), weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                context.draw(label, at: CGPoint(x: rect.midX, y: rect.midY), anchor: .center)
            }
        }
        .allowsHitTesting(false)
        .transaction { transaction in transaction.animation = nil }
    }

    private func snakeLayer(cell: CGFloat, camera: GridPoint, visibleColumns: Int, visibleRows: Int) -> some View {
        Canvas { context, _ in
            drawSnake(
                body: game.snake,
                headColor: Color(hex: playerSkin.headHex),
                bodyColor: Color(hex: playerSkin.bodyHex),
                outlineColor: Color(hex: 0x153923),
                name: playerID,
                isPlayer: true,
                podiumRank: playerPodiumRank,
                isInvincible: game.playerIsInvincible,
                hasSpawnGlow: game.playerHasRespawnGlow,
                cell: cell,
                camera: camera,
                visibleColumns: visibleColumns,
                visibleRows: visibleRows,
                context: &context
            )
        }
        .transaction { transaction in transaction.animation = nil }
    }

    private func computerSnakeLayer(cell: CGFloat, camera: GridPoint, visibleColumns: Int, visibleRows: Int) -> some View {
        Canvas { context, _ in
            for opponent in game.opponents where opponent.visibleAfter <= Date() {
                let palette = opponentPalette(opponent.style)
                drawSnake(
                    body: opponent.body,
                    headColor: palette.0,
                    bodyColor: palette.1,
                    outlineColor: Color(hex: 0x17110E),
                    name: opponent.name,
                    isPlayer: false,
                    podiumRank: opponentPodiumRank(opponent.id),
                    isInvincible: opponent.invincibleUntil > Date(),
                    hasSpawnGlow: false,
                    cell: cell,
                    camera: camera,
                    visibleColumns: visibleColumns,
                    visibleRows: visibleRows,
                    context: &context
                )
            }
        }
        .transaction { transaction in transaction.animation = nil }
    }

    private func drawSnake(
        body: [GridPoint],
        headColor: Color,
        bodyColor: Color,
        outlineColor: Color,
        name: String?,
        isPlayer: Bool,
        podiumRank: Int?,
        isInvincible: Bool,
        hasSpawnGlow: Bool,
        cell: CGFloat,
        camera: GridPoint,
        visibleColumns: Int,
        visibleRows: Int,
        context: inout GraphicsContext
    ) {
        for (index, segment) in body.enumerated().reversed() where isVisible(segment, camera: camera, columns: visibleColumns, rows: visibleRows) {
            let inset = cell * 0.10
            let rect = CGRect(
                x: CGFloat(segment.x - camera.x) * cell + inset,
                y: CGFloat(segment.y - camera.y) * cell + inset,
                width: cell - inset * 2,
                height: cell - inset * 2
            ).integral
            let cornerRadius = index == 0 ? rect.width * 0.42 : rect.width * 0.34
            let segmentPath = Path(roundedRect: rect, cornerRadius: cornerRadius)
            if hasSpawnGlow {
                context.drawLayer { glow in
                    glow.addFilter(.shadow(color: Color(hex: 0xB8FF88).opacity(0.95), radius: cell * 0.48))
                    glow.addFilter(.shadow(color: .white.opacity(0.7), radius: cell * 0.18))
                    glow.fill(segmentPath, with: .color(Color(hex: 0xDFFFF0).opacity(0.88)))
                }
            }
            context.fill(segmentPath, with: .color(index == 0 ? headColor : bodyColor))
            context.stroke(segmentPath, with: .color(outlineColor), lineWidth: 1)

            if index == 0 {
                let eyeSize = max(2, floor(cell * 0.16))
                let leftEye = CGRect(x: rect.minX + rect.width * 0.25, y: rect.minY + rect.height * 0.28, width: eyeSize, height: eyeSize).integral
                let rightEye = CGRect(x: rect.maxX - rect.width * 0.25 - eyeSize, y: rect.minY + rect.height * 0.28, width: eyeSize, height: eyeSize).integral
                context.fill(Path(ellipseIn: leftEye), with: .color(.white))
                context.fill(Path(ellipseIn: rightEye), with: .color(.white))
                context.fill(Path(ellipseIn: leftEye.insetBy(dx: max(1, eyeSize * 0.35), dy: max(1, eyeSize * 0.35))), with: .color(.black))
                context.fill(Path(ellipseIn: rightEye.insetBy(dx: max(1, eyeSize * 0.35), dy: max(1, eyeSize * 0.35))), with: .color(.black))

                if let name {
                    let fontSize = max(CGFloat(10), cell * 0.28)
                    let labelWidth = max(cell * 1.05, CGFloat(name.count) * fontSize * 0.76)
                    let labelHeight = fontSize * 1.35
                    let labelRect = CGRect(
                        x: rect.midX - labelWidth / 2,
                        y: rect.minY - cell * 0.72,
                        width: labelWidth,
                        height: labelHeight
                    ).integral
                    context.fill(Path(roundedRect: labelRect, cornerRadius: labelHeight * 0.35), with: .color(Color(hex: 0x120E0B).opacity(0.72)))
                    context.stroke(Path(roundedRect: labelRect, cornerRadius: labelHeight * 0.35), with: .color(Color(hex: 0xA9793F).opacity(0.75)), lineWidth: 1)
                    let text = Text(name)
                        .font(.system(size: fontSize, weight: .black, design: .monospaced))
                        .foregroundStyle(isPlayer ? Color(hex: 0xFFE071) : Color(hex: 0xF2DEB0))
                    context.draw(text, at: CGPoint(x: labelRect.midX, y: labelRect.midY), anchor: .center)
                }

                // 王冠最后绘制，避免被名称标签遮住。
                if let podiumRank {
                    drawPodiumCrown(rank: podiumRank, above: rect, cell: cell, context: &context)
                }

                if isInvincible {
                    let ring = rect.insetBy(dx: -cell * 0.16, dy: -cell * 0.16)
                    context.stroke(Path(ellipseIn: ring), with: .color(Color.white.opacity(0.8)), lineWidth: 2)
                }
            } else if index.isMultiple(of: 2) {
                let pip = CGRect(x: rect.midX - cell * 0.06, y: rect.midY - cell * 0.06, width: cell * 0.12, height: cell * 0.12).integral
                context.fill(Path(ellipseIn: pip), with: .color(Color.white.opacity(0.16)))
            }
        }
    }

    private struct PodiumSnake {
        let opponentID: UUID?
        let score: Int
        let stableOrder: Int
        let head: GridPoint?
    }

    private var podium: [PodiumSnake] {
        let player = PodiumSnake(opponentID: nil, score: game.score, stableOrder: 0, head: game.snake.first)
        let bots = game.opponents.enumerated().map { index, opponent in
            PodiumSnake(
                opponentID: opponent.id,
                score: opponent.score,
                stableOrder: index + 1,
                head: opponent.visibleAfter <= Date() ? opponent.body.first : nil
            )
        }
        return ([player] + bots).sorted {
            $0.score == $1.score ? $0.stableOrder < $1.stableOrder : $0.score > $1.score
        }
    }

    private var playerPodiumRank: Int? {
        guard let index = podium.prefix(3).firstIndex(where: { $0.opponentID == nil }) else { return nil }
        return index + 1
    }

    private func opponentPodiumRank(_ id: UUID) -> Int? {
        guard let index = podium.prefix(3).firstIndex(where: { $0.opponentID == id }) else { return nil }
        return index + 1
    }

    private func podiumColors(rank: Int) -> (fill: Color, outline: Color, jewel: Color) {
        switch rank {
        case 2: (Color(hex: 0xDDE5EA), Color(hex: 0x59656B), Color(hex: 0x5FB9D8))
        case 3: (Color(hex: 0xC98752), Color(hex: 0x60351F), Color(hex: 0xF0B45A))
        default: (Color(hex: 0xFFD85A), Color(hex: 0x6D3E16), Color(hex: 0xE85045))
        }
    }

    private func drawPodiumCrown(rank: Int, above head: CGRect, cell: CGFloat, context: inout GraphicsContext) {
        let colors = podiumColors(rank: rank)
        let width = max(21, cell * 1.28)
        let height = max(14, cell * 0.78)
        let nameFontSize = max(CGFloat(10), cell * 0.28)
        let nameLabelTop = head.minY - cell * 0.72 - nameFontSize * 1.35 / 2
        let baseY = nameLabelTop - cell * 0.14
        var crown = Path()
        crown.move(to: CGPoint(x: head.midX - width / 2, y: baseY))
        crown.addLine(to: CGPoint(x: head.midX - width * 0.43, y: baseY - height))
        crown.addLine(to: CGPoint(x: head.midX - width * 0.14, y: baseY - height * 0.48))
        crown.addLine(to: CGPoint(x: head.midX, y: baseY - height * 1.12))
        crown.addLine(to: CGPoint(x: head.midX + width * 0.14, y: baseY - height * 0.48))
        crown.addLine(to: CGPoint(x: head.midX + width * 0.43, y: baseY - height))
        crown.addLine(to: CGPoint(x: head.midX + width / 2, y: baseY))
        crown.closeSubpath()
        context.fill(crown, with: .color(colors.fill))
        context.stroke(crown, with: .color(colors.outline), lineWidth: 1.2)
        let jewel = CGRect(x: head.midX - cell * 0.07, y: baseY - height * 0.38, width: cell * 0.14, height: cell * 0.14)
        context.fill(Path(ellipseIn: jewel), with: .color(colors.jewel))
    }

    private func podiumIndicatorLayer(cell: CGFloat, size: CGSize, camera: GridPoint) -> some View {
        Canvas { context, _ in
            for (index, snake) in podium.prefix(3).enumerated() {
                guard let head = snake.head else { continue }
                let rank = index + 1
                let colors = podiumColors(rank: rank)
                let target = CGPoint(
                    x: (CGFloat(head.x - camera.x) + 0.5) * cell,
                    y: (CGFloat(head.y - camera.y) + 0.5) * cell
                )
                guard target.x < 0 || target.x > size.width || target.y < 0 || target.y > size.height else { continue }

                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                var dx = target.x - center.x
                var dy = target.y - center.y
                if abs(dx) < 0.01 && abs(dy) < 0.01 { dy = -1 }
                let edgeInset = max(22, cell * 1.4) + CGFloat(index) * max(17, cell * 1.05)
                let halfWidth = max(1, size.width / 2 - edgeInset)
                let halfHeight = max(1, size.height / 2 - edgeInset)
                let scaleX = abs(dx) > 0.001 ? halfWidth / abs(dx) : .greatestFiniteMagnitude
                let scaleY = abs(dy) > 0.001 ? halfHeight / abs(dy) : .greatestFiniteMagnitude
                let scale = min(scaleX, scaleY)
                let marker = CGPoint(x: center.x + dx * scale, y: center.y + dy * scale)

                var towardX = target.x - marker.x
                var towardY = target.y - marker.y
                let length = max(0.001, hypot(towardX, towardY))
                towardX /= length
                towardY /= length
                let sideX = -towardY
                let sideY = towardX
                let arrowLength = max(24, cell * 1.65)
                let arrowWidth = max(19, cell * 1.18)

                var arrow = Path()
                arrow.move(to: CGPoint(x: marker.x + towardX * arrowLength * 0.55, y: marker.y + towardY * arrowLength * 0.55))
                arrow.addLine(to: CGPoint(x: marker.x - towardX * arrowLength * 0.45 + sideX * arrowWidth * 0.5, y: marker.y - towardY * arrowLength * 0.45 + sideY * arrowWidth * 0.5))
                arrow.addLine(to: CGPoint(x: marker.x - towardX * arrowLength * 0.45 - sideX * arrowWidth * 0.5, y: marker.y - towardY * arrowLength * 0.45 - sideY * arrowWidth * 0.5))
                arrow.closeSubpath()
                context.fill(arrow, with: .color(colors.fill))
                context.stroke(arrow, with: .color(colors.outline), lineWidth: 2)

                let badgeSize = max(28, cell * 1.8)
                let badge = CGRect(x: marker.x - badgeSize / 2, y: marker.y - badgeSize / 2, width: badgeSize, height: badgeSize)
                context.stroke(Path(ellipseIn: badge), with: .color(colors.fill.opacity(0.55)), lineWidth: 2)
                context.draw(
                    Text("#\(rank)").font(.system(size: max(9, cell * 0.55), weight: .black, design: .monospaced)).foregroundStyle(colors.fill),
                    at: CGPoint(x: marker.x, y: marker.y - badgeSize * 0.72),
                    anchor: .center
                )
            }
        }
        .allowsHitTesting(false)
        .transaction { transaction in transaction.animation = nil }
    }

    private func eye(size: CGFloat) -> some View {
        Circle()
            .fill(.white)
            .frame(width: size, height: size)
            .overlay(Circle().fill(.black.opacity(0.8)).frame(width: size * 0.48, height: size * 0.48))
    }

    private func opponentNameLabel(_ name: String, cell: CGFloat) -> some View {
        let fontSize = max(CGFloat(7), cell * 0.2)
        return Text(name)
            .font(.system(size: fontSize, weight: .bold, design: .monospaced))
            .foregroundStyle(Color(hex: 0xF2DEB0))
            .lineLimit(1)
            .padding(.horizontal, 5)
            .padding(.vertical, 1.5)
            .background(Color(hex: 0x120E0B).opacity(0.88), in: RoundedRectangle(cornerRadius: 3))
            .overlay(RoundedRectangle(cornerRadius: 3).stroke(Color(hex: 0xA9793F).opacity(0.7), lineWidth: 1))
            .fixedSize()
            .offset(y: -cell * 0.72)
    }

    private func foodLayer(cell: CGFloat, camera: GridPoint, visibleColumns: Int, visibleRows: Int) -> some View {
        Canvas { context, _ in
            let scale = game.foodVisualScale
            for food in game.foods where isVisible(food.point, camera: camera, columns: visibleColumns, rows: visibleRows) {
                let x = CGFloat(food.point.x - camera.x) * cell
                let y = CGFloat(food.point.y - camera.y) * cell

                switch food.kind {
                case .normal:
                    let foodSize = cell * 0.42 * scale
                    let outline = CGRect(
                        x: x + cell * 0.5 - foodSize / 2,
                        y: y + cell * 0.5 - foodSize / 2,
                        width: foodSize,
                        height: foodSize
                    )
                    let core = outline.insetBy(dx: max(1, floor(cell * 0.08)), dy: max(1, floor(cell * 0.08)))
                    let leaf = CGRect(
                        x: outline.midX + foodSize * 0.08,
                        y: outline.minY - cell * 0.08,
                        width: cell * 0.12 * scale,
                        height: cell * 0.10 * scale
                    )

                    // 低残影食物：小、实心、低对比、无半透明高光，地图移动时不再满屏发虚。
                    context.fill(Path(outline), with: .color(Color(hex: 0x1D160D)))
                    context.fill(Path(core), with: .color(Color(hex: 0xC98745)))
                    context.fill(Path(leaf), with: .color(Color(hex: 0x6FA65F)))

                case .debris(let colorHex, _):
                    // 蛇死亡后留下原色苹果；双倍状态仍限制在格子内，避免相邻苹果穿模。
                    let debrisSize = min(cell * 0.92, cell * 0.68 * scale)
                    let appleRect = CGRect(
                        x: x + cell * 0.5 - debrisSize / 2,
                        y: y + cell * 0.5 - debrisSize / 2,
                        width: debrisSize,
                        height: debrisSize
                    ).integral
                    let bodyTop = appleRect.minY + appleRect.height * 0.24
                    var apple = Path()
                    apple.move(to: CGPoint(x: appleRect.midX, y: bodyTop + appleRect.height * 0.08))
                    apple.addCurve(
                        to: CGPoint(x: appleRect.minX + appleRect.width * 0.08, y: appleRect.midY),
                        control1: CGPoint(x: appleRect.midX - appleRect.width * 0.18, y: bodyTop - appleRect.height * 0.10),
                        control2: CGPoint(x: appleRect.minX, y: bodyTop + appleRect.height * 0.08)
                    )
                    apple.addCurve(
                        to: CGPoint(x: appleRect.midX, y: appleRect.maxY),
                        control1: CGPoint(x: appleRect.minX, y: appleRect.maxY - appleRect.height * 0.18),
                        control2: CGPoint(x: appleRect.midX - appleRect.width * 0.22, y: appleRect.maxY)
                    )
                    apple.addCurve(
                        to: CGPoint(x: appleRect.maxX - appleRect.width * 0.08, y: appleRect.midY),
                        control1: CGPoint(x: appleRect.midX + appleRect.width * 0.22, y: appleRect.maxY),
                        control2: CGPoint(x: appleRect.maxX, y: appleRect.maxY - appleRect.height * 0.18)
                    )
                    apple.addCurve(
                        to: CGPoint(x: appleRect.midX, y: bodyTop + appleRect.height * 0.08),
                        control1: CGPoint(x: appleRect.maxX, y: bodyTop + appleRect.height * 0.08),
                        control2: CGPoint(x: appleRect.midX + appleRect.width * 0.18, y: bodyTop - appleRect.height * 0.10)
                    )
                    apple.closeSubpath()
                    context.fill(apple, with: .color(Color(hex: UInt32(colorHex))))
                    context.stroke(apple, with: .color(Color(hex: 0x1D160D)), lineWidth: 1.2)

                    let stem = CGRect(x: appleRect.midX - appleRect.width * 0.035, y: appleRect.minY + appleRect.height * 0.05, width: appleRect.width * 0.07, height: appleRect.height * 0.25)
                    context.fill(Path(roundedRect: stem, cornerRadius: stem.width * 0.4), with: .color(Color(hex: 0x654221)))
                    let leaf = CGRect(x: appleRect.midX + appleRect.width * 0.02, y: appleRect.minY + appleRect.height * 0.06, width: appleRect.width * 0.30, height: appleRect.height * 0.15)
                    context.fill(Path(ellipseIn: leaf), with: .color(Color(hex: 0x75A85D)))
                    let highlight = CGRect(x: appleRect.minX + appleRect.width * 0.22, y: bodyTop + appleRect.height * 0.15, width: appleRect.width * 0.13, height: appleRect.height * 0.18)
                    context.fill(Path(ellipseIn: highlight), with: .color(Color.white.opacity(0.26)))
                }
            }
        }
        .transaction { transaction in transaction.animation = nil }
    }

    private func powerUpLayer(cell: CGFloat, camera: GridPoint, visibleColumns: Int, visibleRows: Int) -> some View {
        Canvas { context, _ in
            for item in game.powerUps where isVisible(item.point, camera: camera, columns: visibleColumns, rows: visibleRows) {
                let center = CGPoint(
                    x: (CGFloat(item.point.x - camera.x) + 0.5) * cell,
                    y: (CGFloat(item.point.y - camera.y) + 0.5) * cell
                )
                let size = max(16, cell * 1.05)
                let rect = CGRect(x: center.x - size / 2, y: center.y - size / 2, width: size, height: size)

                switch item.kind {
                case .shield:
                    var shield = Path()
                    shield.move(to: CGPoint(x: rect.midX, y: rect.minY))
                    shield.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + rect.height * 0.22))
                    shield.addLine(to: CGPoint(x: rect.maxX - rect.width * 0.12, y: rect.maxY - rect.height * 0.22))
                    shield.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
                    shield.addLine(to: CGPoint(x: rect.minX + rect.width * 0.12, y: rect.maxY - rect.height * 0.22))
                    shield.addLine(to: CGPoint(x: rect.minX, y: rect.minY + rect.height * 0.22))
                    shield.closeSubpath()
                    context.fill(shield, with: .color(Color(hex: 0x5ED9E8)))
                    context.stroke(shield, with: .color(.white), lineWidth: 2)
                    context.draw(Text("✦").font(.system(size: size * 0.48, weight: .black)).foregroundStyle(.white), at: center, anchor: .center)
                case .doubleFood:
                    let token = Path(roundedRect: rect, cornerRadius: size * 0.28)
                    context.fill(token, with: .color(Color(hex: 0xE85D48)))
                    context.stroke(token, with: .color(Color(hex: 0xFFD765)), lineWidth: 2)
                    context.draw(Text("×2").font(.system(size: size * 0.42, weight: .black, design: .monospaced)).foregroundStyle(Color(hex: 0xFFF0B0)), at: center, anchor: .center)
                }
            }
        }
        .allowsHitTesting(false)
        .transaction { transaction in transaction.animation = nil }
    }

    private func isVisible(_ point: GridPoint, camera: GridPoint, columns: Int, rows: Int) -> Bool {
        point.x >= camera.x - 1 && point.x <= camera.x + columns &&
        point.y >= camera.y - 1 && point.y <= camera.y + rows
    }

    private func opponentPalette(_ style: Int) -> (Color, Color) {
        switch style % 9 {
        case 0: (Color(hex: 0xD47A4C), Color(hex: 0x913F35))
        case 1: (Color(hex: 0x9B72B0), Color(hex: 0x654671))
        case 2: (Color(hex: 0xD2B45E), Color(hex: 0x9A713C))
        case 3: (Color(hex: 0x72AE72), Color(hex: 0x416E4D))
        case 4: (Color(hex: 0x668CAB), Color(hex: 0x405A78))
        case 5: (Color(hex: 0xC85A52), Color(hex: 0x883B35))
        case 6: (Color(hex: 0xA9B965), Color(hex: 0x6E7D45))
        case 7: (Color(hex: 0x9B6C9C), Color(hex: 0x674969))
        default: (Color(hex: 0x65A4A0), Color(hex: 0x3E6E6C))
        }
    }

    @ViewBuilder private var overlay: some View {
        if game.state != .running {
            ZStack {
                Rectangle().fill(.black.opacity(game.state == .ready ? 0.25 : 0.5)).background(.ultraThinMaterial.opacity(0.35))
                VStack(spacing: 13) {
                    Image(systemName: overlayIcon).font(.system(size: 38, weight: .light)).foregroundStyle(Color(hex: 0xF0BD5E)).shadow(color: .orange.opacity(0.7), radius: 9)
                    Text(overlayTitle).font(.system(size: 28, weight: .black, design: .rounded)).tracking(1).foregroundStyle(.white)
                    Text(overlaySubtitle).font(.system(size: 13, weight: .medium)).foregroundStyle(.white.opacity(0.52))
                    if game.state == .respawning {
                        ProgressView().controlSize(.small).tint(.cyan).padding(.top, 5)
                    } else {
                        Button(overlayButtonTitle) { game.startOrPause() }
                            .buttonStyle(NeonButtonStyle()).padding(.top, 5)
                    }
                }
            }
            .transition(.opacity)
        }
    }

    private var overlayIcon: String {
        switch game.state { case .ready: "sparkles"; case .paused: "pause.circle"; case .respawning: "wand.and.stars"; case .respawnReady: "heart.circle.fill"; case .gameOver: "bolt.slash"; case .running: "" }
    }
    private var overlayTitle: String {
        switch game.state { case .ready: "挑战电脑"; case .paused: "暂停中"; case .respawning: "光轨重组中"; case .respawnReady: "重生准备完毕"; case .gameOver: resultTitle; case .running: "" }
    }
    private var overlaySubtitle: String {
        switch game.state { case .ready: "死亡会化作食物，重生后获得 3 秒无敌"; case .paused: "喘口气，蛇群也会等你"; case .respawning: "正在重组身体，请稍候"; case .respawnReady: "点击开始或按空格，3 秒无敌随即生效"; case .gameOver: "你 \(game.score)  ·  \(game.computerScore) 电脑"; case .running: "" }
    }

    private var overlayButtonTitle: String {
        switch game.state {
        case .respawnReady: "重新出发"
        case .paused: "继续游戏"
        case .gameOver: "再来一局"
        default: "开始游戏"
        }
    }

    private var resultTitle: String {
        switch game.matchResult {
        case .playerWon: "你赢了！"
        case .computerWon: "电脑获胜"
        case .draw: "平局"
        case .none: "对局结束"
        }
    }
}

private struct NeonButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .black, design: .monospaced))
            .foregroundStyle(Color(hex: 0x241307))
            .padding(.horizontal, 18).padding(.vertical, 10)
            .background(LinearGradient(colors: [Color(hex: 0xFFE082), Color(hex: 0xD78A35)], startPoint: .top, endPoint: .bottom), in: RoundedRectangle(cornerRadius: 4))
            .overlay(RoundedRectangle(cornerRadius: 4).stroke(Color(hex: 0xFFF0B0), lineWidth: 2))
            .shadow(color: .orange.opacity(configuration.isPressed ? 0.25 : 0.55), radius: configuration.isPressed ? 3 : 8, y: 3)
            .offset(y: configuration.isPressed ? 2 : 0)
    }
}

private struct KeyCaptureView: NSViewRepresentable {
    let enabled: Bool
    let onKeyDown: (NSEvent) -> Void
    let onKeyUp: (NSEvent) -> Void
    func makeNSView(context: Context) -> KeyView {
        let view = KeyView(); view.enabled = enabled; view.onKeyDown = onKeyDown; view.onKeyUp = onKeyUp; return view
    }
    func updateNSView(_ nsView: KeyView, context: Context) {
        nsView.enabled = enabled
        nsView.onKeyDown = onKeyDown; nsView.onKeyUp = onKeyUp
        if enabled {
            DispatchQueue.main.async { nsView.window?.makeFirstResponder(nsView) }
        }
    }

    final class KeyView: NSView {
        var enabled = true
        var onKeyDown: ((NSEvent) -> Void)?
        var onKeyUp: ((NSEvent) -> Void)?
        override var acceptsFirstResponder: Bool { true }
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if enabled { window?.makeFirstResponder(self) }
        }
        override func keyDown(with event: NSEvent) { onKeyDown?(event) }
        override func keyUp(with event: NSEvent) { onKeyUp?(event) }
    }
}

private extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xff) / 255, green: Double((hex >> 8) & 0xff) / 255, blue: Double(hex & 0xff) / 255)
    }
}
