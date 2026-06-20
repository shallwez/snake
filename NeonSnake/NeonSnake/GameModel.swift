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

enum BoostRules {
    static let maxFuel = 28
    static let cooldownTicks = 18
}

enum FoodKind: Hashable {
    case normal
    case debris(colorHex: Int, scoreValue: Int)
}

struct FoodItem: Identifiable, Hashable {
    let id = UUID()
    var point: GridPoint
    var kind: FoodKind = .normal

    var scoreValue: Int {
        switch kind {
        case .normal: 10
        case .debris(_, let scoreValue): scoreValue
        }
    }
}

enum PowerUpKind: Hashable {
    case shield
    case doubleFood
}

struct PowerUpItem: Identifiable, Hashable {
    let id = UUID()
    var point: GridPoint
    var kind: PowerUpKind
}

struct HazardZone: Identifiable {
    let id = UUID()
    let origin: GridPoint
    var expiresAt: Date
}

enum Difficulty: String, CaseIterable, Identifiable {
    case relaxed = "悠闲", classic = "经典", turbo = "极速"
    var id: String { rawValue }
    var interval: TimeInterval {
        switch self { case .relaxed: 0.14; case .classic: 0.10; case .turbo: 0.07 }
    }

}

struct OpponentSnake: Identifiable {
    let id = UUID()
    let name: String
    var body: [GridPoint]
    var direction: Direction
    var score = 0
    let style: Int
    let navigationSkill: Double
    var invincibleUntil = Date.distantPast
    var visibleAfter = Date.distantPast
    var boostFuel = BoostRules.maxFuel
    var boostCooldown = 0
    var boostTicks = 0
}

@MainActor
final class GameModel: ObservableObject {
    static let columns = 120
    static let rows = 86
    static let viewportColumns = 64
    static let viewportRows = 32
    static let foodCount = 64

    @Published private(set) var snake: [GridPoint] = []
    @Published private(set) var opponents: [OpponentSnake] = []
    @Published private(set) var foods: [FoodItem] = []
    @Published private(set) var powerUps: [PowerUpItem] = []
    @Published private(set) var hazardZones: [HazardZone] = []
    @Published private(set) var score = 0
    @Published private(set) var highScore: Int
    @Published private(set) var state: GameState = .ready
    @Published private(set) var matchResult: MatchResult = .none
    @Published private(set) var boostFuel = BoostRules.maxFuel
    @Published private(set) var playerKillStreak = 0
    @Published var difficulty: Difficulty = .classic { didSet { if state != .running { rebuildTimer() } } }

    var computerScore: Int { opponents.reduce(0) { $0 + $1.score } }
    var playerIsInvincible: Bool { Date() < playerInvincibleUntil || effectClockNow < playerShieldUntil }
    var playerHasRespawnGlow: Bool { Date() < playerInvincibleUntil }
    var playerBoostRatio: Double { Double(boostFuel) / Double(BoostRules.maxFuel) }
    var foodScoreMultiplier: Int { effectClockNow < doubleFoodUntil ? 2 : 1 }
    var foodVisualScale: CGFloat { effectClockNow < doubleFoodUntil ? 2 : 1 }
    var playerShieldSecondsRemaining: Int { max(0, Int(ceil(playerShieldUntil.timeIntervalSince(effectClockNow)))) }
    var doubleFoodSecondsRemaining: Int { max(0, Int(ceil(doubleFoodUntil.timeIntervalSince(effectClockNow)))) }
    var killStreakSecondsRemaining: Int {
        guard playerKillStreak > 0 else { return 0 }
        return max(0, Int(ceil(5 - effectClockNow.timeIntervalSince(lastPlayerKillAt))))
    }

    private var direction: Direction = .right
    private var queuedDirection: Direction = .right
    private var heldDirection: Direction?
    private var boostHeld = false
    private var boostCooldown = 0
    private var playerInvincibleUntil = Date.distantPast
    private var playerShieldUntil = Date.distantPast
    private var doubleFoodUntil = Date.distantPast
    private var lastPlayerKillAt = Date.distantPast
    private var effectTimersPausedAt: Date?
    private var effectClockNow: Date { effectTimersPausedAt ?? Date() }
    private var nextHazardAt = Date.distantFuture
    private var playerColorHex = 0x2E9A63
    private var timer: Timer?

