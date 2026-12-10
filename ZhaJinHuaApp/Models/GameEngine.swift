import Foundation
import Combine

// MARK: - 玩家
struct Player: Identifiable, Codable {
    let id = UUID()
    var name: String
    var isHuman: Bool
    var cards: [Card] = []
    var chips: Int
    var currentBet: Int = 0
    var folded: Bool = false
    var looked: Bool = false       // 是否已看牌（暗注/明注）
    var isBanker: Bool = false
    var isWinner: Bool = false

    enum CodingKeys: String, CodingKey {
        case name, isHuman, cards, chips, currentBet, folded, looked, isBanker, isWinner
    }
}

// MARK: - 游戏阶段
enum GamePhase: String {
    case waiting    // 等待开局
    case dealing    // 发牌
    case betting    // 下注中
    case comparing  // 比牌
    case settled    // 结算
}

// MARK: - 操作日志
struct GameLog: Identifiable {
    let id = UUID()
    var text: String
    var time = Date()
}

// MARK: - 规则配置
struct GameConfig: Codable {
    var baseBet: Int = 10          // 底注
    var a23: Bool = true           // A23 算顺子
    var special235: Bool = true    // 235 吃豹子
    var botCount: Int = 2          // 机器人数量 1-4
    var startingChips: Int = 1000
}

// MARK: - 游戏引擎（ObservableObject 驱动 SwiftUI）
final class GameEngine: ObservableObject {

    @Published var players: [Player] = []
    @Published var phase: GamePhase = .waiting
    @Published var pot: Int = 0
    @Published var currentBet: Int = 0
    @Published var logs: [GameLog] = []
    @Published var config = GameConfig()
    @Published var message: String = ""
    @Published var lastResult: String = ""

    private var deck = Deck()
    private var humanIndex: Int { players.firstIndex { $0.isHuman } ?? 0 }

    // MARK: 开局
    func startGame() {
        deck.reset()
        deck.shuffle()
        pot = 0
        currentBet = config.baseBet
        lastResult = ""
        logs = []

        var list: [Player] = []
        list.append(Player(name: "你", isHuman: true, chips: config.startingChips))
        for i in 1...config.botCount {
            let names = ["阿龙", "小美", "老K", "阿强"]
            list.append(Player(name: names[(i - 1) % names.count], isHuman: false, chips: config.startingChips))
        }
        // 随机庄家
        let banker = Int.random(in: 0..<list.count)
        for i in list.indices {
            list[i].isBanker = (i == banker)
            list[i].cards = []
            list[i].currentBet = 0
            list[i].folded = false
            list[i].looked = false
            list[i].isWinner = false
            // 底注
            list[i].chips -= config.baseBet
            list[i].currentBet = config.baseBet
        }
        pot = config.baseBet * list.count
        players = list
        phase = .betting
        addLog("新一局开始，\(players[banker].name) 当庄，底注 \(config.baseBet)")
        message = "轮到你操作"

        // 若庄家不是玩家，机器人先动
        if banker != humanIndex { botTurn(after: banker) }
    }

    // MARK: 人类操作
    func look() {
        guard phase == .betting else { return }
        players[humanIndex].looked = true
        addLog("你 看牌")
        message = "已看牌，接下来按明注计算"
    }

    func follow() {
        guard phase == .betting else { return }
        let need = max(0, currentBet - players[humanIndex].currentBet)
        performBet(index: humanIndex, amount: need, action: "跟注")
        advanceTurn()
    }

    func raise(to total: Int) {
        guard phase == .betting else { return }
        let target = max(currentBet * 2, total)
        let need = target - players[humanIndex].currentBet
        currentBet = target
        performBet(index: humanIndex, amount: need, action: "加注到 \(target)")
        advanceTurn()
    }

    func fold() {
        guard phase == .betting else { return }
        players[humanIndex].folded = true
        addLog("你 弃牌")
        message = "你已弃牌"
        advanceTurn()
    }

