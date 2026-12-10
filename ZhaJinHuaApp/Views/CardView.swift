import SwiftUI

/// 单张牌。faceUp=false 显示牌背。样式对齐网页版 PlayingCard.vue
struct CardView: View {
    var card: Card?
    var faceUp: Bool = true
    var width: CGFloat = 52
    var glow: Bool = false

    private var height: CGFloat { width * 1.4 }
    private var radius: CGFloat { width * 0.10 }

    var body: some View {
        ZStack {
            if faceUp, let card = card {
                face(card)
            } else {
                back
            }
        }
        .frame(width: width, height: height)
        .shadow(color: .black.opacity(0.45), radius: max(1, width * 0.06), x: 0, y: max(1, width * 0.05))
        .shadow(color: glow ? Color(red: 1, green: 0.85, blue: 0.45).opacity(0.9) : .clear,
                radius: glow ? 8 : 0)
    }

    private func face(_ card: Card) -> some View {
        let ink: Color = card.suit.isRed
            ? Color(red: 0.816, green: 0.125, blue: 0.180)   // #d0202e
            : Color(red: 0.114, green: 0.114, blue: 0.133)   // #1d1d22
        return ZStack {
            RoundedRectangle(cornerRadius: radius)
                .fill(LinearGradient(
                    colors: [Color.white,
                             Color(red: 0.984, green: 0.969, blue: 0.925),
                             Color(red: 0.937, green: 0.902, blue: 0.812)],
                    startPoint: .topLeading, endPoint: .bottomTrailing))

            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .center, spacing: -width * 0.04) {
                    Text(card.rankText)
                        .font(.system(size: width * 0.32, weight: .bold, design: .serif))
                    Text(card.suit.rawValue)
                        .font(.system(size: width * 0.24, weight: .bold))
                }
                Spacer(minLength: 0)
                HStack {
                    Spacer()
                    Text(card.suit.rawValue)
                        .font(.system(size: width * 0.46, weight: .semibold))
                        .opacity(0.92)
                }
            }
            .padding(.horizontal, width * 0.07)
            .padding(.vertical, width * 0.05)
            .foregroundColor(ink)
        }
        .clipShape(RoundedRectangle(cornerRadius: radius))
        .overlay(RoundedRectangle(cornerRadius: radius)
            .stroke(Color.black.opacity(0.22), lineWidth: 0.6))
    }

    private var back: some View {
        ZStack {
            RoundedRectangle(cornerRadius: radius)
                .fill(RadialGradient(
                    colors: [Color(red: 0.647, green: 0.114, blue: 0.204),
                             Color(red: 0.416, green: 0.059, blue: 0.122)],
                    center: .init(x: 0.5, y: 0.4), startRadius: 2, endRadius: width * 1.1))
            RoundedRectangle(cornerRadius: radius * 0.92)
                .stroke(Color(red: 0.984, green: 0.953, blue: 0.874), lineWidth: width * 0.055)
                .padding(width * 0.02)
            RoundedRectangle(cornerRadius: radius * 0.6)
                .stroke(Color(red: 0.941, green: 0.784, blue: 0.431).opacity(0.55),
                        lineWidth: max(0.5, width * 0.02))
                .padding(width * 0.13)
        }
        .clipShape(RoundedRectangle(cornerRadius: radius))
    }
}

// MARK: - 设计变量（对齐网页 base.css）

enum Theme {
    static let bg        = Color(red: 0.027, green: 0.078, blue: 0.059)   // #07140f
    static let bgTop     = Color(red: 0.071, green: 0.220, blue: 0.141)   // #123824
    static let gold      = Color(red: 0.902, green: 0.722, blue: 0.310)   // #e6b84f
    static let goldL     = Color(red: 1.000, green: 0.890, blue: 0.604)   // #ffe39a
    static let goldD     = Color(red: 0.722, green: 0.541, blue: 0.165)   // #b88a2a
    static let text      = Color(red: 0.953, green: 0.925, blue: 0.847)   // #f3ecd8
    static let muted     = Color(red: 0.624, green: 0.702, blue: 0.651)   // #9fb3a6
    static let danger    = Color(red: 0.878, green: 0.337, blue: 0.247)
    static let ok        = Color(red: 0.322, green: 0.757, blue: 0.478)
    static let line      = Color(red: 0.902, green: 0.722, blue: 0.310).opacity(0.28)
    static let panel     = Color.white.opacity(0.06)
    static let feltMid   = Color(red: 0.165, green: 0.588, blue: 0.388)   // #2a9663
    static let feltDeep  = Color(red: 0.043, green: 0.227, blue: 0.141)   // #0b3a24
    static let woodTop   = Color(red: 0.478, green: 0.294, blue: 0.133)   // #7a4b22
    static let woodMid   = Color(red: 0.306, green: 0.176, blue: 0.071)   // #4e2d12
    static let woodDeep  = Color(red: 0.227, green: 0.125, blue: 0.047)   // #3a200c
}

// MARK: - 渐变按钮（对齐 .btn-green/.btn-blue/.btn-red/.btn-gray/.btn-orange）

struct GradButton: View {
    enum Style { case green, blue, red, gray, gold }
    let title: String
    var style: Style = .gray
    var enabled: Bool = true
    var small: Bool = false
    let action: () -> Void

    private var colors: [Color] {
        switch style {
        case .green: return [Color(red: 0.373, green: 0.839, blue: 0.553),
                             Color(red: 0.184, green: 0.620, blue: 0.357),
                             Color(red: 0.122, green: 0.478, blue: 0.263)]
        case .blue:  return [Color(red: 0.420, green: 0.714, blue: 1.000),
                             Color(red: 0.184, green: 0.498, blue: 0.839),
                             Color(red: 0.122, green: 0.373, blue: 0.659)]
        case .red:   return [Color(red: 1.000, green: 0.498, blue: 0.420),
                             Color(red: 0.851, green: 0.255, blue: 0.180),
                             Color(red: 0.659, green: 0.173, blue: 0.114)]
        case .gray:  return [Color(red: 0.365, green: 0.416, blue: 0.400),
                             Color(red: 0.247, green: 0.290, blue: 0.278),
                             Color(red: 0.176, green: 0.208, blue: 0.200)]
        case .gold:  return [Color(red: 1.000, green: 0.886, blue: 0.604),
                             Color(red: 0.949, green: 0.702, blue: 0.239),
                             Color(red: 0.784, green: 0.525, blue: 0.102)]
        }
    }

    private var textColor: Color { style == .gold ? Color(red: 0.227, green: 0.149, blue: 0.012) : .white }

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: small ? 12 : 14, weight: .bold))
                .foregroundColor(textColor)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .padding(.horizontal, small ? 10 : 14)
                .frame(maxWidth: .infinity, minHeight: small ? 32 : 42)
                .background(LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom))
                .clipShape(RoundedRectangle(cornerRadius: small ? 8 : 11))
                .overlay(RoundedRectangle(cornerRadius: small ? 8 : 11)
                    .stroke(Color.white.opacity(0.28), lineWidth: 1))
                .shadow(color: .black.opacity(0.35), radius: 2, x: 0, y: 2)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.4)
    }
}