    init() {
        highScore = UserDefaults.standard.integer(forKey: "NeonSnakeHighScore")
        resetBoard()
        rebuildTimer()
    }

    func startOrPause() {
        switch state {
        case .ready: state = .running
        case .running:
            pauseTimedEffects()
            state = .paused
        case .paused:
            resumeTimedEffects()
            state = .running
        case .respawning: break
        case .respawnReady:
            respawnPlayer()
            playerInvincibleUntil = Date().addingTimeInterval(3)
            resumeTimedEffects()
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

    func setBoosting(_ isBoosting: Bool) {
        boostHeld = isBoosting
        if isBoosting, state == .ready { state = .running }
    }

    func setPlayerColorHex(_ colorHex: Int) {
        playerColorHex = colorHex
    }

    private func resetBoard() {
        let names = [
            "像素狐", "闪电丸", "夜行者", "小橘子", "量子猫", "霓虹鲸",
            "薄荷糖", "红烧云", "宇宙鸭", "泡泡龙", "月光号", "蓝莓派",
            "火箭兔", "赛博熊", "芒果冰", "迷路星", "电波酱", "风暴眼",
            "奶油豹", "铜锣烧", "小海星", "可乐虫", "柠檬鲸", "桃子酱",
            "咖啡鹿", "糖霜猫", "木星龟", "布丁蛇", "南瓜灯", "飞碟仔"
        ].shuffled().map { baseName in
            ["小小", "超级", "迷你", "复古", "霓虹", "快乐"].randomElement()! + baseName
        }
        snake = line(head: GridPoint(x: 8, y: Self.rows - 8), direction: .right)
        let opponentCount = Int.random(in: 16...22)
        let spawnColumns = 6
        let spawnRows = 4
        let spawnPoints = (0..<(spawnColumns * spawnRows)).map { index in
            let col = index % spawnColumns
            let row = index / spawnColumns
            return GridPoint(
                x: 8 + col * ((Self.columns - 16) / max(1, spawnColumns - 1)),
                y: 8 + row * ((Self.rows - 16) / max(1, spawnRows - 1))
            )
        }.filter { $0 != GridPoint(x: 8, y: Self.rows - 8) }
        opponents = Array(spawnPoints.shuffled().prefix(opponentCount)).enumerated().map { index, point in
            let direction: Direction = switch index % 4 {
            case 0: .left
            case 1: .right
            case 2: .up
            default: .down
            }
            return makeOpponent(name: names[index % names.count], x: point.x, y: point.y, direction: direction, style: index)
        }
        direction = .right
        queuedDirection = .right
        heldDirection = nil
        boostHeld = false
        boostFuel = BoostRules.maxFuel
        boostCooldown = 0
        score = 0
        playerKillStreak = 0
        lastPlayerKillAt = .distantPast
        effectTimersPausedAt = nil
        matchResult = .none
        playerInvincibleUntil = .distantPast
        playerShieldUntil = .distantPast
        foods = []
        powerUps = []
        hazardZones = []
        nextHazardAt = Date().addingTimeInterval(Double.random(in: 3...6))
        doubleFoodUntil = .distantPast
        refillFoods()
    }

    private func line(head: GridPoint, direction: Direction) -> [GridPoint] {
        let d = direction.delta
        return (0..<4).map { GridPoint(x: head.x - d.x * $0, y: head.y - d.y * $0) }
    }

    private func makeOpponent(name: String, x: Int, y: Int, direction: Direction, style: Int) -> OpponentSnake {
        OpponentSnake(
            name: name,
            body: line(head: GridPoint(x: x, y: y), direction: direction),
            direction: direction,
            style: style,
            navigationSkill: Double.random(in: 0.05...1.0)
        )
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
        expirePlayerKillStreakIfNeeded()
        updateHazardZones(allowSpawning: state == .running)
        guard state == .running else {
            if state == .respawning || state == .respawnReady {
                tickOpponentsWhilePlayerWaits()
            }
            return
        }
        guard let playerHead = snake.first else { return }
        if let heldDirection, !heldDirection.isOpposite(to: direction) {
            queuedDirection = heldDirection
        }
        direction = queuedDirection

        let playerBoosting = consumePlayerBoost()
        var nextPlayer = moved(playerHead, direction)
        if playerIsInvincible { nextPlayer = wrapped(nextPlayer) }
        let boostedOpponentIndexes = boostedOpponents()
        let nextDirections = opponents.map { chooseDirection(for: $0) }
        let nextOpponents = zip(opponents.indices, nextDirections).map { index, nextDirection in
            let opponent = opponents[index]
            let point = moved(opponent.body[0], nextDirection)
            return Date() < opponent.invincibleUntil ? wrapped(point) : point
        }
        let activeOpponents = opponents.map { Date() >= $0.visibleAfter }
        let allNext = [nextPlayer] + nextOpponents.enumerated().compactMap { activeOpponents[$0.offset] ? $0.element : nil }

        let playerFood = food(at: nextPlayer)
        let opponentFoods = nextOpponents.enumerated().map { activeOpponents[$0.offset] ? food(at: $0.element) : nil }
        let playerEating = playerFood != nil
        let opponentEating = opponentFoods.map { $0 != nil }
        let playerBody = playerEating ? snake : Array(snake.dropLast())
        let opponentBodies = opponents.enumerated().map { index, opponent in
            activeOpponents[index] ? (opponentEating[index] ? opponent.body : Array(opponent.body.dropLast())) : []
        }

        let duplicateHeads = Dictionary(grouping: allNext, by: { $0 }).filter { $0.value.count > 1 }.keys
        let playerCrashed = isHazard(nextPlayer) || (!playerIsInvincible && (isOutside(nextPlayer) ||
            opponentBodies.contains(where: { $0.contains(nextPlayer) }) || duplicateHeads.contains(nextPlayer)))

        var crashedOpponents = Set<Int>()
        var playerKilledOpponents = Set<Int>()
        for index in opponents.indices {
            let next = nextOpponents[index]
            if !activeOpponents[index] { continue }
            let hitsPlayer = playerBody.contains(next)
            let hitsOther = opponentBodies.enumerated().contains { otherIndex, body in otherIndex != index && body.contains(next) }
            let isInvincible = Date() < opponents[index].invincibleUntil
            if isHazard(next) || (!isInvincible && (isOutside(next) || hitsPlayer || hitsOther || duplicateHeads.contains(next))) {
                crashedOpponents.insert(index)
                if hitsPlayer { playerKilledOpponents.insert(index) }
            }
        }

        // 护盾期间主动撞入人机身体，也视为玩家完成击杀。
        if playerIsInvincible {
            for index in opponents.indices where activeOpponents[index] && opponentBodies[index].contains(nextPlayer) {
                crashedOpponents.insert(index)
                playerKilledOpponents.insert(index)
            }
        }

        if playerCrashed {
            scatterFood(from: snake, colorHex: playerColorHex)
            maybeDropPowerUps(from: snake)
            score = 0
            resetPlayerKillStreak()
            beginPlayerRespawn()
            AudioManager.shared.play(.crash)
        } else {
            snake.insert(nextPlayer, at: 0)
            if let playerFood {
                score += playerFood.scoreValue * foodScoreMultiplier; removeFood(at: nextPlayer); updateHighScore()
                AudioManager.shared.play(.eat)
            } else { snake.removeLast() }
            applyPowerUpToPlayer(at: nextPlayer)
        }

        var updatedOpponents: [OpponentSnake] = []
        for index in opponents.indices {
            var opponent = opponents[index]
            updateOpponentBoostState(&opponent, didBoost: boostedOpponentIndexes.contains(index))
            if crashedOpponents.contains(index) {
                let streak = !playerCrashed && playerKilledOpponents.contains(index) ? registerPlayerKill() : 0
                let debrisScore = streak > 0 ? 30 * streak : 30
                scatterFood(from: opponent.body, colorHex: opponentDebrisColorHex(style: opponent.style), scoreValue: debrisScore)
                maybeDropPowerUps(from: opponent.body)
                opponent.score = 0
                opponent.body = safeSpawn(direction: opponent.direction)
                opponent.visibleAfter = Date().addingTimeInterval(1.6)
                opponent.invincibleUntil = opponent.visibleAfter.addingTimeInterval(3)
                opponent.boostFuel = BoostRules.maxFuel
                opponent.boostCooldown = 0
                opponent.boostTicks = 0
                foods.removeAll { opponent.body.contains($0.point) }
                updatedOpponents.append(opponent)
                continue
            }
            opponent.direction = nextDirections[index]
            opponent.body.insert(nextOpponents[index], at: 0)
            if let eatenFood = opponentFoods[index] {
                opponent.score += eatenFood.scoreValue * foodScoreMultiplier; removeFood(at: nextOpponents[index])
            } else { opponent.body.removeLast() }
            applyPowerUp(at: nextOpponents[index], to: &opponent)
            updatedOpponents.append(opponent)
        }
        opponents = updatedOpponents
        refillFoods()

        if !boostedOpponentIndexes.isEmpty, state == .running {
            performOpponentBoostFollowUpStep(boostedIndexes: boostedOpponentIndexes)
        }
        if playerBoosting, state == .running {
            performBoostFollowUpStep()
        }
    }

    private func tickOpponentsWhilePlayerWaits() {
        let boostedIndexes = boostedOpponents()
        let nextDirections = opponents.map { chooseDirection(for: $0) }
        let active = opponents.map { Date() >= $0.visibleAfter }
        let nextPoints = zip(opponents.indices, nextDirections).map { index, nextDirection in
            let opponent = opponents[index]
            let point = moved(opponent.body[0], nextDirection)
            return Date() < opponent.invincibleUntil ? wrapped(point) : point
        }
        let foodsAtNext = nextPoints.enumerated().map { active[$0.offset] ? food(at: $0.element) : nil }
        let bodies = opponents.enumerated().map { index, opponent in
            active[index] ? (foodsAtNext[index] == nil ? Array(opponent.body.dropLast()) : opponent.body) : []
        }
        let activeNextPoints = nextPoints.enumerated().compactMap { active[$0.offset] ? $0.element : nil }
        let duplicateHeads = Set(Dictionary(grouping: activeNextPoints, by: { $0 }).filter { $0.value.count > 1 }.keys)

        var crashed = Set<Int>()
        for index in opponents.indices where active[index] {
            let next = nextPoints[index]
            let hitsOther = bodies.enumerated().contains { otherIndex, body in
                otherIndex != index && body.contains(next)
            }
            let isInvincible = Date() < opponents[index].invincibleUntil
            if isHazard(next) || (!isInvincible && (isOutside(next) || hitsOther || duplicateHeads.contains(next))) {
                crashed.insert(index)
            }
        }

        var updated = opponents
        for index in updated.indices {
            var opponent = updated[index]
            updateOpponentBoostState(&opponent, didBoost: boostedIndexes.contains(index))
            guard active[index] else {
                updated[index] = opponent
                continue
            }
            if crashed.contains(index) {
                scatterFood(from: opponent.body, colorHex: opponentDebrisColorHex(style: opponent.style))
                maybeDropPowerUps(from: opponent.body)
                opponent.score = 0
                opponent.body = safeSpawn(direction: opponent.direction)
                opponent.visibleAfter = Date().addingTimeInterval(1.6)
                opponent.invincibleUntil = opponent.visibleAfter.addingTimeInterval(3)
                opponent.boostFuel = BoostRules.maxFuel
                opponent.boostCooldown = 0
                opponent.boostTicks = 0
                foods.removeAll { opponent.body.contains($0.point) }
            } else {
                opponent.direction = nextDirections[index]
                opponent.body.insert(nextPoints[index], at: 0)
                if let eatenFood = foodsAtNext[index] {
                    opponent.score += eatenFood.scoreValue * foodScoreMultiplier
                    removeFood(at: nextPoints[index])
                } else {
                    opponent.body.removeLast()
                }
                applyPowerUp(at: nextPoints[index], to: &opponent)
            }
            updated[index] = opponent
        }
        opponents = updated
        refillFoods()

        if !boostedIndexes.isEmpty {
            performOpponentBoostFollowUpStep(boostedIndexes: boostedIndexes)
        }
    }

    private func performOpponentBoostFollowUpStep(boostedIndexes: Set<Int>) {
        var updatedOpponents = opponents
        for index in updatedOpponents.indices where boostedIndexes.contains(index) && Date() >= updatedOpponents[index].visibleAfter {
            var opponent = updatedOpponents[index]
            let nextDirection = chooseDirection(for: opponent)
            let next = Date() < opponent.invincibleUntil ? wrapped(moved(opponent.body[0], nextDirection)) : moved(opponent.body[0], nextDirection)
            let eatenFood = food(at: next)
            let hitsPlayer = snake.contains(next)
            let hitsOther = updatedOpponents.enumerated().contains { otherIndex, other in
                otherIndex != index && Date() >= other.visibleAfter && other.body.contains(next)
            }
            let isInvincible = Date() < opponent.invincibleUntil

            if isHazard(next) || (!isInvincible && (isOutside(next) || hitsPlayer || hitsOther)) {
                let streak = hitsPlayer ? registerPlayerKill() : 0
                let debrisScore = streak > 0 ? 30 * streak : 30
                scatterFood(from: opponent.body, colorHex: opponentDebrisColorHex(style: opponent.style), scoreValue: debrisScore)
                maybeDropPowerUps(from: opponent.body)
                opponent.score = 0
                opponent.body = safeSpawn(direction: opponent.direction)
                opponent.visibleAfter = Date().addingTimeInterval(1.6)
                opponent.invincibleUntil = opponent.visibleAfter.addingTimeInterval(3)
                opponent.boostFuel = BoostRules.maxFuel
                opponent.boostCooldown = 0
                opponent.boostTicks = 0
                foods.removeAll { opponent.body.contains($0.point) }
            } else {
                opponent.direction = nextDirection
                opponent.body.insert(next, at: 0)
                if let eatenFood {
                    opponent.score += eatenFood.scoreValue * foodScoreMultiplier
                    removeFood(at: next)
                } else {
                    opponent.body.removeLast()
                }
                applyPowerUp(at: next, to: &opponent)
            }
            updatedOpponents[index] = opponent
        }
        opponents = updatedOpponents
        refillFoods()
    }

    private func performBoostFollowUpStep() {
        guard state == .running, let playerHead = snake.first else { return }
        if let heldDirection, !heldDirection.isOpposite(to: direction) {
            queuedDirection = heldDirection
        }
        direction = queuedDirection

        var nextPlayer = moved(playerHead, direction)
        if playerIsInvincible { nextPlayer = wrapped(nextPlayer) }
        let playerFood = food(at: nextPlayer)
        let playerEating = playerFood != nil
        let playerBody = playerEating ? snake : Array(snake.dropLast())
        let opponentBodies = opponents.filter { Date() >= $0.visibleAfter }.flatMap(\.body)
        let playerCrashed = isHazard(nextPlayer) || (!playerIsInvincible && (isOutside(nextPlayer) || playerBody.contains(nextPlayer) || opponentBodies.contains(nextPlayer)))

        if playerCrashed {
            scatterFood(from: snake, colorHex: playerColorHex)
            maybeDropPowerUps(from: snake)
            score = 0
            resetPlayerKillStreak()
            beginPlayerRespawn()
            AudioManager.shared.play(.crash)
        } else {
            snake.insert(nextPlayer, at: 0)
            if let playerFood {
                score += playerFood.scoreValue * foodScoreMultiplier
                removeFood(at: nextPlayer)
                updateHighScore()
                AudioManager.shared.play(.eat)
            } else {
                snake.removeLast()
            }
            applyPowerUpToPlayer(at: nextPlayer)
            refillFoods()
        }
    }

    private func respawnPlayer() {
        direction = .right
        queuedDirection = .right
        heldDirection = nil
        boostHeld = false
        boostFuel = BoostRules.maxFuel
        boostCooldown = 0
        snake = safeSpawn(direction: .right)
        playerInvincibleUntil = .distantPast
        foods.removeAll { snake.contains($0.point) }
        powerUps.removeAll { snake.contains($0.point) }
    }

    private func beginPlayerRespawn() {
        pauseTimedEffects()
        snake = []
        state = .respawning
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(1_600))
            guard let self, self.state == .respawning else { return }
            self.state = .respawnReady
            AudioManager.shared.play(.respawn)
        }
    }

