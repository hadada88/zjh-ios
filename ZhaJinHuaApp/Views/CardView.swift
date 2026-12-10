import SwiftUI

/// 单张牌的视图。faceUp=false 显示牌背。
struct CardView: View {
    var card: Card?
    var faceUp: Bool = true
    var width: CGFloat = 52

    private var height: CGFloat { width * 1.4 }

    var body: some View {
        ZStack {
            if faceUp, let card = card {
                RoundedRectangle(cornerRadius: 6)
                    .fill(Color.white)
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .stroke(Color.gray.opacity(0.5), lineWidth: 0.5)
                    )
                VStack(spacing: 0) {
                    HStack {
                        Text(card.rankText).fontWeight(.bold)
                        Text(card.suit.rawValue)
                    }
                    .font(.system(size: width * 0.34))
                    .foregroundColor(card.suit.isRed ? .red : .black)
                    Spacer()
                    Text(card.suit.rawValue)
                        .font(.system(size: width * 0.5))
                        .foregroundColor(card.suit.isRed ? .red : .black)
                        .rotationEffect(.degrees(180))
                }
                .padding(4)
            } else {
                RoundedRectangle(cornerRadius: 6)
                    .fill(LinearGradient(colors: [.blue, Color(red: 0.29, green: 0.18, blue: 0.61)], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .stroke(Color.white.opacity(0.6), lineWidth: 1.5)
                            .padding(3)
                    )
                    .overlay(
                        Text("炸金花")
                            .font(.system(size: width * 0.18, weight: .bold))
                            .foregroundColor(.white.opacity(0.85))
                            .rotationEffect(.degrees(-90))
                    )
            }
        }
        .frame(width: width, height: height)
        .shadow(color: .black.opacity(0.25), radius: 3, x: 0, y: 2)
    }
}
