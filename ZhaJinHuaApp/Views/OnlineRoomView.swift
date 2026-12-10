import SwiftUI

struct OnlineRoomView: View {
    @ObservedObject var model: OnlineModel
    let code: String

    private var view: JSONObject { model.ws.state ?? [:] }
    private var hand: JSONObject { dict(view["hand"]) }
    private var seats: [Any] { arr(view["seats"]) }
    private var me: JSONObject { dict(view["me"]) }
    private var mySeat: Int { int(me["seatIndex"]) }
    private var phase: String { str(view["phase"]) }
    private var isOwner: Bool { bool(me["isOwner"]) }
    private var config: JSONObject { dict(view["config"]) }
    private var actions: JSONObject { dict(hand["actions"]) }
    private var myCards: [Card] { cardsFrom(hand["myCards"]) }
    private var myType: String { str(dict(hand["myCards"])["label"]) }
    private var players: [JSONObject] { arr(hand["players"]).map { dict($0) } }
    private var pot: Int { int(hand["pot"]) }
    private var currentBet: Int { int(hand["currentBet"]) }
    private var turnSeat: Int { int(hand["turnSeat"]) }
    private var myTurn: Bool { turnSeat == mySeat && mySeat >= 0 }

    var body: some View {
        VStack(spacing: 0) {
            // 顶栏
            HStack {
                Button { model.ws.disconnect(); model.stage = .lobby } label: {
                    Image(systemName: "chevron.left").foregroundColor(.white)
                }
                VStack(spacing: 2) {
                    Text("房间 \(code.uppercased())").font(.headline).foregroundColor(.white)
                    Text("\(model.ws.statusText) · 第 \(int(view["handNo"])) 局").font(.caption2).foregroundColor(.white.opacity(0.6))
                }
                Spacer()
                Button { UIPasteboard.general.string = code; model.showToast("房间号已复制") } label: {
                    Image(systemName: "doc.on.doc").foregroundColor(.white)
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 10)
            .background(Color.black.opacity(0.3))

            if model.ws.state == nil {
                VStack(spacing: 12) {
                    ProgressView().progressViewStyle(.circular).foregroundColor(.white)
                    Text("正在进入房间…").foregroundColor(.white.opacity(0.7))
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    VStack(spacing: 16) {
                        // 奖池
                        VStack(spacing: 4) {
                            Text("奖池").font(.caption).foregroundColor(.white.opacity(0.6))
                            Text("\(pot)").font(.system(size: 34, weight: .heavy)).foregroundColor(.yellow)
                            if phase == "playing" { Text("当前注 \(currentBet)").font(.caption2).foregroundColor(.white.opacity(0.5)) }
                        }.padding(.top, 10)

                        // 座位（2 列网格）
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                            ForEach(0..<max(seats.count, 2), id: \.self) { i in
                                if i < seats.count { seatCard(dict(seats[i]), i) }
                                else { emptySeat(i) }
                            }
                        }.padding(.horizontal, 16)

                        // 我的手牌
                        myCardsSection

                        // 操作区
                        actionSection

                        // 阶段按钮（准备/开始/机器人）
                        phaseSection

                        if let summary = view["summary"] {
                            summaryBox(dict(summary))
                        }
                    }
                }
            }
        }
        .background(
            LinearGradient(colors: [Color(red: 0.05, green: 0.2, blue: 0.12), Color.black], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
        )
    }

    // 单个座位
    private func seatCard(_ s: JSONObject, _ i: Int) -> some View {
        let isMe = i == mySeat
        let p = players.first { int($0["seatIndex"]) == i }
        let state = str(p?["state"] ?? "")
        let seen = bool(p?["seen"] ?? false)
        let bet = int(p?["bet"] ?? 0)
        let chips = int(s["chips"])
        let online = bool(s["online"])
        let isBot = bool(s["isBot"])
        let ready = bool(s["ready"])
        let visible = arr(hand["visible"]).first { int(dict($0)["seatIndex"]) == i }
        let showCards = visible != nil && p?["seatIndex"] != nil

        return VStack(spacing: 6) {
            HStack(spacing: 4) {
                Text(isBot ? "🤖" : (online ? "🟢" : "⚪️"))
                Text(str(s["nickname"])).font(.subheadline.weight(.semibold)).foregroundColor(isMe ? .yellow : .white)
                    .lineLimit(1)
            }
            if showCards {
                HStack(spacing: -6) {
                    ForEach(cardsFrom(dict(visible)["cards"]), id: \.id) { c in
                        CardView(card: c, width: 34)
                    }
                }
            } else if let st = p, int(st["seatIndex"]) == i, state != "folded" {
                HStack(spacing: -6) {
                    ForEach(0..<3, id: \.self) { _ in CardView(faceUp: false, width: 34) }
                }
            } else {
                Text(seatStatus(s, i, state)).font(.caption2).foregroundColor(.white.opacity(0.5)).frame(height: 48)
            }
            HStack(spacing: 8) {
                if bet > 0 { Text("注 \(bet)").font(.caption2).foregroundColor(.orange) }
                Text("\(chips)").font(.caption2).foregroundColor(.white.opacity(0.6))
            }
            if myTurn && compareTargets().contains(i) {
                Button("比牌") { Task { await model.req("game.compare", ["targetSeat": i]) } }
                    .font(.caption2).padding(.horizontal, 10).padding(.vertical, 4)
                    .background(Color.purple).foregroundColor(.white).cornerRadius(8)
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity)
        .background(Color.white.opacity(isMe ? 0.16 : 0.07))
        .cornerRadius(12)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(isMe ? Color.yellow.opacity(0.7) : Color.clear, lineWidth: 1.5))
    }

    private func emptySeat(_ i: Int) -> some View {
        VStack(spacing: 6) {
            Image(systemName: "plus").foregroundColor(.white.opacity(0.3))
            Text("空位").font(.caption2).foregroundColor(.white.opacity(0.4))
        }
        .padding(8).frame(maxWidth: .infinity, minHeight: 100)
        .background(Color.white.opacity(0.04)).cornerRadius(12)
        .onTapGesture {
            if mySeat < 0 { Task { await model.req("seat.sit", ["seatIndex": i]) } }
        }
    }

    private func seatStatus(_ s: JSONObject, _ i: Int, _ state: String) -> String {
        if isOwner && bool(s["ready"]) { return "已准备" }
        if bool(s["isBot"]) { return "机器人" }
        if !bool(s["online"]) { return "掉线" }
        if state == "folded" { return "已弃牌" }
        if phase == "waiting" { return bool(s["ready"]) ? "已准备" : "未准备" }
        return ""
    }

    // 我的手牌区
    private var myCardsSection: some View {
        VStack(spacing: 8) {
            if myCards.isEmpty {
                Text(str(view["phase"]) == "playing" ? "闷牌中（点看牌）" : "等待开局")
                    .font(.subheadline).foregroundColor(.white.opacity(0.6))
            } else {
                HStack(spacing: -8) {
                    ForEach(myCards, id: \.id) { c in CardView(card: c, width: 56) }
                }
                Text("我的牌型：\(typeName(myType))").font(.subheadline.weight(.bold)).foregroundColor(.yellow)
            }
        }.frame(minHeight: 100)
    }

    // 操作按钮
    private var actionSection: some View {
        VStack(spacing: 10) {
            if myTurn && !hand.isEmpty {
                HStack(spacing: 10) {
                    if bool(hand["canLook"]) {
                        btn("看牌", .blue) { Task { await model.req("game.look") } }
                    }
                    let call = dict(actions["call"])
                    if !call.isEmpty {
                        btn("跟注 \(int(call["cost"]))", .green) { Task { await model.req("game.call") } }
                    }
                    if bool(hand["canFold"]) {
                        btn("弃牌", .gray) { Task { await model.req("game.fold") } }
                    }
                    let allIn = dict(actions["allIn"])
                    if !allIn.isEmpty {
                        btn("全下 \(int(allIn["cost"]))", .orange) { Task { await model.req("game.allIn") } }
                    }
                }
                // 加注档位
                let raise = arr(actions["raise"]).map { dict($0) }
                if !raise.isEmpty {
                    VStack(spacing: 6) {
                        Text("加注到").font(.caption2).foregroundColor(.white.opacity(0.6))
                        HStack(spacing: 8) {
                            ForEach(0..<raise.count, id: \.self) { ri in
                                Button("\(int(raise[ri]["to"]))") { Task { await model.req("game.raise", ["to": int(raise[ri]["to"])]) } }
                                    .font(.caption.weight(.semibold)).padding(.horizontal, 12).padding(.vertical, 7)
                                    .background(Color.red.opacity(0.85)).foregroundColor(.white).cornerRadius(8)
                            }
                        }
                    }
                }
            } else if phase == "playing" {
                Text("等待其他玩家操作…").font(.caption).foregroundColor(.white.opacity(0.5))
            }
        }.padding(.horizontal, 16)
    }

    private func btn(_ title: String, _ color: Color, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.subheadline.weight(.semibold)).padding(.horizontal, 14).padding(.vertical, 10)
                .background(color).foregroundColor(.white).cornerRadius(9)
        }
    }

    private func compareTargets() -> [Int] {
        arr(dict(actions["compare"])["targets"]).map { int($0) }
    }

    // 准备 / 开始 / 机器人 / 下一局
    private var phaseSection: some View {
        VStack(spacing: 10) {
            if phase == "waiting" {
                HStack(spacing: 10) {
                    if mySeat >= 0 && !isOwner {
                        let myReady = mySeat < seats.count ? bool(dict(seats[mySeat])["ready"]) : false
                        btn(myReady ? "取消准备" : "准备", .green) {
                            Task { await model.req("room.ready", ["ready": !myReady]) }
                        }
                    } else if mySeat < 0 {
                        btn("坐下", .blue) { Task { await model.req("seat.sit", ["seatIndex": firstEmptySeat()]) } }
                    }
                    if isOwner { btn("开始游戏", .red) { Task { await model.req("room.start") } } }
                }
                if isOwner {
                    btn("添加机器人", .purple) { Task { await model.req("room.addBot") } }
                }
            } else if phase == "finished" {
                HStack(spacing: 10) {
                    if isOwner { btn("下一局", .red) { Task { await model.req("room.restart") } } }
                    btn("返回大厅", .gray) { model.ws.disconnect(); model.stage = .lobby }
                }
            }
        }.padding(.horizontal, 16).padding(.bottom, 20)
    }

    private func firstEmptySeat() -> Int {
        for i in 0..<max(seats.count, 2) {
            if i >= seats.count || dict(seats[i]).isEmpty { return i }
        }
        return 0
    }

    private func summaryBox(_ s: JSONObject) -> some View {
        VStack(spacing: 6) {
            Text("本局结算").font(.headline).foregroundColor(.yellow)
            ForEach(0..<arr(s["deltas"]).count, id: \.self) { di in
                let d = dict(arr(s["deltas"])[di])
                HStack {
                    Text(str(d["nickname"])).foregroundColor(.white)
                    Spacer()
                    let net = int(d["net"])
                    Text(net >= 0 ? "+\(net)" : "\(net)").foregroundColor(net >= 0 ? .green : .red)
                }.font(.subheadline)
            }
        }.padding().background(Color.white.opacity(0.08)).cornerRadius(12).padding(.horizontal, 16)
    }
}

// 安全下标
extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