    private func scatterFood(from body: [GridPoint], colorHex: Int, scoreValue: Int = 30) {
        for point in body where food(at: point) == nil {
            foods.append(FoodItem(point: point, kind: .debris(colorHex: colorHex, scoreValue: scoreValue)))
        }
    }

    private func registerPlayerKill() -> Int {
        let now = Date()
        if now.timeIntervalSince(lastPlayerKillAt) <= 5 {
            playerKillStreak += 1
        } else {
            playerKillStreak = 1
        }
        lastPlayerKillAt = now
        return playerKillStreak
    }

    private func expirePlayerKillStreakIfNeeded() {
        if playerKillStreak > 0, effectClockNow.timeIntervalSince(lastPlayerKillAt) > 5 {
            resetPlayerKillStreak()
        }
    }

    private func pauseTimedEffects() {
        guard effectTimersPausedAt == nil else { return }
        effectTimersPausedAt = Date()
    }

    private func resumeTimedEffects() {
        guard let pausedAt = effectTimersPausedAt else { return }
        let pausedDuration = Date().timeIntervalSince(pausedAt)
        if playerShieldUntil > pausedAt {
            playerShieldUntil = playerShieldUntil.addingTimeInterval(pausedDuration)
        }
        if doubleFoodUntil > pausedAt {
            doubleFoodUntil = doubleFoodUntil.addingTimeInterval(pausedDuration)
        }
        if playerKillStreak > 0 {
            lastPlayerKillAt = lastPlayerKillAt.addingTimeInterval(pausedDuration)
        }
        hazardZones = hazardZones.map {
            var zone = $0
            zone.expiresAt = zone.expiresAt.addingTimeInterval(pausedDuration)
            return zone
        }
        if nextHazardAt > pausedAt { nextHazardAt = nextHazardAt.addingTimeInterval(pausedDuration) }
        effectTimersPausedAt = nil
    }

