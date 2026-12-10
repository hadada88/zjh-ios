import Foundation

// MARK: - 一副牌
struct Deck {
    var cards: [Card] = []

    init() { reset() }

    mutating func reset() {
        cards = []
        for suit in Suit.allCases {
            for rank in 2...14 {
                cards.append(Card(suit: suit, rank: rank))
            }
        }
    }

    /// Fisher–Yates 洗牌
    mutating func shuffle() {
        for i in stride(from: cards.count - 1, through: 1, by: -1) {
            let j = Int.random(in: 0...i)
            cards.swapAt(i, j)
        }
    }

    mutating func deal() -> Card {
        cards.removeLast()
    }
}
