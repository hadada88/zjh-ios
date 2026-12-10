import SwiftUI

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

@MainActor
class OnlineModel: ObservableObject {
    @Published var stage: OnlineStage = .menu
    @Published var token = UserDefaults.standard.string(forKey: NetConfig.tokenKey) ?? ""
    @Published var user = AuthUser()
    @Published var ws = WSClient()
    @Published var roomCodeInput = ""
    @Published var toast = ""
    @Published var busy = false

    init() {
        if !token.isEmpty {
            Task { await restore() }
        }
    }

    func showToast(_ m: String) {
        toast = m
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 2_200_000_000)
            if toast == m { toast = "" }
        }
    }

    func restore() async {
        do {
            user = try await HttpAPI.shared.me(token)
            ws.connect(token: token)
            stage = .lobby
        } catch {
            self.token = ""
            UserDefaults.standard.removeObject(forKey: NetConfig.tokenKey)
            stage = .auth
        }
    }

    func doLogin(_ u: String, _ p: String, register: Bool) async {
        guard !u.isEmpty && !p.isEmpty else { showToast("请输入账号和密码"); return }
        busy = true
        do {
            let r = register ? try await HttpAPI.shared.register(u, p) : try await HttpAPI.shared.login(u, p)
            token = r.token
            user = r.user
            UserDefaults.standard.set(r.token, forKey: NetConfig.tokenKey)
            ws.connect(token: token)
            stage = .lobby
        } catch {
            showToast(error.localizedDescription)
        }
        busy = false
    }

    func logout() {
        token = ""
        UserDefaults.standard.removeObject(forKey: NetConfig.tokenKey)
        ws.disconnect()
        stage = .auth
    }

    func createRoom() async {
        busy = true
        do {
            let code = try await HttpAPI.shared.createRoom(token)
            enterRoom(code)
        } catch { showToast(error.localizedDescription) }
        busy = false
    }

    func enterRoom(_ code: String) {
        let c = code.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !c.isEmpty else { showToast("请输入房间号"); return }
        stage = .room(code: c)
        Task { @MainActor in
            do {
                _ = try await ws.joinRoom(c)
            } catch { showToast(error.localizedDescription) }
        }
    }

    func req(_ action: String, _ data: JSONObject = [:]) async {
        do { _ = try await ws.request(action, data) }
        catch { showToast(error.localizedDescription) }
    }
}

// 联机根视图
struct OnlineView: View {
    @StateObject private var model = OnlineModel()

    var body: some View {
        ZStack {
            switch model.stage {
            case .menu:
                OnlineMenu(model: model)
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
    }
}

// 入口菜单：单机 / 联机
struct OnlineMenu: View {
    @ObservedObject var model: OnlineModel
    @AppStorage("zjh_mode") private var mode = ""
    var body: some View {
        VStack(spacing: 30) {
            Spacer()
            Text("炸金花").font(.system(size: 52, weight: .heavy)).foregroundColor(.yellow)
            Text("选择与好友联网对战，或单机练习").font(.subheadline).foregroundColor(.white.opacity(0.7))
            VStack(spacing: 16) {
                Button {
                    mode = "online"
                    model.stage = model.token.isEmpty ? .auth : .lobby
                    if !model.token.isEmpty { Task { await model.restore() } }
                } label: {
                    Label("联网对战", systemImage: "wifi").font(.headline).frame(maxWidth: .infinity).padding(16)
                        .background(Color.red).foregroundColor(.white).cornerRadius(12)
                }
                Button {
                    mode = "offline"
                } label: {
                    Label("单机练习", systemImage: "gamecontroller").font(.headline).frame(maxWidth: .infinity).padding(16)
                        .background(Color.white.opacity(0.12)).foregroundColor(.white).cornerRadius(12)
                }
            }
            .padding(.horizontal, 40)
            Spacer()
        }
    }
}

// 登录 / 注册
struct AuthView: View {
    @ObservedObject var model: OnlineModel
    @State private var username = ""
    @State private var password = ""
    @State private var isRegister = false
    @State private var lastCrash: String? = CrashGuard.take()
    var body: some View {
        VStack(spacing: 20) {
            Spacer()
            Text("炸金花").font(.system(size: 46, weight: .heavy)).foregroundColor(.yellow)
            Text(isRegister ? "注册新账号" : "登录账号").font(.title2).foregroundColor(.white)
            if let crash = lastCrash {
                Text("上次异常：\(crash)").font(.caption2).foregroundColor(.orange)
                    .padding(.horizontal).onTapGesture { lastCrash = nil }
            }
            VStack(spacing: 12) {
                TextField("账号（3-16 位字母数字）", text: $username)
                    .textFieldStyle(.roundedBorder).autocapitalization(.none).disableAutocorrection(true)
                SecureField("密码（至少 4 位）", text: $password)
                    .textFieldStyle(.roundedBorder)
            }
            .padding(.horizontal, 40)
            Button {
                Task { await model.doLogin(username, password, register: isRegister) }
            } label: {
                if model.busy { ProgressView().frame(maxWidth: .infinity).padding(14) }
                else { Text(isRegister ? "注册并进入" : "登录").font(.headline).frame(maxWidth: .infinity).padding(14) }
            }
            .background(Color.red).foregroundColor(.white).cornerRadius(10).padding(.horizontal, 40)
            .disabled(model.busy)
            Button(isRegister ? "已有账号？去登录" : "没有账号？去注册") {
                isRegister.toggle()
            }.font(.subheadline).foregroundColor(.yellow)
            Button("返回") { model.stage = .menu }.font(.subheadline).foregroundColor(.white.opacity(0.6))
            Spacer()
        }
    }
}

// 大厅
struct LobbyView: View {
    @ObservedObject var model: OnlineModel
    var body: some View {
        VStack(spacing: 22) {
            HStack {
                Text("大厅").font(.title.bold()).foregroundColor(.white)
                Spacer()
                Text(model.user.nickname).font(.subheadline).foregroundColor(.white.opacity(0.7))
            }.padding(.horizontal)
            VStack(spacing: 16) {
                Image(systemName: "wifi").font(.system(size: 40)).foregroundColor(.green)
                Text("已连接 · \(model.ws.statusText)").font(.subheadline).foregroundColor(.white.opacity(0.7))
            }.padding(.top, 20)

            VStack(spacing: 14) {
                Button {
                    Task { await model.createRoom() }
                } label: {
                    Label("创建房间", systemImage: "plus.circle.fill").font(.headline).frame(maxWidth: .infinity).padding(16)
                        .background(Color.red).foregroundColor(.white).cornerRadius(12)
                }
                HStack {
                    TextField("输入 8 位房间号", text: $model.roomCodeInput)
                        .textFieldStyle(.roundedBorder).autocapitalization(.none).disableAutocorrection(true)
                    Button("加入") { model.enterRoom(model.roomCodeInput) }
                        .font(.headline).padding(.horizontal, 20).padding(.vertical, 12)
                        .background(Color.blue).foregroundColor(.white).cornerRadius(10)
                }
            }.padding(.horizontal, 24)

            Spacer()
            Button("退出登录") { model.logout() }.font(.subheadline).foregroundColor(.white.opacity(0.5))
        }
        .padding(.top, 20)
    }
}