    func hazardSecondsRemaining(_ zone: HazardZone) -> Int {
        max(0, Int(ceil(zone.expiresAt.timeIntervalSince(effectClockNow))))
    }

    private func isHazard(_ point: GridPoint) -> Bool {
        hazardZones.contains { zone in
            point.x >= zone.origin.x && point.x < zone.origin.x + 4 &&
            point.y >= zone.origin.y && point.y < zone.origin.y + 4
        }
    }

    private func updateHazardZones(allowSpawning: Bool) {
        let now = effectClockNow
        hazardZones.removeAll { $0.expiresAt <= now }
        guard allowSpawning, now >= nextHazardAt else { return }
        var occupied = Set(snake + opponents.flatMap(\.body))
        var attempts = 0
        while hazardZones.count < 8 && attempts < 800 {
            attempts += 1
            let origin = GridPoint(x: Int.random(in: 2..<(Self.columns - 5)), y: Int.random(in: 2..<(Self.rows - 5)))
            let cells = (0..<4).flatMap { y in (0..<4).map { x in GridPoint(x: origin.x + x, y: origin.y + y) } }
            if cells.allSatisfy({ !occupied.contains($0) }) {
                hazardZones.append(HazardZone(origin: origin, expiresAt: now.addingTimeInterval(5)))
                occupied.formUnion(cells)
            }
        }
        nextHazardAt = now.addingTimeInterval(Double.random(in: 7...12))
    }

