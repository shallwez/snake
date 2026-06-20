import SwiftUI
import AppKit

struct ContentView: View {
    @StateObject private var game = GameModel()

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

            GameBoard(game: game)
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
                Leaderboard(game: game)
                    .frame(maxWidth: .infinity)
                footer
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color(hex: 0x17110E).opacity(0.94), in: RoundedRectangle(cornerRadius: 6))
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color(hex: 0x8C6336).opacity(0.7)))
            }
            .padding(.horizontal, Layout.sidePadding)
            .padding(.vertical, Layout.verticalPadding)

            KeyCaptureView(
                onKeyDown: { event in handleKey(event, isDown: true) },
                onKeyUp: { event in handleKey(event, isDown: false) }
            )
                .frame(width: 1, height: 1)
        }
        .onReceive(NotificationCenter.default.publisher(for: .toggleGame)) { _ in game.startOrPause() }
        .onReceive(NotificationCenter.default.publisher(for: .restartGame)) { _ in game.restart() }
        .onAppear { AudioManager.shared.startMusic() }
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
            Text("空格暂停")
            Text("·")
            Text("⌘R 重开")
            Spacer()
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
        } else if isDown, event.charactersIgnoringModifiers == " ", !event.isARepeat {
            game.startOrPause()
        }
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

    private struct Entry: Identifiable {
        let id: String
        let name: String
        let score: Int
        let style: Int?
        let isPlayer: Bool
    }

    private var entries: [Entry] {
        let player = Entry(id: "player", name: "你", score: game.score, style: nil, isPlayer: true)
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
                Text("10 位选手 · 实时积分").font(.system(size: 10, weight: .bold)).foregroundStyle(.white.opacity(0.3))
            }

            HStack(spacing: 7) {
                ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 5) {
                            Text("#\(index + 1)")
                                .font(.system(size: 9, weight: .black, design: .monospaced))
                                .foregroundStyle(index < 3 ? .yellow : .white.opacity(0.3))
                            Circle()
                                .fill(entry.isPlayer ? Color.cyan : botColor(entry.style ?? 0))
                                .frame(width: 6, height: 6)
                            Text(entry.name)
                                .font(.system(size: 11, weight: entry.isPlayer ? .bold : .medium, design: .monospaced))
                                .foregroundStyle(entry.isPlayer ? .cyan : .white.opacity(0.72))
                                .lineLimit(1)
                        }
                        Text(entry.score.formatted())
                            .font(.system(size: 15, weight: .black, design: .monospaced))
                            .monospacedDigit()
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(entry.isPlayer ? Color(hex: 0x2D6548).opacity(0.55) : Color(hex: 0x241A13).opacity(0.72), in: RoundedRectangle(cornerRadius: 3))
                    .overlay(RoundedRectangle(cornerRadius: 3).stroke(index < 3 ? Color(hex: 0xB9823D).opacity(0.6) : .white.opacity(0.06)))
                }
            }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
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
            let camera = cameraOrigin(columns: visibleColumns, rows: visibleRows)

            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color(hex: 0x020C08).opacity(0.98))
                ZStack {
                    grid(cell: cell, size: viewportSize, camera: camera, visibleColumns: visibleColumns, visibleRows: visibleRows)
                    snakeLayer(cell: cell, camera: camera, visibleColumns: visibleColumns, visibleRows: visibleRows)
                    computerSnakeLayer(cell: cell, camera: camera, visibleColumns: visibleColumns, visibleRows: visibleRows)
                    foodLayer(cell: cell, camera: camera, visibleColumns: visibleColumns, visibleRows: visibleRows)
                }
                .frame(width: viewportSize.width, height: viewportSize.height, alignment: .topLeading)
                .transaction { transaction in transaction.animation = nil }
                overlay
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

    private func cameraOrigin(columns: Int, rows: Int) -> GridPoint {
        guard let head = game.snake.first else { return GridPoint(x: 0, y: 0) }
        let desiredX = head.x - columns / 2
        let desiredY = head.y - rows / 2
        return GridPoint(
            x: min(max(0, desiredX), GameModel.columns - columns),
            y: min(max(0, desiredY), GameModel.rows - rows)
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

    private func snakeLayer(cell: CGFloat, camera: GridPoint, visibleColumns: Int, visibleRows: Int) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(Array(game.snake.enumerated()).filter { isVisible($0.element, camera: camera, columns: visibleColumns, rows: visibleRows) }, id: \.offset) { index, segment in
                let inset = cell * 0.12
                RoundedRectangle(cornerRadius: index == 0 ? cell * 0.16 : cell * 0.08)
                    .fill(LinearGradient(colors: index == 0 ? [Color(hex: 0xE8FFAA), Color(hex: 0x65D680)] : [Color(hex: 0x55C977), Color(hex: 0x1C8052)], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: cell - inset * 2, height: cell - inset * 2)
                    .overlay(RoundedRectangle(cornerRadius: index == 0 ? cell * 0.16 : cell * 0.08).stroke(Color(hex: 0x173B27).opacity(0.85), lineWidth: 1))
                    .overlay {
                        ZStack {
                            if index == 0 {
                                HStack(spacing: cell * 0.13) {
                                    eye(size: cell * 0.16)
                                    eye(size: cell * 0.16)
                                }
                                Image(systemName: "crown.fill")
                                    .font(.system(size: cell * 0.28, weight: .bold))
                                    .foregroundStyle(.yellow)
                                    .offset(y: -cell * 0.48)
                                if game.playerIsInvincible {
                                    Circle()
                                        .stroke(.white.opacity(0.9), lineWidth: 2)
                                        .frame(width: cell * 1.32, height: cell * 1.32)
                                }
                            } else {
                                Circle()
                                    .fill(.white.opacity(index.isMultiple(of: 2) ? 0.2 : 0.1))
                                    .frame(width: cell * 0.24, height: cell * 0.24)
                            }
                        }
                    }
                    .offset(x: CGFloat(segment.x - camera.x) * cell + inset, y: CGFloat(segment.y - camera.y) * cell + inset)
                    .zIndex(Double(game.snake.count - index))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func computerSnakeLayer(cell: CGFloat, camera: GridPoint, visibleColumns: Int, visibleRows: Int) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(game.opponents) { opponent in
                if opponent.visibleAfter <= Date() {
                    ForEach(Array(opponent.body.enumerated()).filter { isVisible($0.element, camera: camera, columns: visibleColumns, rows: visibleRows) }, id: \.offset) { index, segment in
                    let inset = cell * 0.12
                    let palette = opponentPalette(opponent.style)
                    RoundedRectangle(cornerRadius: index == 0 ? cell * 0.16 : cell * 0.08)
                        .fill(LinearGradient(colors: index == 0 ? [.white, palette.0] : [palette.0, palette.1], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: cell - inset * 2, height: cell - inset * 2)
                        .overlay(RoundedRectangle(cornerRadius: index == 0 ? cell * 0.16 : cell * 0.08).stroke(.black.opacity(0.42), lineWidth: 1))
                        .overlay {
                            if index == 0 {
                                ZStack {
                                    HStack(spacing: cell * 0.12) {
                                        eye(size: cell * 0.15)
                                        eye(size: cell * 0.15)
                                    }
                                    opponentNameLabel(opponent.name, cell: cell)
                                    if opponent.invincibleUntil > Date() {
                                        Circle()
                                            .stroke(.white.opacity(0.9), lineWidth: 2)
                                            .frame(width: cell * 1.32, height: cell * 1.32)
                                    }
                                }
                            } else {
                                Circle()
                                    .fill(.white.opacity(index.isMultiple(of: 2) ? 0.18 : 0.08))
                                    .frame(width: cell * 0.23, height: cell * 0.23)
                            }
                        }
                        .offset(x: CGFloat(segment.x - camera.x) * cell + inset, y: CGFloat(segment.y - camera.y) * cell + inset)
                        .zIndex(Double(opponent.body.count - index))
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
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
            for food in game.foods where isVisible(food, camera: camera, columns: visibleColumns, rows: visibleRows) {
                let x = CGFloat(food.x - camera.x) * cell
                let y = CGFloat(food.y - camera.y) * cell
                let unit = max(1, floor(cell / 8))
                let apple = CGRect(
                    x: x + cell * 0.25,
                    y: y + cell * 0.36,
                    width: cell * 0.5,
                    height: cell * 0.34
                )
                let highlight = CGRect(
                    x: apple.minX + apple.width * 0.12,
                    y: apple.minY + apple.height * 0.16,
                    width: max(unit, apple.width * 0.22),
                    height: max(unit, apple.height * 0.26)
                )
                let rightHalf = CGRect(
                    x: apple.midX,
                    y: apple.minY,
                    width: apple.width / 2,
                    height: apple.height
                )
                let stem = CGRect(
                    x: x + cell * 0.49,
                    y: y + cell * 0.22,
                    width: max(unit, cell * 0.08),
                    height: cell * 0.18
                )
                let leaf = CGRect(
                    x: x + cell * 0.56,
                    y: y + cell * 0.24,
                    width: cell * 0.17,
                    height: cell * 0.11
                )

                // 清爽像素食物：不用 blur，避免镜头移动时出现半透明拖影。
                context.fill(Path(apple), with: .color(Color(hex: 0xFF684C)))
                context.fill(Path(rightHalf), with: .color(Color(hex: 0xD94A3C).opacity(0.92)))
                context.fill(Path(highlight), with: .color(Color(hex: 0xFFE074).opacity(0.95)))
                context.fill(Path(stem), with: .color(Color(hex: 0xA46A31)))
                context.fill(Path(leaf), with: .color(Color(hex: 0x79D66F)))
            }
        }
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
    let onKeyDown: (NSEvent) -> Void
    let onKeyUp: (NSEvent) -> Void
    func makeNSView(context: Context) -> KeyView {
        let view = KeyView(); view.onKeyDown = onKeyDown; view.onKeyUp = onKeyUp; return view
    }
    func updateNSView(_ nsView: KeyView, context: Context) {
        nsView.onKeyDown = onKeyDown; nsView.onKeyUp = onKeyUp
        DispatchQueue.main.async { nsView.window?.makeFirstResponder(nsView) }
    }

    final class KeyView: NSView {
        var onKeyDown: ((NSEvent) -> Void)?
        var onKeyUp: ((NSEvent) -> Void)?
        override var acceptsFirstResponder: Bool { true }
        override func viewDidMoveToWindow() { super.viewDidMoveToWindow(); window?.makeFirstResponder(self) }
        override func keyDown(with event: NSEvent) { onKeyDown?(event) }
        override func keyUp(with event: NSEvent) { onKeyUp?(event) }
    }
}

private extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xff) / 255, green: Double((hex >> 8) & 0xff) / 255, blue: Double(hex & 0xff) / 255)
    }
}
