import SwiftUI

// MARK: - 房间页（视觉对齐网页版 RoomScreen.vue）

struct OnlineRoomView: View {
    @ObservedObject var model: OnlineModel
    let code: String
    /// 已手动关闭过的结算弹窗标识（同一份结算不再重复弹出）
    @State private var closedSummaryKey = ""
    /// 已收起的单局结果（按局号去重）
    @State private var closedHandKey = ""

    private var view: JSONObject { model.ws.state ?? [:] }
    private var hand: JSONObject { dict(view["hand"]) }
    private var seats: [Any] { arr(view["seats"]) }
    private var me: JSONObject { dict(view["me"]) }
    private var phase: String { str(view["phase"]) }
    private var isOwner: Bool { bool(me["isOwner"]) }
    private var actions: JSONObject { dict(hand["actions"]) }
    private var myCards: [Card] { cardsFrom(hand["myCards"]) }
    private var myType: String { str(dict(hand["myCards"])["label"]) }
    private var players: [JSONObject] { arr(hand["players"]).map { dict($0) } }
    private var visible: [JSONObject] { arr(hand["visible"]).map { dict($0) } }
    private var pot: Int { int(hand["pot"]) }
    private var currentBet: Int { int(hand["currentBet"]) }
    private var turnSeat: Int { int(hand["turnSeat"]) }
    private var handNo: Int { max(1, int(view["handNo"])) }

    /// 未入座时 me.seatIndex 为 null，不能当成 0 号座
    private var seatedIndex: Int? {
        guard let v = me["seatIndex"], !(v is NSNull) else { return nil }
        return int(v)
    }
    private var mySeat: Int { seatedIndex ?? -1 }
    private var myTurn: Bool { turnSeat == mySeat && mySeat >= 0 }
    private var seatCount: Int { 15 }

    /// 单局结果（本局结束、下一局未开始时才有值）
    private var handResult: JSONObject? { dictOrNil(hand["result"]) }

    /// 结算数据：仅在本局真正结算后、且内容非空时才算有效
    private var summaryData: JSONObject? {
        guard phase == "finished" else { return nil }
        return dictOrNil(view["summary"])
    }
    private var summaryKey: String {
        guard let d = summaryData else { return "" }
        return "\(int(d["sessionNo"]))|\(int(d["endedAt"]))|\(int(d["handsPlayed"]))"
    }
    /// 需要弹出的结算浮层（已关闭过的不再弹）
    private var showSummary: JSONObject? {
        guard let d = summaryData else { return nil }
        return summaryKey == closedSummaryKey ? nil : d
    }

    var body: some View {
        ZStack {
            RoomBackground()
            VStack(spacing: 0) {
                topBar
                GeometryReader { geo in
                    tableLayer(geo.size)
                }
                bottomPanel
            }
            if let sm = showSummary {
                summaryOverlay(sm)
            } else if let r = handResult, phase != "finished", closedHandKey != "\(handNo)" {
                VStack {
                    Spacer()
                    resultOverlay(r)
                }
                .padding(.bottom, 182)
            }
        }
    }

    // MARK: 顶栏