    private func resetPlayerKillStreak() {
        playerKillStreak = 0
        lastPlayerKillAt = .distantPast
    }

    private func maybeDropPowerUps(from body: [GridPoint]) {
        guard !body.isEmpty else { return }
        var available = body.shuffled()
        for kind in [PowerUpKind.shield, .doubleFood] where Int.random(in: 0..<100) < 10 {
            guard let point = available.first(where: { candidate in
                !powerUps.contains(where: { $0.point == candidate })
            }) else { continue }
            available.removeAll { $0 == point }
            removeFood(at: point)
            powerUps.append(PowerUpItem(point: point, kind: kind))
        }
    }

    private func applyPowerUpToPlayer(at point: GridPoint) {
        guard let index = powerUps.firstIndex(where: { $0.point == point }) else { return }
        let item = powerUps.remove(at: index)
        switch item.kind {
        case .shield:
            playerShieldUntil = effectClockNow.addingTimeInterval(5)
        case .doubleFood:
            doubleFoodUntil = effectClockNow.addingTimeInterval(30)
        }
        AudioManager.shared.play(.eat)
    }

    private func applyPowerUp(at point: GridPoint, to opponent: inout OpponentSnake) {
        guard let index = powerUps.firstIndex(where: { $0.point == point }) else { return }
        let item = powerUps.remove(at: index)
        switch item.kind {
        case .shield:
            opponent.invincibleUntil = Date().addingTimeInterval(5)
        case .doubleFood:
            doubleFoodUntil = effectClockNow.addingTimeInterval(30)
        }
    }

