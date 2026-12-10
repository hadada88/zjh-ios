import Foundation
import Combine

// 联机后端（发布平台的公开网关）。所有请求都带 sharecode 过网关鉴权，token 走 query。
enum NetConfig {
    static let base = "https://a18b94715f62f9633.app.workbuddy.host"
    static let sharecode = "TC6ESOBIAY"
    static let tokenKey = "zjh_online_token"

    static func url(_ path: String, token: String? = nil) -> URL {
        var c = URLComponents(string: base + path)!
        var items = [URLQueryItem(name: "sharecode", value: sharecode)]
        if let t = token, !t.isEmpty { items.append(URLQueryItem(name: "token", value: t)) }
        c.queryItems = items
        return c.url!
    }
    static func wsURL(token: String) -> URL {
        var c = URLComponents(string: base + "/ws")!
        c.queryItems = [
            URLQueryItem(name: "token", value: token),
            URLQueryItem(name: "sharecode", value: sharecode),
        ]
        return c.url!
    }
}

// 轻量 JSON 解析助手
typealias JSONObject = [String: Any]

func dict(_ any: Any?) -> JSONObject { any as? JSONObject ?? [:] }
func arr(_ any: Any?) -> [Any] { any as? [Any] ?? [] }
func str(_ any: Any?) -> String { any as? String ?? "" }
func int(_ any: Any?) -> Int {
    if let n = any as? Int { return n }
    if let d = any as? Double { return Int(d) }
    if let n = any as? NSNumber { return n.intValue }
    return 0
}
func bool(_ any: Any?) -> Bool { any as? Bool ?? false }

struct AuthUser {
    var userId = ""
    var username = ""
    var nickname = ""
}

enum NetError: LocalizedError {
    case http(Int, String)
    case network(String)
    case ws(String)
    var errorDescription: String? {
        switch self {
        case .http(_, let m), .network(let m), .ws(let m): return m
        }
    }
}

// HTTP API（async/await，iOS 15+）
class HttpAPI {
    static let shared = HttpAPI()

    func request(_ path: String, method: String = "GET", body: JSONObject? = nil, token: String? = nil) async throws -> JSONObject {
        var req = URLRequest(url: NetConfig.url(path, token: token))
        req.httpMethod = method
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.timeoutInterval = 15
        if let b = body { req.httpBody = try? JSONSerialization.data(withJSONObject: b) }
        // 用 dataTask + continuation（iOS 13+），避免 iOS 15 专属的 data(for:) 在旧系统触发 unrecognized selector 崩溃
        let (data, resp): (Data, URLResponse) = try await withCheckedThrowingContinuation { (cont: CheckedContinuation<(Data, URLResponse), Error>) in
            URLSession.shared.dataTask(with: req) { d, r, e in
                if let e = e { cont.resume(throwing: NetError.network(e.localizedDescription)) }
                else if let d = d, let r = r { cont.resume(returning: (d, r)) }
                else { cont.resume(throwing: NetError.network("网络无响应")) }
            }.resume()
        }
        let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
        let obj = (try? JSONSerialization.jsonObject(with: data) as? JSONObject) ?? [:]
        if code < 200 || code >= 300 || obj["ok"] as? Bool == false {
            let e = dict(obj["error"])
            let msg = str(e["message"]).isEmpty ? "请求失败（\(code)）" : str(e["message"])
            throw NetError.http(code, msg)
        }
        return obj
    }

    func login(_ u: String, _ p: String) async throws -> (token: String, user: AuthUser) {
        let o = try await request("/api/login", method: "POST", body: ["username": u, "password": p])
        let uo = dict(o["user"])
        return (str(o["token"]), AuthUser(userId: str(uo["userId"]), username: str(uo["username"]), nickname: str(uo["nickname"])))
    }

    func register(_ u: String, _ p: String) async throws -> (token: String, user: AuthUser) {
        let o = try await request("/api/register", method: "POST", body: ["username": u, "password": p])
        let uo = dict(o["user"])
        return (str(o["token"]), AuthUser(userId: str(uo["userId"]), username: str(uo["username"]), nickname: str(uo["nickname"])))
    }

    func me(_ token: String) async throws -> AuthUser {
        let o = try await request("/api/me", token: token)
        let uo = dict(o["user"])
        return AuthUser(userId: str(uo["userId"]), username: str(uo["username"]), nickname: str(uo["nickname"]))
    }

    func createRoom(_ token: String) async throws -> String {
        let o = try await request("/api/rooms", method: "POST", body: ["config": [:]], token: token)
        return str(o["code"])
    }
}

