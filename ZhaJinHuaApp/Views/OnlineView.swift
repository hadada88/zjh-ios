import SwiftUI
import Combine

// 把服务端牌面 {r,s} 转成 Card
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
    default: return "单张"
    }
}

// 联机流程状态机
enum OnlineStage: Equatable {
    case menu
    case auth
    case lobby
    case room(code: String)
}

// MARK: - 状态机（纯回调，不使用 async/await）

final class OnlineModel: ObservableObject {
    @Published var stage: OnlineStage = .menu
    @Published var token: String
    @Published var user = AuthUser()
    @Published var ws = WSClient()
    @Published var roomCodeInput = ""
    @Published var toast = ""
    @Published var busy = false

    private var bag = Set<AnyCancellable>()

    init() {
        token = UserDefaults.standard.string(forKey: NetConfig.tokenKey) ?? ""
        Trace.log("model.init tokenLen=\(token.count)")
        // 把 ws 的内部变化转发给视图，保证房间页实时刷新
        ws.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &bag)
    }

    func showToast(_ m: String) {
        toast = m
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) { [weak self] in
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
        Trace.log("login.tap register=\(register) user=\(u)")
        let done: (Result<(String, AuthUser), NetError>) -> Void = { [weak self] r in
            guard let self = self else { return }
            self.busy = false
            switch r {
            case .failure(let e):
                Trace.log("login.fail \(e.localizedDescription)")
                self.showToast(e.localizedDescription)
            case .success(let pair):
                Trace.log("login.ok tokenLen=\(pair.0.count)")
                self.token = pair.0
                self.user = pair.1
                UserDefaults.standard.set(pair.0, forKey: NetConfig.tokenKey)
                self.ws.connect(token: pair.0)
                self.stage = .lobby
            }
        }
        if register { HttpAPI.shared.register(u, p, completion: done) }
        else { HttpAPI.shared.login(u, p, completion: done) }
    }

    func logout() {
        token = ""
        UserDefaults.standard.removeObject(forKey: NetConfig.tokenKey)
        ws.disconnect()
        stage = .auth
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
                self.enterRoom(code)
            case .failure(let e):
                self.showToast(e.localizedDescription)
            }
        }
    }

    func enterRoom(_ code: String) {
        let c = code.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !c.isEmpty else { showToast("请输入房间号"); return }
        stage = .room(code: c)
        ws.joinRoom(c) { [weak self] r in
            if case .failure(let e) = r { self?.showToast(e.localizedDescription) }
        }
    }

    func req(_ action: String, _ data: JSONObject = [:]) {
        ws.request(action, data) { [weak self] r in
            if case .failure(let e) = r { self?.showToast(e.localizedDescription) }
        }
    }
}

// MARK: - 联机根视图

struct OnlineView: View {
    @Binding var mode: String
    @StateObject private var model = OnlineModel()

    var body: some View {
        ZStack {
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
                        .font(.system(size: 14))
                        .foregroundColor(.white)
                        .padding(.horizontal, 20).padding(.vertical, 12)
                        .background(Color.black.opacity(0.8))
                        .cornerRadius(22)
                        .padding(.bottom, 60)
                }
                .allowsHitTesting(false)
            }
        }
        .onAppear { Trace.log("view.online appear stage=\(model.stage)") }
    }
}

// MARK: - 入口菜单

struct OnlineMenu: View {
    @ObservedObject var model: OnlineModel
    @Binding var mode: String