    private func safeSpawn(direction: Direction) -> [GridPoint] {
        let occupied = Set(snake + opponents.flatMap(\.body) + powerUps.map(\.point) + hazardZones.flatMap { zone in
            (0..<4).flatMap { y in (0..<4).map { x in GridPoint(x: zone.origin.x + x, y: zone.origin.y + y) } }
        })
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
        let skill = opponent.navigationSkill

        // 每条 AI 拥有固定的本局寻路水平：水平越低，越容易选到危险方向。
        if Double.random(in: 0...1) < (1 - skill) * 0.16 {
            return candidates.randomElement() ?? opponent.direction
        }

        let safe = candidates.filter {
            let point = moved(head, $0)
            let noticesHazard = skill > 0.42 || Double.random(in: 0...1) < skill
            return !isOutside(point) && !occupied.contains(point) && (!noticesHazard || !isHazard(point))
        }
        guard !safe.isEmpty else { return candidates.randomElement() ?? opponent.direction }

        let forwardIsSafe = safe.contains(opponent.direction)
        let lookAhead = max(1, Int((2 + skill * 6).rounded()))
        let forwardClearance = (1...lookAhead).prefix { step in
            let point = moved(head, opponent.direction, steps: step)
            return !isOutside(point) && !occupied.contains(point) && (skill < 0.42 || !isHazard(point))
        }.count

        // AI 更像复古小蛇：能直走就尽量直走，只在快撞上或偶尔“犯傻”时才换方向。
        if forwardIsSafe {
            let cruiseChance = forwardClearance >= 3 ? 0.88 + (1 - skill) * 0.08 : 0.48 + skill * 0.30
            let shouldCruise = Double.random(in: 0...1) < cruiseChance
            if shouldCruise { return opponent.direction }
        }

        // 低水平 AI 更容易随机拐弯，高水平 AI 则更愿意追踪附近食物。
        if Double.random(in: 0...1) < 0.62 * (1 - skill) {
            return safe.randomElement() ?? opponent.direction
        }

        let target = foods.min { distance(head, $0.point) < distance(head, $1.point) }?.point ?? head
        return safe.min { distance(moved(head, $0), target) < distance(moved(head, $1), target) } ?? safe[0]
    }