// WebSocket 客户端：请求-响应匹配 + state/event 推送 + 心跳 + 重连
@MainActor
class WSClient: ObservableObject {
    @Published var connected = false
    @Published var state: JSONObject? = nil
    @Published var lastEvent: JSONObject? = nil
    @Published var statusText = "未连接"

    private var task: URLSessionWebSocketTask?
    private var token = ""
    private var seq = 0
    private var pending: [String: (Result<JSONObject, NetError>) -> Void] = [:]
    private var pingTimer: Timer?
    private var retryTimer: Timer?
    private var retry = 0
    private var wanted = false
    private var roomCode: String? = nil
    private var session: URLSession!

    init() { session = URLSession(configuration: .default) }

    func connect(token: String) {
        self.token = token
        wanted = true
        open()
    }

    func disconnect() {
        wanted = false
        roomCode = nil
        stopTimers()
        task?.cancel()
        task = nil
        connected = false
        let p = pending; pending.removeAll()
        for (_, cb) in p { cb(.failure(.ws("连接已断开"))) }
    }

    private func stopTimers() {
        pingTimer?.invalidate(); pingTimer = nil
        retryTimer?.invalidate(); retryTimer = nil
    }

    private func open() {
        guard wanted, !token.isEmpty else { return }
        task?.cancel()
        let t = session.webSocketTask(with: NetConfig.wsURL(token: token))
        task = t
        t.resume()
        statusText = "连接中…"
        receiveLoop(t)
        startPing()
    }

    private func startPing() {
        pingTimer?.invalidate()
        pingTimer = Timer.scheduledTimer(withTimeInterval: 20, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            Task { @MainActor in
                self.sendRaw(["type": "ping"])
            }
        }
    }

    private func receiveLoop(_ t: URLSessionWebSocketTask) {
        t.receive { [weak self] result in
            guard let self = self else { return }
            Task { @MainActor in
                switch result {
                case .success(let msg):
                    var text = ""
                    switch msg {
                    case .string(let s): text = s
                    case .data(let d): text = String(data: d, encoding: .utf8) ?? ""
                    @unknown default: break
                    }
                    self.handle(text)
                    if self.task === t { self.receiveLoop(t) }
                case .failure:
                    if self.task === t { self.onClosed() }
                }
            }
        }
    }

    private func onClosed() {
        task = nil
        connected = false
        let p = pending; pending.removeAll()
        for (_, cb) in p { cb(.failure(.ws("连接已断开"))) }
        pingTimer?.invalidate(); pingTimer = nil
        guard wanted else { return }
        retry += 1
        let delay = min(Double(pow(2.0, Double(min(retry, 4)))), 10.0)
        statusText = "重连中…"
        retryTimer = Timer.scheduledTimer(withTimeInterval: delay, repeats: false) { [weak self] _ in
            Task { @MainActor in self?.open() }
        }
    }

    private func handle(_ text: String) {
        guard let d = text.data(using: .utf8),
              let o = (try? JSONSerialization.jsonObject(with: d) as? JSONObject) else { return }
        switch str(o["type"]) {
        case "res":
            let id = str(o["id"])
            guard let cb = pending.removeValue(forKey: id) else { return }
            if bool(o["ok"]) { cb(.success(dict(o["data"]))) }
            else {
                let e = dict(o["error"])
                cb(.failure(.ws(str(e["message"]).isEmpty ? "操作失败" : str(e["message"]))))
            }
        case "state":
            connected = true
            retry = 0
            statusText = "已连接"
            state = dict(o["data"])
        case "event":
            lastEvent = dict(o["data"])
        case "pong":
            break
        case "replaced":
            statusText = "账号在别处登录"
            wanted = false
            task?.cancel()
        default:
            break
        }
    }

    private func sendRaw(_ obj: JSONObject) {
        guard let t = task, t.state == .running,
              let d = try? JSONSerialization.data(withJSONObject: obj) else { return }
        t.send(.data(d)) { _ in }
    }

    func request(_ action: String, _ data: JSONObject = [:]) async throws -> JSONObject {
        guard let t = task, t.state == .running else { throw NetError.ws("连接中，请稍后再试") }
        seq += 1
        let id = "c-\(seq)"
        return try await withCheckedThrowingContinuation { cont in
            pending[id] = { result in cont.resume(with: result) }
            sendRaw(["type": "req", "id": id, "action": action, "data": data])
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 10_000_000_000)
                if let cb = self.pending.removeValue(forKey: id) {
                    cb(.failure(.ws("请求超时")))
                }
            }
        }
    }

    func joinRoom(_ code: String) async throws -> JSONObject {
        roomCode = code
        return try await request("room.join", ["code": code])
    }

    func rejoinIfNeeded() {
        if let c = roomCode { Task { @MainActor in _ = try? await joinRoom(c) } }
    }
}
