import SwiftUI
import Combine

// MARK: - 服务端牌面 → Card

func cardsFrom(_ any: Any?) -> [Card] {
    let list = arr(dict(any)["cards"])
    return list.compactMap { item in
        let d = dict(item)
        let r = int(d["r"])
        guard r >= 2 && r <= 14 else { return nil }
        let s = str(d["s"])
        let suit: Suit = s == "s" ? .spade : s == "h" ? .heart : s == "c" ? .club : .diamond
        return Card(suit: suit, rank: r)
    }
}

func typeName(_ t: String) -> String {
    switch t {
    case "baozi": return "豹子"
    case "shunjin": return "顺金"
    case "jinhua": return "金花"
    case "shunzi": return "顺子"
    case "duizi": return "对子"
    case "single", "": return "单张"
    default: return "单张"
    }
}

// MARK: - 流程状态

enum OnlineStage: Equatable {
    case menu
    case auth
    case lobby
    case room(code: String)
}

// MARK: - 状态机（纯回调）

final class OnlineModel: ObservableObject {
    @Published var stage: OnlineStage = .menu
    @Published var token: String
    @Published var user = AuthUser()
    @Published var ws = WSClient()
    @Published var roomCodeInput = ""
    @Published var toast = ""
    @Published var busy = false
    @Published var myRooms: [MyRoom] = []

    private var bag = Set<AnyCancellable>()

    init() {
        token = UserDefaults.standard.string(forKey: NetConfig.tokenKey) ?? ""
        Trace.log("model.init tokenLen=\(token.count)")
        ws.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &bag)
    }

    func showToast(_ m: String) {
        toast = m
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) { [weak self] in
            guard let self = self else { return }
            if self.toast == m { self.toast = "" }
        }
    }

    func restore() {
        guard !token.isEmpty else { stage = .auth; return }
        Trace.log("restore.start")
        HttpAPI.shared.me(token) { [weak self] r in
            guard let self = self else { return }
            switch r {
            case .success(let u):
                Trace.log("restore.ok")
                self.user = u
                self.ws.connect(token: self.token)
                self.stage = .lobby
                self.loadMyRooms()
            case .failure(let e):
                Trace.log("restore.fail \(e.localizedDescription)")
                self.token = ""
                UserDefaults.standard.removeObject(forKey: NetConfig.tokenKey)
                self.stage = .auth
            }
        }
    }

    func doLogin(_ u: String, _ p: String, register: Bool) {
        guard !u.isEmpty && !p.isEmpty else { showToast("请输入账号和密码"); return }
        busy = true
        Trace.log("login.tap register=\(register)")
        let done: (Result<(String, AuthUser), NetError>) -> Void = { [weak self] r in
            guard let self = self else { return }
            self.busy = false
            switch r {
            case .failure(let e):
                Trace.log("login.fail \(e.localizedDescription)")
                self.showToast(e.localizedDescription)
            case .success(let pair):
                Trace.log("login.ok")
                self.token = pair.0
                self.user = pair.1
                UserDefaults.standard.set(pair.0, forKey: NetConfig.tokenKey)
                self.ws.connect(token: pair.0)
                self.stage = .lobby
                self.loadMyRooms()
            }
        }
        if register { HttpAPI.shared.register(u, p, completion: done) }
        else { HttpAPI.shared.login(u, p, completion: done) }
    }

    func logout() {
        token = ""
        UserDefaults.standard.removeObject(forKey: NetConfig.tokenKey)
        myRooms = []
        ws.disconnect()
        stage = .auth
    }

    /// 拉取「我的房间」列表
    func loadMyRooms() {
        guard !token.isEmpty else { return }
        HttpAPI.shared.myRooms(token) { [weak self] r in
            guard let self = self else { return }
            switch r {
            case .success(let list):
                self.myRooms = list
                Trace.log("myRooms \(list.count)")
            case .failure(let e):
                Trace.log("myRooms.fail \(e.localizedDescription)")
            }
        }
    }

    /// 解散自己的房间，立刻释放额度
    func deleteRoom(_ code: String) {
        HttpAPI.shared.deleteRoom(code, token: token) { [weak self] r in
            guard let self = self else { return }
            switch r {
            case .success:
                Trace.log("deleteRoom.ok \(code)")
                self.showToast("已解散房间 \(code.uppercased())")
                self.loadMyRooms()
            case .failure(let e):
                self.showToast(e.localizedDescription)
            }
        }
    }

    func createRoom() {
        busy = true
        Trace.log("createRoom.start")
        HttpAPI.shared.createRoom(token) { [weak self] r in
            guard let self = self else { return }
            self.busy = false
            switch r {
            case .success(let code):
                Trace.log("createRoom.ok \(code)")
                self.loadMyRooms()
                self.enterRoom(code)
            case .failure(let e):
                self.showToast(e.localizedDescription)
                self.loadMyRooms()
            }
        }
    }

    func enterRoom(_ code: String) {
        let c = code.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !c.isEmpty else { showToast("请输入房间号"); return }
        stage = .room(code: c)
        ws.joinRoom(c) { [weak self] r in
            guard let self = self else { return }
            if case .failure(let e) = r {
                Trace.log("join.fail \(e.localizedDescription)")
                self.showToast("进入房间失败：\(e.localizedDescription)")
                self.stage = .lobby
            }
        }
    }

    func req(_ action: String, _ data: JSONObject = [:]) {
        ws.request(action, data) { [weak self] r in
            if case .failure(let e) = r { self?.showToast(e.localizedDescription) }
        }
    }
}