    private var topBar: some View {
        HStack(spacing: 10) {
            Button {
                model.ws.disconnect()
                model.stage = .lobby
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 16, weight: .semibold))
                    .frame(width: 34, height: 34)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text("房间 \(code.uppercased())")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(Theme.text)
                HStack(spacing: 4) {
                    Circle()
                        .fill(model.ws.connected ? Theme.ok : Theme.danger)
                        .frame(width: 5, height: 5)
                    Text("\(model.ws.statusText) · 第 \(handNo) 局")
                        .font(.system(size: 10))
                        .foregroundColor(Theme.muted)
                }
            }
            Spacer()
            Button {
                UIPasteboard.general.string = code
                model.showToast("房间号已复制")
            } label: {
                Image(systemName: "doc.on.doc")
                    .font(.system(size: 14))
                    .frame(width: 34, height: 34)
            }
        }
        .foregroundColor(Theme.text)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Color.black.opacity(0.35))
        .overlay(Rectangle().fill(Theme.line).frame(height: 1), alignment: .bottom)
    }

    // MARK: 牌桌

    private func tableLayer(_ size: CGSize) -> some View {
        let cx = size.width / 2
        let cy = size.height / 2 - 4
        let a = min(size.width * 0.40, 152)
        let b = min(size.height * 0.41, 190)

        return ZStack {
            // 木纹外框
            Ellipse()
                .fill(LinearGradient(colors: [Theme.woodTop,
                                              Color(red: 0.306, green: 0.176, blue: 0.071),
                                              Theme.woodDeep],
                                     startPoint: .top, endPoint: .bottom))
                .frame(width: a * 2 + 30, height: b * 2 + 30)
                .shadow(color: .black.opacity(0.6), radius: 16, x: 0, y: 10)

            // 绒布
            Ellipse()
                .fill(RadialGradient(
                    colors: [Theme.feltMid,
                             Color(red: 0.106, green: 0.455, blue: 0.286),
                             Color(red: 0.067, green: 0.322, blue: 0.204),
                             Theme.feltDeep],
                    center: .init(x: 0.5, y: 0.42), startRadius: 8, endRadius: a * 1.5))
                .frame(width: a * 2, height: b * 2)
                .overlay(Ellipse().stroke(Color(red: 0.831, green: 0.675, blue: 0.333), lineWidth: 2))
                .shadow(color: .black.opacity(0.5), radius: 10, x: 0, y: 4)

            // 桌面水印
            Text("炸金花")
                .font(.system(size: 20, weight: .black))
                .foregroundColor(.white.opacity(0.12))
                .position(x: cx, y: cy - b * 0.42)

            // 奖池
            VStack(spacing: 2) {
                Text("奖池").font(.system(size: 10)).foregroundColor(Theme.muted)
                Text("\(pot)")
                    .font(.system(size: 26, weight: .heavy))
                    .foregroundColor(Theme.goldL)
                if phase == "playing" {
                    Text("当前注 \(currentBet)")
                        .font(.system(size: 10))
                        .foregroundColor(Theme.muted)
                } else if phase == "waiting" {
                    Text("等待开始").font(.system(size: 10)).foregroundColor(Theme.muted)
                }
            }
            .position(x: cx, y: cy)

            // 座位
            ForEach(0..<seatCount, id: \.self) { i in
                seatCard(i)
                    .position(seatPoint(i, cx: cx, cy: cy, a: a, b: b))
            }
        }
        .frame(width: size.width, height: size.height)
    }

    /// 椭圆跑道：我的座位固定在正下方，其余顺时针排列
    private func seatPoint(_ i: Int, cx: CGFloat, cy: CGFloat, a: CGFloat, b: CGFloat) -> CGPoint {
        let n = seatCount
        let base = mySeat >= 0 ? mySeat : 0
        let k = ((i - base) % n + n) % n
        let ang = Double.pi / 2 + Double(k) * (2 * Double.pi / Double(n))
        return CGPoint(x: cx + a * CGFloat(cos(ang)), y: cy + b * CGFloat(sin(ang)))
    }

    // MARK: 座位

    private func seatCard(_ i: Int) -> some View {
        let s: JSONObject = i < seats.count ? dict(seats[i]) : [:]
        let occupied = !s.isEmpty
        let isMe = i == mySeat
        let p = players.first { int($0["seatIndex"]) == i }
        let pstate = str(p?["state"] ?? "")
        let vis = visible.first { int($0["seatIndex"]) == i }
        let chips = int(s["chips"])
        let nick = str(s["nickname"])
        let isBot = bool(s["isBot"])
        let online = bool(s["online"])
        let ready = bool(s["ready"])
        let isTurn = turnSeat == i
        let canCompare = myTurn && i != mySeat &&
            arr(dict(actions["compare"])["targets"]).map { int($0) }.contains(i)

        return VStack(spacing: 2) {
            ZStack {
                Circle()
                    .fill(LinearGradient(colors: [Color(red: 0.18, green: 0.45, blue: 0.33),
                                                  Color(red: 0.09, green: 0.28, blue: 0.20)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 30, height: 30)
                    .overlay(Circle().stroke(occupied ? Theme.line : Color.white.opacity(0.15),
                                             lineWidth: isMe || isTurn ? 1.8 : 1))
                if occupied {
                    Text(isBot ? "🤖" : String(nick.prefix(1)).uppercased())
                        .font(.system(size: isBot ? 13 : 12, weight: .bold))
                        .foregroundColor(Theme.text)
                } else {
                    Image(systemName: "plus")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(Color.white.opacity(0.32))
                }

                if occupied && pstate == "folded" {
                    Text("弃")
                        .font(.system(size: 7, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 3).padding(.vertical, 1)
                        .background(Color.black.opacity(0.7))
                        .clipShape(Capsule())
                        .offset(y: 17)
                } else if occupied && ready && phase == "waiting" {
                    Text("备")
                        .font(.system(size: 7, weight: .bold))
                        .foregroundColor(Color(red: 0.05, green: 0.2, blue: 0.12))
                        .padding(.horizontal, 3).padding(.vertical, 1)
                        .background(Theme.ok)
                        .clipShape(Capsule())
                        .offset(y: 17)
                } else if occupied && !online && !isBot {
                    Text("离线")
                        .font(.system(size: 6, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 3).padding(.vertical, 1)
                        .background(Theme.danger.opacity(0.85))
                        .clipShape(Capsule())
                        .offset(y: 17)
                }
            }

            if occupied {
                HStack(spacing: 1) {
                    if i == 0 && isOwner { Text("♛").font(.system(size: 7)).foregroundColor(Theme.gold) }
                    Text(nick)
                        .font(.system(size: 8.5, weight: .semibold))
                        .foregroundColor(isMe ? Theme.goldL : Theme.text)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .frame(maxWidth: 50)
                }
                Text("\(chips)")
                    .font(.system(size: 8, weight: .medium))
                    .foregroundColor(Theme.gold.opacity(0.9))
            }

            if let v = vis {
                let cs = cardsFrom(dict(v)["cards"])
                if !cs.isEmpty {
                    HStack(spacing: -4) {
                        ForEach(cs) { c in CardView(card: c, width: 13) }
                    }
                }
            }

            if canCompare {
                Text("比牌")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .background(Theme.danger)
                    .clipShape(Capsule())
                    .onTapGesture { model.req("game.compare", ["targetSeat": i]) }
            }
        }
        .frame(width: 56)
        .padding(.vertical, 3)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(isMe ? Color.white.opacity(0.10) : Color.black.opacity(0.18))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(isTurn ? Theme.goldL : (isMe ? Theme.gold.opacity(0.7) : Color.clear),
                        lineWidth: isTurn ? 1.8 : 1.2)
        )
        .shadow(color: isTurn ? Theme.gold.opacity(0.6) : .clear, radius: isTurn ? 8 : 0)
        .onTapGesture {
            guard !occupied, mySeat < 0 else { return }
            model.req("seat.sit", ["seatIndex": i])
        }
    }

    // MARK: 底部面板

    private var bottomPanel: some View {
        VStack(spacing: 8) {
            handRow
            actionRow
            phaseRow
        }
        .padding(.horizontal, 12)
        .padding(.top, 6)
        .padding(.bottom, 6)
        .frame(maxWidth: .infinity)
        .background(
            LinearGradient(colors: [Color.black.opacity(0.05), Color.black.opacity(0.55)],
                           startPoint: .top, endPoint: .bottom)
        )
    }

    private var handRow: some View {
        Group {
            if !myCards.isEmpty {
                HStack(alignment: .center, spacing: 10) {
                    HStack(spacing: -12) {
                        ForEach(myCards) { c in CardView(card: c, width: 62) }
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text("我的牌型").font(.system(size: 10)).foregroundColor(Theme.muted)
                        Text(typeName(myType))
                            .font(.system(size: 17, weight: .heavy))
                            .foregroundColor(Theme.goldL)
                    }
                    Spacer()
                    if let idx = seatedIndex {
                        Text("座位 \(idx + 1)")
                            .font(.system(size: 10))
                            .foregroundColor(Theme.muted)
                    }
                }
            } else {
                HStack {
                    Text(phase == "playing" ? "闷牌中 · 点「看牌」查看底牌" : "等待开局…")
                        .font(.system(size: 12))
                        .foregroundColor(Theme.muted)
                    Spacer()
                }
            }
        }
        .frame(minHeight: 86)
    }

    private var actionRow: some View {
        Group {
            if myTurn && !hand.isEmpty {
                let call = dict(actions["call"])
                let allIn = dict(actions["allIn"])
                let raiseList = arr(actions["raise"]).map { dict($0) }
                VStack(spacing: 6) {
                    HStack(spacing: 8) {
                        if bool(hand["canLook"]) {
                            GradButton(title: "看牌", style: .blue) { model.req("game.look") }
                        }
                        if !call.isEmpty {
                            GradButton(title: "跟注 \(int(call["cost"]))", style: .green) { model.req("game.call") }
                        }
                        if bool(hand["canFold"]) {
                            GradButton(title: "弃牌", style: .gray) { model.req("game.fold") }
                        }
                        if !allIn.isEmpty {
                            GradButton(title: "全下 \(int(allIn["cost"]))", style: .gold) { model.req("game.allIn") }
                        }
                    }
                    if !raiseList.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                Text("加注到")
                                    .font(.system(size: 10))
                                    .foregroundColor(Theme.muted)
                                ForEach(0..<raiseList.count, id: \.self) { ri in
                                    Button {
                                        model.req("game.raise", ["to": int(raiseList[ri]["to"])])
                                    } label: {
                                        Text("\(int(raiseList[ri]["to"]))")
                                            .font(.system(size: 12, weight: .bold))
                                            .foregroundColor(Color(red: 0.23, green: 0.15, blue: 0.01))
                                            .padding(.horizontal, 12).padding(.vertical, 6)
                                            .background(LinearGradient(colors: [Theme.goldL, Theme.gold],
                                                                       startPoint: .top, endPoint: .bottom))
                                            .clipShape(Capsule())
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }
            } else if phase == "playing" {
                HStack {
                    Text(turnSeat >= 0 ? "等待其他玩家操作…" : "等待发牌…")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.muted)
                    Spacer()
                }
                .frame(minHeight: 42)
            }
        }
    }

    private var phaseRow: some View {
        Group {
            if phase == "waiting" {
                HStack(spacing: 8) {
                    if mySeat >= 0 && !isOwner {
                        let myReady = mySeat < seats.count ? bool(dict(seats[mySeat])["ready"]) : false
                        GradButton(title: myReady ? "取消准备" : "准备", style: myReady ? .gray : .green) {
                            model.req("room.ready", ["ready": !myReady])
                        }
                    } else if mySeat < 0 {
                        GradButton(title: "快速入座", style: .blue) {
                            model.req("seat.sit", ["seatIndex": firstEmptySeat()])
                        }
                    }
                    if isOwner {
                        GradButton(title: "开始游戏", style: .red) { model.req("room.start") }
                        GradButton(title: "加机器人", style: .gray) { model.req("room.addBot") }
                    }
                }
            } else if phase == "finished" {
                HStack(spacing: 8) {
                    if isOwner {
                        GradButton(title: "下一局", style: .red) { model.req("room.restart") }
                    }
                    GradButton(title: "返回大厅", style: .gray) {
                        model.ws.disconnect()
                        model.stage = .lobby
                    }
                }
            }
        }
    }

    private func firstEmptySeat() -> Int {
        for i in 0..<seatCount {
            if i >= seats.count || dict(seats[i]).isEmpty { return i }
        }
        return 0
    }

    // MARK: 单局结果

    private func resultOverlay(_ r: JSONObject) -> some View {
        let deltas = arr(r["deltas"]).map { dict($0) }
        let winners = arr(r["winners"]).map { int($0) }
        let winnerNames = players
            .filter { winners.contains(int($0["seatIndex"])) }
            .map { str($0["nickname"]) }

        return VStack(spacing: 0) {
            HStack(spacing: 6) {
                Text("第 \(handNo) 局结束")
                    .font(.system(size: 13, weight: .heavy))
                    .foregroundColor(Theme.goldL)
                Spacer(minLength: 4)
                Button {
                    closedHandKey = "\(handNo)"
                } label: {
                    Text("收起")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.muted)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
            .padding(.top, 10)
            .padding(.bottom, 5)

            Text(winnerNames.isEmpty ? "本局流局" : "赢家 · \(winnerNames.joined(separator: "、"))")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(Theme.text)
                .padding(.bottom, 8)

            VStack(spacing: 6) {
                ForEach(0..<players.count, id: \.self) { i in
                    resultRow(players[i], deltas: deltas, winners: winners)
                }
            }
            .padding(.horizontal, 10)

            if bool(r["showable"]) {
                Button {
                    model.req("game.show")
                } label: {
                    Text("亮牌给全场")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(Color(red: 0.227, green: 0.149, blue: 0.012))
                        .frame(maxWidth: .infinity, minHeight: 34)
                        .background(LinearGradient(colors: [Theme.goldL, Theme.gold, Theme.goldD],
                                                   startPoint: .top, endPoint: .bottom))
                        .clipShape(RoundedRectangle(cornerRadius: 9))
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 10)
                .padding(.top, 8)
            }
        }
        .padding(.bottom, 10)
        .frame(maxWidth: 330)
        .background(Color(red: 0.045, green: 0.11, blue: 0.086).opacity(0.97))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.line, lineWidth: 1))
        .shadow(color: .black.opacity(0.45), radius: 10, x: 0, y: 5)
    }

    private func resultRow(_ p: JSONObject, deltas: [JSONObject], winners: [Int]) -> some View {
        let seat = int(p["seatIndex"])
        let isWin = winners.contains(seat)
        let delta = deltas.first { int($0["seatIndex"]) == seat }.map { int($0["delta"]) } ?? 0
        let folded = str(p["state"]) == "folded"

        // 牌面：自己的走 myCards，别人的只有在比牌 / 亮牌 / 喜钱后才拿得到
        var cards: [Card] = []
        if seat == mySeat {
            cards = myCards
        } else if let v = visible.first(where: { int($0["seatIndex"]) == seat }) {
            cards = cardsFrom(dict(v)["cards"])
        }

        return HStack(spacing: 6) {
            Text(str(p["nickname"]))
                .font(.system(size: 11, weight: seat == mySeat ? .bold : .regular))
                .foregroundColor(isWin ? Theme.goldL : Theme.text)
                .frame(width: 58, alignment: .leading)
                .lineLimit(1)

            HStack(spacing: 0) {
                if folded {
                    Text("弃牌")
                        .font(.system(size: 9))
                        .foregroundColor(Theme.muted)
                } else if cards.isEmpty {
                    Text("未公开")
                        .font(.system(size: 9))
                        .foregroundColor(Theme.muted)
                } else {
                    HStack(spacing: -6) {
                        ForEach(cards) { c in CardView(card: c, width: 22) }
                    }
                }
            }
            .frame(width: 74, alignment: .leading)

            Spacer(minLength: 2)

            Text(delta >= 0 ? "+\(delta)" : "\(delta)")
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(delta >= 0 ? Theme.ok : Color(red: 1, green: 0.48, blue: 0.4))
        }
    }

    // MARK: 结算浮层

    private func summaryOverlay(_ s: JSONObject) -> some View {
        let players = arr(s["players"]).map { dict($0) }
        let myId = str(me["userId"])
        let myRow = players.first { str($0["userId"]) == myId }
        let myNet = myRow.map { int($0["net"]) } ?? 0
        let handsPlayed = int(s["handsPlayed"])
        let handsTotal = int(s["hands"])

        return ZStack {
            Color.black.opacity(0.62).ignoresSafeArea()
                .onTapGesture { closedSummaryKey = summaryKey }

            VStack(spacing: 14) {
                // 标题行 + 关闭按钮
                HStack(alignment: .top, spacing: 8) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("本局结算")
                            .font(.system(size: 18, weight: .heavy))
                            .foregroundColor(Theme.goldL)
                        Text("第 \(max(1, int(s["sessionNo"]))) 场 · \(handsPlayed)/\(max(handsPlayed, handsTotal)) 局 · \(endReasonText(s["endReason"]))")
                            .font(.system(size: 11))
                            .foregroundColor(Theme.muted)
                    }
                    Spacer(minLength: 4)
                    Button {
                        closedSummaryKey = summaryKey
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(Theme.muted)
                            .frame(width: 28, height: 28)
                            .background(Color.white.opacity(0.08))
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                }

                // 我的战绩
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("我的盈亏")
                        .font(.system(size: 12))
                        .foregroundColor(Theme.muted)
                    Text(myNet >= 0 ? "+\(myNet)" : "\(myNet)")
                        .font(.system(size: 26, weight: .heavy))
                        .foregroundColor(myNet >= 0 ? Theme.goldL : Color(red: 1, green: 0.48, blue: 0.4))
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                // 玩家明细
                if players.isEmpty {
                    Text("本局暂无战绩数据")
                        .font(.system(size: 13))
                        .foregroundColor(Theme.muted)
                        .padding(.vertical, 16)
                } else {
                    ScrollView {
                        VStack(spacing: 8) {
                            ForEach(0..<players.count, id: \.self) { i in
                                playerRow(players[i], isMe: str(players[i]["userId"]) == myId)
                            }
                        }
                        .padding(12)
                    }
                    .frame(maxHeight: 200)
                    .background(Color.white.opacity(0.06))
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.line, lineWidth: 1))
                }

                // 操作
                HStack(spacing: 8) {
                    if isOwner {
                        GradButton(title: "下一局", style: .red) {
                            closedSummaryKey = summaryKey
                            model.req("room.restart")
                        }
                    }
                    GradButton(title: "知道了", style: .gray) {
                        closedSummaryKey = summaryKey
                    }
                    GradButton(title: "大厅", style: .blue) {
                        closedSummaryKey = summaryKey
                        model.ws.disconnect()
                        model.stage = .lobby
                    }
                }
            }
            .padding(18)
            .frame(maxWidth: 330)
            .background(Color(red: 0.055, green: 0.125, blue: 0.098))
            .clipShape(RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(Theme.line, lineWidth: 1))
        }
    }

    private func playerRow(_ p: JSONObject, isMe: Bool) -> some View {
        let net = int(p["net"])
        let wins = int(p["wins"])
        let best = str(p["bestType"])
        return HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(str(p["nickname"]) + (isMe ? "（我）" : ""))
                    .font(.system(size: 13, weight: isMe ? .bold : .regular))
                    .foregroundColor(isMe ? Theme.goldL : Theme.text)
                HStack(spacing: 6) {
                    if !best.isEmpty {
                        Text(best).font(.system(size: 10)).foregroundColor(Theme.muted)
                    }
                    if wins > 0 {
                        Text("胜 \(wins)").font(.system(size: 10)).foregroundColor(Theme.ok)
                    }
                    Text("余 \(int(p["finalChips"]))")
                        .font(.system(size: 10))
                        .foregroundColor(Theme.muted)
                }
            }
            Spacer(minLength: 4)
            Text(net >= 0 ? "+\(net)" : "\(net)")
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(net >= 0 ? Theme.ok : Color(red: 1, green: 0.48, blue: 0.4))
        }
    }

    private func endReasonText(_ any: Any?) -> String {
        switch str(any) {
        case "completed": return "打满局数"
        case "owner": return "房主结束"
        case "busted": return "有人输光"
        default: return "本场结束"
        }
    }
}

// MARK: - 背景

struct RoomBackground: View {
    var body: some View {
        ZStack {
            Theme.bg
            RadialGradient(colors: [Theme.bgTop, Theme.bg.opacity(0.98)],
                           center: .init(x: 0.5, y: 0.05),
                           startRadius: 10, endRadius: 520)
        }
        .ignoresSafeArea()
    }
}