    private func moved(_ point: GridPoint, _ direction: Direction, steps: Int = 1) -> GridPoint {
        let d = direction.delta
        return GridPoint(x: point.x + d.x * steps, y: point.y + d.y * steps)
    }

    private func consumePlayerBoost() -> Bool {
        if boostCooldown > 0 {
            boostCooldown -= 1
            boostFuel = min(BoostRules.maxFuel, boostFuel + 1)
            return false
        }

        if boostHeld, boostFuel > 0 {
            boostFuel -= 2
            if boostFuel <= 0 {
                boostFuel = 0
                boostCooldown = BoostRules.cooldownTicks
            }
            return true
        }

        boostFuel = min(BoostRules.maxFuel, boostFuel + 1)
        return false
    }

    private func boostedOpponents() -> Set<Int> {
        var boosted = Set<Int>()
        for index in opponents.indices {
            let opponent = opponents[index]
            guard Date() >= opponent.visibleAfter else { continue }
            if opponent.boostCooldown == 0, opponent.boostFuel > 0, (opponent.boostTicks > 0 || Int.random(in: 0..<100) < 5) {
                boosted.insert(index)
            }
        }
        return boosted
    }

    private func updateOpponentBoostState(_ opponent: inout OpponentSnake, didBoost: Bool) {
        if opponent.boostCooldown > 0 {
            opponent.boostCooldown -= 1
            opponent.boostFuel = min(BoostRules.maxFuel, opponent.boostFuel + 1)
            opponent.boostTicks = 0
            return
        }

        if didBoost {
            if opponent.boostTicks == 0 { opponent.boostTicks = Int.random(in: 4...9) }
            opponent.boostTicks -= 1
            opponent.boostFuel -= 2
            if opponent.boostFuel <= 0 || opponent.boostTicks <= 0 {
                opponent.boostFuel = max(0, opponent.boostFuel)
                opponent.boostCooldown = opponent.boostFuel == 0 ? BoostRules.cooldownTicks : Int.random(in: 8...18)
                opponent.boostTicks = 0
            }
        } else {
            opponent.boostFuel = min(BoostRules.maxFuel, opponent.boostFuel + 1)
            opponent.boostTicks = max(0, opponent.boostTicks - 1)
        }
    }