    var body: some View {
        VStack(spacing: 30) {
            Spacer()
            Text("炸金花").font(.system(size: 52, weight: .heavy)).foregroundColor(.yellow)
            Text("选择与好友联网对战，或单机练习").font(.subheadline).foregroundColor(.white.opacity(0.7))
            VStack(spacing: 16) {
                Button {
                    mode = "online"
                    UserDefaults.standard.set("online", forKey: "zjh_mode")
                    model.stage = model.token.isEmpty ? .auth : .lobby
                    if !model.token.isEmpty { model.restore() }
                } label: {
                    Label("联网对战", systemImage: "wifi").font(.headline).frame(maxWidth: .infinity).padding(16)
                        .background(Color.red).foregroundColor(.white).cornerRadius(12)
                }
                Button {
                    mode = "offline"
                    UserDefaults.standard.set("offline", forKey: "zjh_mode")
                } label: {
                    Label("单机练习", systemImage: "gamecontroller").font(.headline).frame(maxWidth: .infinity).padding(16)
                        .background(Color.white.opacity(0.12)).foregroundColor(.white).cornerRadius(12)
                }
                if !model.token.isEmpty {
                    Button {
                        model.stage = .lobby
                        model.restore()
                    } label: {
                        Text("继续上次账号").font(.subheadline).foregroundColor(.yellow)
                    }
                }
            }
            .padding(.horizontal, 40)
            Spacer()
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
        VStack(spacing: 20) {
            Spacer()
            Text("炸金花").font(.system(size: 46, weight: .heavy)).foregroundColor(.yellow)
            Text(isRegister ? "注册新账号" : "登录账号").font(.title2).foregroundColor(.white)
            VStack(spacing: 12) {
                TextField("账号（3-16 位字母数字）", text: $username)
                    .textFieldStyle(.roundedBorder)
                    .autocapitalization(.none)
                    .disableAutocorrection(true)
                SecureField("密码（至少 4 位）", text: $password)
                    .textFieldStyle(.roundedBorder)
            }
            .padding(.horizontal, 40)
            Button {
                model.doLogin(username, password, register: isRegister)
            } label: {
                Group {
                    if model.busy {
                        ProgressView().padding(14)
                    } else {
                        Text(isRegister ? "注册并进入" : "登录").font(.headline).padding(14)
                    }
                }
                .frame(maxWidth: .infinity)
                .background(Color.red)
                .foregroundColor(.white)
                .cornerRadius(10)
            }
            .padding(.horizontal, 40)
            .disabled(model.busy)
            Button(isRegister ? "已有账号？去登录" : "没有账号？去注册") {
                isRegister.toggle()
            }.font(.subheadline).foregroundColor(.yellow)
            Button("返回") { model.stage = .menu }
                .font(.subheadline).foregroundColor(.white.opacity(0.6))
            Spacer()
        }
        .onAppear { Trace.log("view.auth appear") }
    }
}

// MARK: - 大厅

struct LobbyView: View {
    @ObservedObject var model: OnlineModel

    var body: some View {
        VStack(spacing: 22) {
            HStack {
                Text("大厅").font(.title.bold()).foregroundColor(.white)
                Spacer()
                Text(model.user.nickname.isEmpty ? model.user.username : model.user.nickname)
                    .font(.subheadline).foregroundColor(.white.opacity(0.7))
            }.padding(.horizontal)
            VStack(spacing: 16) {
                Image(systemName: "wifi").font(.system(size: 40)).foregroundColor(.green)
                Text("已连接 · \(model.ws.statusText)").font(.subheadline).foregroundColor(.white.opacity(0.7))
            }.padding(.top, 20)

            VStack(spacing: 14) {
                Button {
                    model.createRoom()
                } label: {
                    Label("创建房间", systemImage: "plus.circle.fill").font(.headline)
                        .frame(maxWidth: .infinity).padding(16)
                        .background(Color.red).foregroundColor(.white).cornerRadius(12)
                }
                HStack {
                    TextField("输入 8 位房间号", text: $model.roomCodeInput)
                        .textFieldStyle(.roundedBorder)
                        .autocapitalization(.none)
                        .disableAutocorrection(true)
                    Button("加入") { model.enterRoom(model.roomCodeInput) }
                        .font(.headline).padding(.horizontal, 20).padding(.vertical, 12)
                        .background(Color.blue).foregroundColor(.white).cornerRadius(10)
                }
            }.padding(.horizontal, 24)

            Spacer()
            Button("退出登录") { model.logout() }
                .font(.subheadline).foregroundColor(.white.opacity(0.5))
        }
        .padding(.top, 20)
        .onAppear { Trace.log("view.lobby appear") }
    }
}