// MARK: - 根视图

struct OnlineView: View {
    @Binding var mode: String
    @StateObject private var model = OnlineModel()

    var body: some View {
        ZStack {
            RoomBackground()
            switch model.stage {
            case .menu:
                OnlineMenu(model: model, mode: $mode)
            case .auth:
                AuthView(model: model)
            case .lobby:
                LobbyView(model: model)
            case .room(let code):
                OnlineRoomView(model: model, code: code)
            }
            if !model.toast.isEmpty {
                VStack {
                    Spacer()
                    Text(model.toast)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(Theme.text)
                        .padding(.horizontal, 18).padding(.vertical, 11)
                        .background(Color.black.opacity(0.85))
                        .overlay(RoundedRectangle(cornerRadius: 20).stroke(Theme.line, lineWidth: 1))
                        .clipShape(RoundedRectangle(cornerRadius: 20))
                        .padding(.bottom, 70)
                }
                .allowsHitTesting(false)
                .transition(.opacity)
            }
        }
    }
}

// MARK: - 输入框（深色风格）

struct DarkField: View {
    let placeholder: String
    @Binding var text: String
    var secure: Bool = false

    var body: some View {
        Group {
            if secure {
                SecureField(placeholder, text: $text)
            } else {
                TextField(placeholder, text: $text)
            }
        }
        .font(.system(size: 15))
        .foregroundColor(Theme.text)
        .padding(.horizontal, 14)
        .frame(height: 46)
        .background(Color.black.opacity(0.35))
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10)
            .stroke(Color.white.opacity(0.16), lineWidth: 1))
        .autocapitalization(.none)
        .disableAutocorrection(true)
    }
}

// MARK: - 金色主按钮

struct GoldBigButton: View {
    let title: String
    var enabled: Bool = true
    var loading: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Group {
                if loading {
                    ProgressView().progressViewStyle(.circular)
                } else {
                    Text(title).font(.system(size: 17, weight: .heavy))
                }
            }
            .foregroundColor(Color(red: 0.227, green: 0.149, blue: 0.012))
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(LinearGradient(colors: [Theme.goldL, Theme.gold, Theme.goldD],
                                       startPoint: .top, endPoint: .bottom))
            .clipShape(RoundedRectangle(cornerRadius: 13))
            .overlay(RoundedRectangle(cornerRadius: 13)
                .stroke(Color(red: 0.953, green: 0.820, blue: 0.478), lineWidth: 1))
            .shadow(color: .black.opacity(0.35), radius: 4, x: 0, y: 3)
        }
        .buttonStyle(.plain)
        .disabled(!enabled || loading)
        .opacity(enabled ? 1 : 0.45)
    }
}

// MARK: - 菜单