    private func distance(_ a: GridPoint, _ b: GridPoint) -> Int { abs(a.x - b.x) + abs(a.y - b.y) }
    private func isOutside(_ p: GridPoint) -> Bool { p.x < 0 || p.x >= Self.columns || p.y < 0 || p.y >= Self.rows }
    private func wrapped(_ p: GridPoint) -> GridPoint {
        GridPoint(x: (p.x + Self.columns) % Self.columns, y: (p.y + Self.rows) % Self.rows)
    }

    private func food(at point: GridPoint) -> FoodItem? {
        foods.first { $0.point == point }
    }

    private func removeFood(at point: GridPoint) {
        foods.removeAll { $0.point == point }
    }

    private func opponentDebrisColorHex(style: Int) -> Int {
        switch style % 9 {
        case 0: 0x913F35
        case 1: 0x654671
        case 2: 0x9A713C
        case 3: 0x416E4D
        case 4: 0x405A78
        case 5: 0x883B35
        case 6: 0x6E7D45
        case 7: 0x674969
        default: 0x3E6E6C
        }
    }

    private func refillFoods() {
        let occupied = Set(snake + opponents.flatMap(\.body) + foods.map(\.point) + powerUps.map(\.point))
        var available: [GridPoint] = []
        for y in 0..<Self.rows { for x in 0..<Self.columns {
            let point = GridPoint(x: x, y: y)
            if !occupied.contains(point) { available.append(point) }
        }}
        while foods.count < Self.foodCount, let choice = available.randomElement() {
            foods.append(FoodItem(point: choice, kind: .normal))
            available.removeAll { $0 == choice }
        }
    }

    private func updateHighScore() {
        guard score > highScore else { return }
        highScore = score
        UserDefaults.standard.set(highScore, forKey: "NeonSnakeHighScore")
    }
}
