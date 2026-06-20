import SwiftUI

struct GridPoint: Hashable {
    var x: Int
    var y: Int
}

enum Direction: CaseIterable {
    case up, down, left, right

    var delta: GridPoint {
        switch self {
        case .up: GridPoint(x: 0, y: -1)
        case .down: GridPoint(x: 0, y: 1)
        case .left: GridPoint(x: -1, y: 0)
        case .right: GridPoint(x: 1, y: 0)
        }
    }

    func isOpposite(to other: Direction) -> Bool {
        (self == .up && other == .down) || (self == .down && other == .up) ||
        (self == .left && other == .right) || (self == .right && other == .left)
    }
}

enum GameState: Equatable { case ready, running, paused, respawning, respawnReady, gameOver }
enum MatchResult: Equatable { case none, playerWon, computerWon, draw }

enum Difficulty: String, CaseIterable, Identifiable {
    case relaxed = "悠闲", classic = "经典", turbo = "极速"
    var id: String { rawValue }
    var interval: TimeInterval {
        switch self { case .relaxed: 0.10; case .classic: 0.06; case .turbo: 0.04 }
    }

}

struct OpponentSnake: Identifiable {
    let id = UUID()
    let name: String
    var body: [GridPoint]
    var direction: Direction
    var score = 0
    let style: Int
    var invincibleUntil = Date.distantPast
    var visibleAfter = Date.distantPast
}

@MainActor
final class GameModel: ObservableObject {
    static let columns = 120
    static let rows = 86
    static let viewportColumns = 64
    static let viewportRows = 32
    static let foodCount = 48

    @Published private(set) var snake: [GridPoint] = []
    @Published private(set) var opponents: [OpponentSnake] = []
    @Published private(set) var foods: [GridPoint] = []
    @Published private(set) var score = 0
    @Published private(set) var highScore: Int
    @Published private(set) var state: GameState = .ready
    @Published private(set) var matchResult: MatchResult = .none
    @Published var difficulty: Difficulty = .classic { didSet { if state != .running { rebuildTimer() } } }

    var computerScore: Int { opponents.reduce(0) { $0 + $1.score } }
    var playerIsInvincible: Bool { Date() < playerInvincibleUntil }

    private var direction: Direction = .right
    private var queuedDirection: Direction = .right
    private var heldDirection: Direction?
    private var playerInvincibleUntil = Date.distantPast
    private var timer: Timer?

    init() {
        highScore = UserDefaults.standard.integer(forKey: "NeonSnakeHighScore")
        resetBoard()
        rebuildTimer()
    }

    func startOrPause() {
        switch state {
        case .ready: state = .running
        case .running: state = .paused
        case .paused: state = .running
        case .respawning: break
        case .respawnReady:
            playerInvincibleUntil = Date().addingTimeInterval(3)
            state = .running
        case .gameOver: restart()
        }
    }

    func restart() { resetBoard(); state = .running }

    func steer(_ newDirection: Direction) {
        guard !newDirection.isOpposite(to: direction) else { return }
        queuedDirection = newDirection
        if state == .ready { state = .running }
    }

    func press(_ newDirection: Direction) {
        heldDirection = newDirection
        steer(newDirection)
    }

    func release(_ releasedDirection: Direction) {
        if heldDirection == releasedDirection { heldDirection = nil }
    }

    private func resetBoard() {
        let names = [
            "像素狐", "闪电丸", "夜行者", "小橘子", "量子猫", "霓虹鲸",
            "薄荷糖", "红烧云", "宇宙鸭", "泡泡龙", "月光号", "蓝莓派",
            "火箭兔", "赛博熊", "芒果冰", "迷路星", "电波酱", "风暴眼"
        ].shuffled()
        snake = line(head: GridPoint(x: 8, y: Self.rows - 8), direction: .right)
        opponents = [
            makeOpponent(name: names[0], x: Self.columns - 8, y: 8, direction: .left, style: 0),
            makeOpponent(name: names[1], x: Self.columns - 8, y: Self.rows / 2, direction: .left, style: 1),
            makeOpponent(name: names[2], x: Self.columns - 8, y: Self.rows - 8, direction: .left, style: 2),
            makeOpponent(name: names[3], x: 8, y: 8, direction: .right, style: 3),
            makeOpponent(name: names[4], x: 8, y: Self.rows / 2, direction: .right, style: 4),
            makeOpponent(name: names[5], x: Self.columns / 3, y: 8, direction: .down, style: 5),
            makeOpponent(name: names[6], x: Self.columns * 2 / 3, y: Self.rows - 8, direction: .up, style: 6),
            makeOpponent(name: names[7], x: Self.columns / 3, y: Self.rows * 2 / 3, direction: .up, style: 7),
            makeOpponent(name: names[8], x: Self.columns * 2 / 3, y: Self.rows / 3, direction: .down, style: 8)
        ]
        direction = .right
        queuedDirection = .right
        heldDirection = nil
        score = 0
        matchResult = .none
        playerInvincibleUntil = .distantPast
        foods = []
        refillFoods()
    }