struct OnlineMenu: View {
    @ObservedObject var model: OnlineModel
    @Binding var mode: String

    var body: some View {
        VStack(spacing: 26) {
            Spacer()

            VStack(spacing: 8) {
                HStack(spacing: 6) {
                    Text("♠").foregroundColor(Theme.text.opacity(0.9))
                    Text("♥").foregroundColor(Color(red: 0.82, green: 0.13, blue: 0.18))
                    Text("♣").foregroundColor(Theme.text.opacity(0.9))
                    Text("♦").foregroundColor(Color(red: 0.82, green: 0.13, blue: 0.18))
                }
                .font(.system(size: 18))

                Text("炸金花")
                    .font(.system(size: 46, weight: .black))
                    .foregroundColor(Theme.goldL)
                    .shadow(color: Theme.goldD.opacity(0.6), radius: 8, x: 0, y: 3)

                Text("三张定输赢 · 与好友同桌开牌")
                    .font(.system(size: 12))
                    .foregroundColor(Theme.muted)
            }

            VStack(spacing: 12) {
                GoldBigButton(title: "联网对战") {
                    mode = "online"
                    UserDefaults.standard.set("online", forKey: "zjh_mode")
                    if model.token.isEmpty {
                        model.stage = .auth
                    } else {
                        model.stage = .lobby
                        model.restore()
                    }
                }

                Button {
                    mode = "offline"
                    UserDefaults.standard.set("offline", forKey: "zjh_mode")
                } label: {
                    Text("单机练习")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(Theme.text)
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .background(Color.white.opacity(0.10))
                        .clipShape(RoundedRectangle(cornerRadius: 13))
                        .overlay(RoundedRectangle(cornerRadius: 13)
                            .stroke(Color.white.opacity(0.16), lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 40)

            Spacer()

            Text("TrollStore 版 · v1.4")
                .font(.system(size: 10))
                .foregroundColor(Theme.muted.opacity(0.6))
                .padding(.bottom, 16)
        }
    }
}

// MARK: - 登录 / 注册

struct AuthView: View {
    @ObservedObject var model: OnlineModel
    @State private var username = ""
    @State private var password = ""
    @State private var isRegister = false

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                Spacer(minLength: 40)

                VStack(spacing: 6) {
                    Text(isRegister ? "注册新账号" : "登录账号")
                        .font(.system(size: 26, weight: .black))
                        .foregroundColor(Theme.goldL)
                    Text(isRegister ? "注册后自动进入大厅" : "输入账号密码继续")
                        .font(.system(size: 12))
                        .foregroundColor(Theme.muted)
                }

                VStack(spacing: 12) {
                    DarkField(placeholder: "账号（3-16 位字母数字）", text: $username)
                    DarkField(placeholder: "密码（至少 4 位）", text: $password, secure: true)
                }
                .padding(.top, 6)

                GoldBigButton(title: isRegister ? "注册并进入" : "登录",
                              loading: model.busy) {
                    model.doLogin(username, password, register: isRegister)
                }

                Button {
                    isRegister.toggle()
                } label: {
                    Text(isRegister ? "已有账号？去登录" : "没有账号？去注册")
                        .font(.system(size: 13))
                        .foregroundColor(Theme.gold)
                }
                .buttonStyle(.plain)

                Button {
                    model.stage = .menu
                } label: {
                    Text("返回")
                        .font(.system(size: 13))
                        .foregroundColor(Theme.muted)
                }
                .buttonStyle(.plain)

                Spacer(minLength: 30)
            }
            .padding(.horizontal, 36)
        }
    }
}

// MARK: - 大厅

struct LobbyView: View {
    @ObservedObject var model: OnlineModel

