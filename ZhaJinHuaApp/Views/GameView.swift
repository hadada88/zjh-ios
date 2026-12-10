import SwiftUI

struct GameView: View {
    @ObservedObject var engine: GameEngine
    @State private var showSettings = false
    @State private var raiseValue: Int = 20

    var body: some View {
        ZStack {
            // 牌桌绿色背景
            LinearGradient(colors: [Color(red: 0.05, green: 0.35, blue: 0.2),
                                    Color(red: 0.02, green: 0.2, blue: 0.12)],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                // 顶栏
                HStack {
                    Text("炸金花").font(.title2.bold()).foregroundColor(.white)
                    Spacer()
                    Text("底池 \(engine.pot)").font(.headline).foregroundColor(.yellow)
                    Button(action: { showSettings = true }) {
                        Image(systemName: "gearshape.fill").foregroundColor(.white)
                    }
                }
                .padding()

                // 机器人区域
                if engine.players.count > 1 {
                    HStack(alignment: .top, spacing: 12) {
                        ForEach(engine.players.indices, id: \.self) { i in
                            if !engine.players[i].isHuman { opponentCard(i) }
                        }
                    }
                    .padding(.top, 8)
                }

                Spacer()

                // 状态提示
                Text(engine.message)
                    .font(.subheadline)
                    .foregroundColor(.white.opacity(0.9))
                    .padding(.bottom, 4)

                // 自己的牌
                if !engine.players.isEmpty {
                    let me = engine.players[engine.players.indices.first { engine.players[$0].isHuman } ?? 0]
                    HStack(spacing: 6) {
                        ForEach(me.cards) { card in
                            CardView(card: card, faceUp: me.looked || engine.phase == .settled, width: 56)
                        }
                        if me.cards.isEmpty {
                            Text("点击「开始」发牌")
                                .foregroundColor(.white.opacity(0.6))
                                .frame(height: 78)
                        }
                    }
                    .frame(minHeight: 80)
                    .padding()

                    Text("你 · \(me.chips) 筹码\(me.looked ? " · 已看牌" : "")")
                        .font(.caption).foregroundColor(.white.opacity(0.8))
                }

                Spacer()

                // 结算横幅
                if engine.phase == .settled && !engine.lastResult.isEmpty {
                    Text(engine.lastResult)
                        .font(.headline).foregroundColor(.yellow)
                        .padding(.horizontal)
                        .padding(.bottom, 6)
                }

                // 操作按钮
                actionBar
                    .padding(.horizontal)
                    .padding(.bottom, 12)

                // 日志（最近 4 条）
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(engine.logs.prefix(4)) { log in
                        Text(log.text).font(.caption2).foregroundColor(.white.opacity(0.6))
                    }
                }
                .frame(height: 56)
                .padding(.horizontal)
            }
        }
        .sheet(isPresented: $showSettings) { SettingsView(engine: engine) }
        .onAppear { raiseValue = engine.config.baseBet * 2 }
    }

    // MARK: 对手
    private func opponentCard(_ i: Int) -> some View {
        let p = engine.players[i]
        return VStack(spacing: 4) {
            Text(p.name + (p.isBanker ? " 👑" : ""))
                .font(.caption).foregroundColor(.white)
            HStack(spacing: -6) {
                ForEach(p.cards) { card in
                    CardView(card: card, faceUp: engine.phase == .settled && !p.folded, width: 34)
                }
            }
            Text(p.folded ? "弃牌" : "\(p.chips)")
                .font(.caption2).foregroundColor(p.folded ? .gray : .green)
        }
        .opacity(p.folded ? 0.45 : 1.0)
    }

    // MARK: 操作栏
    private var actionBar: some View {
        Group {
            if engine.phase == .waiting || engine.phase == .settled {
                Button(action: { engine.startGame() }) {
                    Text(engine.phase == .waiting ? "开始游戏" : "再来一局")
                        .font(.headline).frame(maxWidth: .infinity).padding(12)
                        .background(Color.orange).foregroundColor(.white).cornerRadius(10)
                }
            } else if engine.phase == .betting {
                VStack(spacing: 8) {
                    HStack(spacing: 8) {
                        Button("看牌") { engine.look() }
                        Button("跟注") { engine.follow() }
                        Button("弃牌") { engine.fold() }
                    }
                    HStack(spacing: 8) {
                        Button(action: { engine.raise(to: engine.currentBet * 2) }) {
                            Text("加注").frame(maxWidth: .infinity)
                        }
                        Button(action: { compareTapped() }) {
                            Text("比牌").frame(maxWidth: .infinity)
                        }
                    }
                }
                .buttonStyle(.automatic)
            }
        }
    }

    /// 比牌目标：选第一个未弃牌的机器人
    private func compareTapped() {
        let idx = engine.players.indices.first { !engine.players[$0].isHuman && !engine.players[$0].folded }
        if let idx = idx { engine.compare(with: idx) }
    }
}

// MARK: - 设置页
struct SettingsView: View {
    @ObservedObject var engine: GameEngine
    @Environment(\.presentationMode) var dismiss

    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("规则")) {
                    Stepper("底注：\(engine.config.baseBet)", value: $engine.config.baseBet, in: 5...200, step: 5)
                    Toggle("A23 算顺子", isOn: $engine.config.a23)
                    Toggle("235 吃豹子", isOn: $engine.config.special235)
                    Stepper("机器人数量：\(engine.config.botCount)", value: $engine.config.botCount, in: 1...4)
                    Stepper("初始筹码：\(engine.config.startingChips)", value: $engine.config.startingChips, in: 200...10000, step: 100)
                }
                Section {
                    Button("保存并关闭") { dismiss.wrappedValue.dismiss() }
                }
            }
            .navigationTitle("设置")
            .navigationBarItems(trailing: Button("关闭") { dismiss.wrappedValue.dismiss() })
        }
    }
}