    private func line(head: GridPoint, direction: Direction) -> [GridPoint] {
        let d = direction.delta
        return (0..<4).map { GridPoint(x: head.x - d.x * $0, y: head.y - d.y * $0) }
    }

    private func makeOpponent(name: String, x: Int, y: Int, direction: Direction, style: Int) -> OpponentSnake {
        OpponentSnake(name: name, body: line(head: GridPoint(x: x, y: y), direction: direction), direction: direction, style: style)
    }

    private func rebuildTimer() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: difficulty.interval, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
        timer?.tolerance = difficulty.interval * 0.05
        if let timer { RunLoop.main.add(timer, forMode: .common) }
    }

    private func tick() {
        guard state == .running, let playerHead = snake.first else { return }
        if let heldDirection, !heldDirection.isOpposite(to: direction) {
            queuedDirection = heldDirection
        }
        direction = queuedDirection

        var nextPlayer = moved(playerHead, direction)
        if playerIsInvincible { nextPlayer = wrapped(nextPlayer) }
        let nextDirections = opponents.map { chooseDirection(for: $0) }
        let nextOpponents = zip(opponents, nextDirections).map { opponent, nextDirection in
            let point = moved(opponent.body[0], nextDirection)
            return Date() < opponent.invincibleUntil ? wrapped(point) : point
        }
        let activeOpponents = opponents.map { Date() >= $0.visibleAfter }
        let allNext = [nextPlayer] + nextOpponents.enumerated().compactMap { activeOpponents[$0.offset] ? $0.element : nil }

        let playerEating = foods.contains(nextPlayer)
        let opponentEating = nextOpponents.enumerated().map { activeOpponents[$0.offset] && foods.contains($0.element) }
        let playerBody = playerEating ? snake : Array(snake.dropLast())
        let opponentBodies = opponents.enumerated().map { index, opponent in
            activeOpponents[index] ? (opponentEating[index] ? opponent.body : Array(opponent.body.dropLast())) : []
        }

        let duplicateHeads = Dictionary(grouping: allNext, by: { $0 }).filter { $0.value.count > 1 }.keys
        let playerCrashed = !playerIsInvincible && (isOutside(nextPlayer) ||
            opponentBodies.contains(where: { $0.contains(nextPlayer) }) || duplicateHeads.contains(nextPlayer))

        var crashedOpponents = Set<Int>()
        for index in opponents.indices {
            let next = nextOpponents[index]
            if !activeOpponents[index] { continue }
            let hitsPlayer = playerBody.contains(next)
            let hitsOther = opponentBodies.enumerated().contains { otherIndex, body in otherIndex != index && body.contains(next) }
            let isInvincible = Date() < opponents[index].invincibleUntil
            if !isInvincible && (isOutside(next) || hitsPlayer || hitsOther || duplicateHeads.contains(next)) {
                crashedOpponents.insert(index)
            }
        }

        if playerCrashed {
            scatterFood(from: snake)
            beginPlayerRespawn()
            AudioManager.shared.play(.crash)
        } else {
            snake.insert(nextPlayer, at: 0)
            if playerEating {
                score += 10; foods.removeAll { $0 == nextPlayer }; updateHighScore()
                AudioManager.shared.play(.eat)
            } else { snake.removeLast() }
        }

        var updatedOpponents: [OpponentSnake] = []
        for index in opponents.indices {
            var opponent = opponents[index]
            if crashedOpponents.contains(index) {
                scatterFood(from: opponent.body)
                opponent.body = safeSpawn(direction: opponent.direction)
                opponent.visibleAfter = Date().addingTimeInterval(1.6)
                opponent.invincibleUntil = opponent.visibleAfter.addingTimeInterval(3)
                foods.removeAll { opponent.body.contains($0) }
                updatedOpponents.append(opponent)
                continue
            }
            opponent.direction = nextDirections[index]
            opponent.body.insert(nextOpponents[index], at: 0)
            if opponentEating[index] {
                opponent.score += 10; foods.removeAll { $0 == nextOpponents[index] }
            } else { opponent.body.removeLast() }
            updatedOpponents.append(opponent)
        }
        opponents = updatedOpponents
        refillFoods()
    }

    private func respawnPlayer() {
        direction = .right
        queuedDirection = .right
        heldDirection = nil
        snake = safeSpawn(direction: .right)
        playerInvincibleUntil = .distantPast
        foods.removeAll { snake.contains($0) }
    }

    private func beginPlayerRespawn() {
        snake = []
        state = .respawning
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(1_600))
            guard let self, self.state == .respawning else { return }
            self.respawnPlayer()
            self.state = .respawnReady
            AudioManager.shared.play(.respawn)
        }
    }

    private func scatterFood(from body: [GridPoint]) {
        for point in body where !foods.contains(point) { foods.append(point) }
    }

    private func safeSpawn(direction: Direction) -> [GridPoint] {
        let occupied = Set(snake + opponents.flatMap(\.body))
        for _ in 0..<200 {
            let head = GridPoint(x: Int.random(in: 4..<(Self.columns - 4)), y: Int.random(in: 4..<(Self.rows - 4)))
            let candidate = line(head: head, direction: direction)
            if candidate.allSatisfy({ !occupied.contains($0) }) { return candidate }
        }
        return line(head: GridPoint(x: Self.columns / 2, y: Self.rows / 2), direction: direction)
    }

    private func chooseDirection(for opponent: OpponentSnake) -> Direction {
        guard let head = opponent.body.first else { return opponent.direction }
        let candidates = Direction.allCases.filter { !$0.isOpposite(to: opponent.direction) }
        let occupied = snake + opponents.filter { $0.id != opponent.id }.flatMap(\.body)
        let safe = candidates.filter {
            let point = moved(head, $0)
            return !isOutside(point) && !occupied.contains(point)
        }
        guard !safe.isEmpty else { return candidates.randomElement() ?? opponent.direction }

        // AI 故意保持短视：大多数时候只随机选择眼前安全的方向。
        if Int.random(in: 0..<100) < 65 {
            return safe.randomElement() ?? opponent.direction
        }
        let target = foods.min { distance(head, $0) < distance(head, $1) } ?? head
        return safe.min { distance(moved(head, $0), target) < distance(moved(head, $1), target) } ?? safe[0]
    }

    private func moved(_ point: GridPoint, _ direction: Direction) -> GridPoint {
        let d = direction.delta
        return GridPoint(x: point.x + d.x, y: point.y + d.y)
    }

    private func distance(_ a: GridPoint, _ b: GridPoint) -> Int { abs(a.x - b.x) + abs(a.y - b.y) }
    private func isOutside(_ p: GridPoint) -> Bool { p.x < 0 || p.x >= Self.columns || p.y < 0 || p.y >= Self.rows }
    private func wrapped(_ p: GridPoint) -> GridPoint {
        GridPoint(x: (p.x + Self.columns) % Self.columns, y: (p.y + Self.rows) % Self.rows)
    }

    private func refillFoods() {
        let occupied = Set(snake + opponents.flatMap(\.body) + foods)
        var available: [GridPoint] = []
        for y in 0..<Self.rows { for x in 0..<Self.columns {
            let point = GridPoint(x: x, y: y)
            if !occupied.contains(point) { available.append(point) }
        }}
        while foods.count < Self.foodCount, let choice = available.randomElement() {
            foods.append(choice)
            available.removeAll { $0 == choice }
        }
    }

    private func updateHighScore() {
        guard score > highScore else { return }
        highScore = score
        UserDefaults.standard.set(highScore, forKey: "NeonSnakeHighScore")
    }
}