    private var displayName: String {
        model.user.nickname.isEmpty ? model.user.username : model.user.nickname
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                // 顶部用户卡
                HStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(LinearGradient(colors: [Color(red: 0.18, green: 0.45, blue: 0.33),
                                                          Color(red: 0.09, green: 0.28, blue: 0.20)],
                                                 startPoint: .topLeading, endPoint: .bottomTrailing))
                            .frame(width: 44, height: 44)
                            .overlay(Circle().stroke(Theme.line, lineWidth: 1))
                        Text(String(displayName.prefix(1)).uppercased())
                            .font(.system(size: 17, weight: .bold))
                            .foregroundColor(Theme.text)
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        Text(displayName)
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(Theme.text)
                        HStack(spacing: 4) {
                            Circle()
                                .fill(model.ws.connected ? Theme.ok : Color.orange)
                                .frame(width: 5, height: 5)
                            Text(model.ws.statusText)
                                .font(.system(size: 11))
                                .foregroundColor(Theme.muted)
                        }
                    }
                    Spacer()
                    Button {
                        model.logout()
                    } label: {
                        Text("退出")
                            .font(.system(size: 12))
                            .foregroundColor(Theme.muted)
                            .padding(.horizontal, 12).padding(.vertical, 7)
                            .overlay(Capsule().stroke(Color.white.opacity(0.18), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
                .padding(14)
                .background(Color.white.opacity(0.06))
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(Theme.line, lineWidth: 1))

                // 创建房间
                VStack(alignment: .leading, spacing: 10) {
                    Text("开一桌")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(Theme.muted)
                    GoldBigButton(title: "创建房间", loading: model.busy) {
                        model.createRoom()
                    }
                }
                .padding(14)
                .background(Color.white.opacity(0.06))
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(Theme.line, lineWidth: 1))

                // 我的房间：房主可以直接进去继续，或解散释放额度
                if !model.myRooms.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("我的房间")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(Theme.muted)
                            Spacer()
                            Text("\(model.myRooms.count) / 5")
                                .font(.system(size: 11))
                                .foregroundColor(Theme.muted.opacity(0.75))
                        }
                        VStack(spacing: 8) {
                            ForEach(model.myRooms) { room in
                                myRoomRow(room)
                            }
                        }
                    }
                    .padding(14)
                    .background(Color.white.opacity(0.06))
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(Theme.line, lineWidth: 1))
                }

                // 加入房间
                VStack(alignment: .leading, spacing: 10) {
                    Text("加入朋友的桌")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(Theme.muted)
                    HStack(spacing: 8) {
                        DarkField(placeholder: "输入 8 位房间号", text: $model.roomCodeInput)
                        Button {
                            model.enterRoom(model.roomCodeInput)
                        } label: {
                            Text("加入")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 20)
                                .frame(height: 46)
                                .background(LinearGradient(colors: [Color(red: 0.42, green: 0.71, blue: 1.0),
                                                                    Color(red: 0.18, green: 0.50, blue: 0.84)],
                                                           startPoint: .top, endPoint: .bottom))
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(14)
                .background(Color.white.opacity(0.06))
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(Theme.line, lineWidth: 1))

                Spacer(minLength: 20)
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
        }
        .onAppear { model.loadMyRooms() }
    }

    /// 一行「我的房间」
    private func myRoomRow(_ room: MyRoom) -> some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 3) {
                Text(room.code.uppercased())
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(Theme.text)
                HStack(spacing: 6) {
                    Text(room.phaseText)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(room.playing ? Theme.ok : Theme.gold)
                    Text("\(room.seated) 人")
                        .font(.system(size: 10))
                        .foregroundColor(Theme.muted)
                    Text("\(room.hands) 局")
                        .font(.system(size: 10))
                        .foregroundColor(Theme.muted)
                }
            }
            Spacer(minLength: 4)

            Button {
                model.deleteRoom(room.code)
            } label: {
                Text("解散")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.muted)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .overlay(Capsule().stroke(Color.white.opacity(0.16), lineWidth: 1))
            }
            .buttonStyle(.plain)

            Button {
                model.enterRoom(room.code)
            } label: {
                Text("进入")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 16)
                    .frame(height: 34)
                    .background(LinearGradient(colors: [Color(red: 0.373, green: 0.839, blue: 0.553),
                                                        Color(red: 0.122, green: 0.478, blue: 0.263)],
                                               startPoint: .top, endPoint: .bottom))
                    .clipShape(RoundedRectangle(cornerRadius: 9))
            }
            .buttonStyle(.plain)
        }
        .padding(10)
        .background(Color.black.opacity(0.22))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }
}