    func compare(with targetIndex: Int) {
        guard phase == .betting, targetIndex < players.count else { return }
        let me = players[humanIndex]
        let target = players[targetIndex]
        guard !target.folded else { return }

        // 比牌需支付当前注
        let cost = currentBet
        performBet(index: humanIndex, amount: cost, action: "比牌")

        let mine = HandEvaluator.evaluate(me.cards, a23: config.a23, special235: config.special235)
        let theirs = HandEvaluator.evaluate(target.cards, a23: config.a23, special235: config.special235)
        let cmp = HandEvaluator.compare(mine, theirs)

        if cmp > 0 {
            players[targetIndex].folded = true
            addLog("比牌：你的 \(mine.description) 胜 \(target.name)")
            message = "比牌获胜！"
        } else {
            players[humanIndex].folded = true
            addLog("比牌：\(target.name) 胜，你出局")
            message = "比牌失败"
        }
        advanceTurn()
    }

    // MARK: 下注内部
    private func performBet(index: Int, amount: Int, action: String) {
        let actual = min(amount, players[index].chips)
        players[index].chips -= actual
        players[index].currentBet += actual
        pot += actual
        addLog("\(players[index].name) \(action) \(actual)")
        // 明注翻倍上限
        if players[index].looked && currentBet > 0 {
            // 已看牌者下注按明注，外部已按 currentBet 处理，这里仅记录
        }
    }

    // MARK: 轮转 / 机器人
    private func advanceTurn() {
        if activeCount() <= 1 { settle(); return }

        // 找到下一个未弃牌玩家
        var idx = (humanIndex + 1) % players.count
        var guardCount = 0
        while players[idx].folded && guardCount < players.count {
            idx = (idx + 1) % players.count
            guardCount += 1
        }
        if players[idx].isHuman {
            message = "轮到你操作"
        } else {
            botTurn(after: idx - 1)
        }
    }

    /// 从 after 之后依次让机器人行动，直到轮到人类或结算
    private func botTurn(after startIndex: Int) {
        var idx = (startIndex + 1) % players.count
        var steps = 0
        while steps < players.count * 3 {
            steps += 1
            if activeCount() <= 1 { settle(); return }
            if players[idx].isHuman {
                message = "轮到你操作"
                return
            }
            if !players[idx].folded {
                botAct(index: idx)
            }
            idx = (idx + 1) % players.count
        }
    }

    private func botAct(index: Int) {
        let bot = players[index]
        let result = HandEvaluator.evaluate(bot.cards, a23: config.a23, special235: config.special235)
        let strength = Double(result.type.rawValue) / 5.0 + Double(result.kickers.first ?? 0) / 14.0 * 0.1

        if strength < 0.25 && Bool.random() {
            players[index].folded = true
            addLog("\(bot.name) 弃牌")
            return
        }
        if strength > 0.6 && Bool.random() {
            let target = currentBet * 2
            let need = target - players[index].currentBet
            currentBet = target
            performBet(index: index, amount: need, action: "加注到 \(target)")
        } else {
            let need = max(0, currentBet - players[index].currentBet)
            performBet(index: index, amount: need, action: "跟注")
        }
    }

    private func activeCount() -> Int { players.filter { !$0.folded }.count }

    // MARK: 结算 / 开牌
    func settle() {
        phase = .settled
        let survivors = players.indices.filter { !players[$0].folded }
        guard !survivors.isEmpty else { return }

        // 若只剩一人，直接获胜
        if survivors.count == 1 {
            let w = survivors[0]
            players[w].isWinner = true
            players[w].chips += pot
            lastResult = "\(players[w].name) 获胜，赢得 \(pot) 筹码！"
            addLog(lastResult)
            pot = 0
            return
        }

        // 多人开牌比大小
        var best = survivors[0]
        var bestHand = HandEvaluator.evaluate(players[best].cards, a23: config.a23, special235: config.special235)
        for idx in survivors.dropFirst() {
            let h = HandEvaluator.evaluate(players[idx].cards, a23: config.a23, special235: config.special235)
            if HandEvaluator.compare(h, bestHand) > 0 {
                best = idx
                bestHand = h
            }
        }
        players[best].isWinner = true
        players[best].chips += pot
        lastResult = "\(players[best].name) 以 \(bestHand.description) 赢得 \(pot) 筹码！"
        addLog(lastResult)
        pot = 0
    }

    private func addLog(_ text: String) {
        logs.insert(GameLog(text: text), at: 0)
    }
}
