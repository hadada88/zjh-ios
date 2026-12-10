import Foundation

// MARK: - 花色
enum Suit: String, CaseIterable, Codable {
    case spade   = "♠"
    case heart   = "♥"
    case club    = "♣"
    case diamond = "♦"

    var isRed: Bool { self == .heart || self == .diamond }
}

// MARK: - 单张牌
struct Card: Codable, Equatable, Identifiable {
    let id = UUID()
    var suit: Suit
    var rank: Int   // 2...14, 14 = A

    enum CodingKeys: String, CodingKey { case suit, rank }

    var rankText: String {
        switch rank {
        case 11: return "J"
        case 12: return "Q"
        case 13: return "K"
        case 14: return "A"
        default: return "\(rank)"
        }
    }

    // A23 里的 A 当作 1 比较时的点数
    var lowRank: Int { rank == 14 ? 1 : rank }
}

// MARK: - 牌型
enum HandType: Int, Codable, Comparable {
    case highCard   = 0  // 单张
    case pair       = 1  // 对子
    case straight   = 2  // 顺子
    case flush      = 3  // 金花（同花）
    case straightFlush = 4 // 同花顺
    case triple     = 5  // 豹子

    static func < (a: HandType, b: HandType) -> Bool { a.rawValue < b.rawValue }

    var name: String {
        switch self {
        case .highCard: return "单张"
        case .pair: return "对子"
        case .straight: return "顺子"
        case .flush: return "金花"
        case .straightFlush: return "同花顺"
        case .triple: return "豹子"
        }
    }
}

// MARK: - 三条牌的评估结果
struct HandResult: Equatable {
    var type: HandType
    // 用于同级比较的关键点数，从大到小排列
    var kickers: [Int]
    var cards: [Card]

    var description: String {
        if type == .triple { return "豹子 \(cards[0].rankText)" }
        if type == .straightFlush { return "同花顺 \(kickers.first.map { Card(rankText: $0).rankText } ?? "")" }
        return type.name
    }
}

// 便利构造：把点数转成显示文本（仅用于上面描述）
extension Card {
    init(rankText: Int) {
        self.suit = .spade
        self.rank = rankText
    }
}

// MARK: - 牌型判定（炸金花 3 张牌规则）
struct HandEvaluator {

    /// 评估三张牌。rules 控制特殊规则。
    static func evaluate(_ cards: [Card], a23: Bool, special235: Bool) -> HandResult {
        precondition(cards.count == 3)
        let ranks = cards.map { $0.rank }.sorted(by: >)
        let suits = cards.map { $0.suit }
        let isFlush = suits.allSatisfy { $0 == suits[0] }

        // 三条 / 豹子
        if ranks[0] == ranks[1] && ranks[1] == ranks[2] {
            return HandResult(type: .triple, kickers: [ranks[0]], cards: cards)
        }

        // 顺子判定（含 A23）
        var straightHigh: Int? = nil
        let desc = ranks.sorted(by: >)
        if desc[0] - desc[1] == 1 && desc[1] - desc[2] == 1 {
            straightHigh = desc[0]
        } else if a23 && desc == [14, 3, 2] {
            straightHigh = 3 // A23 当作 3 最小的顺子
        }

        if let high = straightHigh, isFlush {
            return HandResult(type: .straightFlush, kickers: [high], cards: cards)
        }
        if let high = straightHigh {
            return HandResult(type: .straight, kickers: [high], cards: cards)
        }
        if isFlush {
            return HandResult(type: .flush, kickers: ranks, cards: cards)
        }

        // 对子
        if ranks[0] == ranks[1] {
            return HandResult(type: .pair, kickers: [ranks[0], ranks[2]], cards: cards)
        }
        if ranks[1] == ranks[2] {
            return HandResult(type: .pair, kickers: [ranks[1], ranks[0]], cards: cards)
        }

        // 235 吃豹子（不同花的 2、3、5）
        if special235 && Set(ranks) == Set([2, 3, 5]) && !isFlush {
            // 用一个特殊标记：把 235 归到豹子上再 +1，通过极大 kicker 体现
            return HandResult(type: .triple, kickers: [999], cards: cards)
        }

        return HandResult(type: .highCard, kickers: desc, cards: cards)
    }

    /// 返回 1 表示 a 胜，-1 表示 b 胜，0 平
    static func compare(_ a: HandResult, _ b: HandResult) -> Int {
        if a.type > b.type { return 1 }
        if a.type < b.type { return -1 }
        let n = min(a.kickers.count, b.kickers.count)
        for i in 0..<n {
            if a.kickers[i] > b.kickers[i] { return 1 }
            if a.kickers[i] < b.kickers[i] { return -1 }
        }
        return 0
    }
}
