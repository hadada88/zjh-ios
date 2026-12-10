import Foundation
import Combine
import UIKit

// MARK: - 配置

enum NetConfig {
    static let base = "https://a18b94715f62f9633.app.workbuddy.host"
    static let sharecode = "TC6ESOBIAY"
    static let tokenKey = "zjh_online_token"

    static func url(_ path: String, token: String? = nil) -> URL? {
        guard var c = URLComponents(string: base + path) else { return nil }
        var items = [URLQueryItem(name: "sharecode", value: sharecode)]
        if let t = token, !t.isEmpty { items.append(URLQueryItem(name: "token", value: t)) }
        c.queryItems = items
        return c.url
    }

    static func wsURL(token: String) -> URL? {
        guard var c = URLComponents(string: base + "/ws") else { return nil }
        // 关键：URLSessionWebSocketTask 只接受 ws / wss，用 https 会抛 NSGenericException 崩溃
        if c.scheme == "https" { c.scheme = "wss" }
        else if c.scheme == "http" { c.scheme = "ws" }
        guard c.scheme == "wss" || c.scheme == "ws" else { return nil }
        c.queryItems = [
            URLQueryItem(name: "token", value: token),
            URLQueryItem(name: "sharecode", value: sharecode),
        ]
        return c.url
    }
}

// MARK: - JSON 工具

typealias JSONObject = [String: Any]

func dict(_ any: Any?) -> JSONObject { any as? JSONObject ?? [:] }
/// 服务器返回的 null 会被解析成 NSNull（而不是 nil），用 if let 判断会误命中，这里显式排除
func dictOrNil(_ any: Any?) -> JSONObject? {
    guard let any = any, !(any is NSNull) else { return nil }
    guard let d = any as? JSONObject, !d.isEmpty else { return nil }
    return d
}
func arr(_ any: Any?) -> [Any] { any as? [Any] ?? [] }
func str(_ any: Any?) -> String { any as? String ?? "" }
func int(_ any: Any?) -> Int {
    if let n = any as? Int { return n }
    if let d = any as? Double { return Int(d) }
    if let n = any as? NSNumber { return n.intValue }
    if let s = any as? String { return Int(s) ?? 0 }
    return 0
}
func bool(_ any: Any?) -> Bool {
    if let b = any as? Bool { return b }
    if let n = any as? NSNumber { return n.boolValue }
    return false
}

struct AuthUser {
    var userId = ""
    var username = ""
    var nickname = ""
}

/// 大厅「我的房间」条目
struct MyRoom: Identifiable {
    let code: String
    let phase: String
    let seated: Int
    let spectators: Int
    let online: Int
    let hands: Int

    var id: String { code }

    var phaseText: String {
        switch phase {
        case "waiting": return "等待开局"
        case "playing": return "对局中"
        case "finished": return "已结束"
        default: return phase
        }
    }

    var playing: Bool { phase == "playing" }

    static func list(from o: JSONObject) -> [MyRoom] {
        arr(o["rooms"]).map { item in
            let d = dict(item)
            return MyRoom(code: str(d["code"]),
                          phase: str(d["phase"]),
                          seated: int(d["seated"]),
                          spectators: int(d["spectators"]),
                          online: int(d["online"]),
                          hands: int(d["hands"]))
        }
    }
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

// MARK: - HTTP（纯回调）

final class HttpAPI {
    static let shared = HttpAPI()

    private let session: URLSession

    private init() {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 15
        cfg.timeoutIntervalForResource = 25
        cfg.waitsForConnectivity = false
        cfg.requestCachePolicy = .reloadIgnoringLocalCacheData
        session = URLSession(configuration: cfg)
    }

    func request(_ path: String,
                 method: String = "GET",
                 body: JSONObject? = nil,
                 token: String? = nil,
                 completion: @escaping (Result<JSONObject, NetError>) -> Void) {

        Trace.log("HTTP> \(method) \(path)")

        guard let url = NetConfig.url(path, token: token) else {
            Trace.log("HTTP< url build failed")
            DispatchQueue.main.async { completion(.failure(.network("地址构造失败"))) }
            return
        }

        var req = URLRequest(url: url)
        req.httpMethod = method
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.timeoutInterval = 15
        if let b = body { req.httpBody = try? JSONSerialization.data(withJSONObject: b) }

        let task = session.dataTask(with: req) { data, resp, err in
            if let err = err {
                Trace.log("HTTP< fail \(err.localizedDescription)")
                DispatchQueue.main.async { completion(.failure(.network(err.localizedDescription))) }
                return
            }
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            var obj: JSONObject = [:]
            if let d = data,
               let anyObj = try? JSONSerialization.jsonObject(with: d),
               let parsed = anyObj as? JSONObject {
                obj = parsed
            }
            Trace.log("HTTP< \(code) \(path)")

            if code < 200 || code >= 300 || (obj["ok"] as? Bool) == false {
                let e = dict(obj["error"])
                let msg = str(e["message"]).isEmpty ? "请求失败（HTTP \(code)）" : str(e["message"])
                DispatchQueue.main.async { completion(.failure(.http(code, msg))) }
                return
            }
            DispatchQueue.main.async { completion(.success(obj)) }
        }
        task.resume()
    }

    private func authResult(_ o: JSONObject) -> (String, AuthUser) {
        let uo = dict(o["user"])
        return (str(o["token"]),
                AuthUser(userId: str(uo["userId"]),
                         username: str(uo["username"]),
                         nickname: str(uo["nickname"])))
    }

    func login(_ u: String, _ p: String,
               completion: @escaping (Result<(String, AuthUser), NetError>) -> Void) {
        request("/api/login", method: "POST", body: ["username": u, "password": p]) { [weak self] r in
            switch r {
            case .failure(let e): completion(.failure(e))
            case .success(let o): completion(.success(self?.authResult(o) ?? ("", AuthUser())))
            }
        }
    }

    func register(_ u: String, _ p: String,
                  completion: @escaping (Result<(String, AuthUser), NetError>) -> Void) {
        request("/api/register", method: "POST", body: ["username": u, "password": p]) { [weak self] r in
            switch r {
            case .failure(let e): completion(.failure(e))
            case .success(let o): completion(.success(self?.authResult(o) ?? ("", AuthUser())))
            }
        }
    }

    func me(_ token: String, completion: @escaping (Result<AuthUser, NetError>) -> Void) {
        request("/api/me", token: token) { r in
            switch r {
            case .failure(let e): completion(.failure(e))
            case .success(let o):
                let uo = dict(o["user"])
                completion(.success(AuthUser(userId: str(uo["userId"]),
                                             username: str(uo["username"]),
                                             nickname: str(uo["nickname"]))))
            }
        }
    }

    func createRoom(_ token: String, completion: @escaping (Result<String, NetError>) -> Void) {
        request("/api/rooms", method: "POST", body: ["config": [String: Any]()], token: token) { r in
            switch r {
            case .failure(let e): completion(.failure(e))
            case .success(let o): completion(.success(str(o["code"])))
            }
        }
    }

    /// 我名下还在的房间
    func myRooms(_ token: String, completion: @escaping (Result<[MyRoom], NetError>) -> Void) {
        request("/api/rooms/mine", token: token) { r in
            switch r {
            case .failure(let e): completion(.failure(e))
            case .success(let o): completion(.success(MyRoom.list(from: o)))
            }
        }
    }

    /// 解散自己的房间（房主）
    func deleteRoom(_ code: String, token: String, completion: @escaping (Result<Void, NetError>) -> Void) {
        request("/api/rooms/\(code)", method: "DELETE", token: token) { r in
            switch r {
            case .failure(let e): completion(.failure(e))
            case .success: completion(.success(()))
            }
        }
    }
}

// MARK: - WebSocket（回调 + 握手就绪队列）

final class WSClient: NSObject, ObservableObject, URLSessionWebSocketDelegate {
    @Published var connected = false
    @Published var state: JSONObject? = nil
    @Published var lastEvent: JSONObject? = nil
    @Published var statusText = "未连接"
    /// WS 握手是否完成（didOpen 回调后置 true）
    @Published var ready = false

    private var task: URLSessionWebSocketTask?
    private var token = ""
    private var seq = 0
    private var pending: [String: (Result<JSONObject, NetError>) -> Void] = [:]

    private struct OutItem {
        let id: String
        let action: String
        let data: JSONObject
        let completion: (Result<JSONObject, NetError>) -> Void
    }
    /// 未就绪时暂存的请求，握手完成后自动补发（解决"进房间就提示连接中"）
    private var outbox: [OutItem] = []

    private var pingTimer: Timer?
    private var retryTimer: Timer?
    private var watchdog: Timer?
    private var retry = 0
    private var wanted = false
    private var roomCode: String?
    private var session: URLSession!
    /// 最后一次收到服务端任何消息的时间，用于识别"假死连接"
    private var lastRecv = Date()
    /// 是否已经安排了重连，避免 didClose / receive 失败重复触发
    private var reconnectScheduled = false

    override init() {
        super.init()
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 30
        session = URLSession(configuration: cfg, delegate: self, delegateQueue: nil)
        // 回到前台时连接通常已被系统掐断，主动检查并重连（不用 ScenePhase，避免并发运行时依赖）
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(appDidBecomeActive),
            name: UIApplication.didBecomeActiveNotification,
            object: nil
        )
    }

    @objc private func appDidBecomeActive() {
        guard wanted else { return }
        let stale = Date().timeIntervalSince(lastRecv) > 6
        if task == nil || stale || !ready {
            Trace.log("ws.foreground reopen stale=\(stale)")
            retry = 0
            reopen()
        }
    }

    // MARK: 主线程辅助

    private func onMain(_ block: @escaping () -> Void) {
        if Thread.isMainThread { block() } else { DispatchQueue.main.async(execute: block) }
    }

    private func makeTimer(_ interval: TimeInterval, repeats: Bool, _ handler: @escaping () -> Void) -> Timer {
        let t = Timer(timeInterval: interval, repeats: repeats) { _ in handler() }
        RunLoop.main.add(t, forMode: .common)
        return t
    }

    // MARK: URLSessionWebSocketDelegate

    func urlSession(_ session: URLSession,
                    webSocketTask: URLSessionWebSocketTask,
                    didOpenWithProtocol p: String?) {
        onMain { [weak self] in
            guard let self = self else { return }
            Trace.log("ws.didOpen")
            self.ready = true
            self.statusText = "已连接"
            self.retry = 0
            self.reconnectScheduled = false
            self.lastRecv = Date()
            self.flushOutbox()
            // 断线重连后自动回到原房间（服务端保留座位，只会被标记离线）
            if let c = self.roomCode, self.state != nil {
                Trace.log("ws.rejoin \(c)")
                self.request("room.join", ["code": c]) { _ in }
            }
        }
    }

    func urlSession(_ session: URLSession,
                    webSocketTask: URLSessionWebSocketTask,
                    didCloseWith closeCode: URLSessionWebSocketTask.CloseCode,
                    reason: Data?) {
        onMain { [weak self] in
            guard let self = self else { return }
            Trace.log("ws.didClose \(closeCode.rawValue)")
            self.ready = false
            self.connected = false
            if self.wanted { self.onClosed() }
        }
    }

    // MARK: 连接管理

    func connect(token: String) {
        self.token = token
        wanted = true
        ready = false
        Trace.log("ws.connect")
        open()
    }

    func disconnect() {
        wanted = false
        ready = false
        roomCode = nil
        stopTimers()
        task?.cancel(with: .goingAway, reason: nil)
        task = nil
        connected = false
        statusText = "未连接"
        let p = pending; pending.removeAll()
        for (_, cb) in p { cb(.failure(.ws("连接已断开"))) }
        let q = outbox; outbox.removeAll()
        for it in q { it.completion(.failure(.ws("连接已断开"))) }
    }

    private func stopTimers() {
        pingTimer?.invalidate(); pingTimer = nil
        retryTimer?.invalidate(); retryTimer = nil
        watchdog?.invalidate(); watchdog = nil
    }

    /// 立即丢弃当前连接并重连（不做退避），用于假死检测与回到前台
    private func reopen() {
        task?.cancel(with: .goingAway, reason: nil)
        task = nil
        ready = false
        connected = false
        reconnectScheduled = false
        retryTimer?.invalidate(); retryTimer = nil
        pingTimer?.invalidate(); pingTimer = nil
        open()
    }

    /// 假死看门狗：超过 45 秒没收到任何消息就判定连接已废，主动重连
    private func startWatchdog() {
        watchdog?.invalidate()
        watchdog = makeTimer(15, repeats: true) { [weak self] in
            guard let self = self, self.wanted, self.task != nil else { return }
            let idle = Date().timeIntervalSince(self.lastRecv)
            if idle > 45 {
                Trace.log("ws.watchdog idle=\(Int(idle))s")
                self.statusText = "重连中…"
                self.reopen()
            }
        }
    }

    private func open() {
        guard wanted, !token.isEmpty else { return }
        guard let url = NetConfig.wsURL(token: token) else {
            Trace.log("ws.open url build failed")
            statusText = "连接地址异常"
            return
        }
        guard url.scheme == "wss" || url.scheme == "ws" else {
            Trace.log("ws.open invalid scheme=\(url.scheme ?? "nil")")
            statusText = "连接地址异常"
            return
        }
        task?.cancel(with: .goingAway, reason: nil)
        ready = false
        let t = session.webSocketTask(with: url)
        task = t
        t.resume()
        statusText = "连接中…"
        Trace.log("ws.open resume")
        lastRecv = Date()
        receiveLoop(t)
        startPing()
        startWatchdog()
    }

    private func startPing() {
        pingTimer?.invalidate()
        pingTimer = makeTimer(15, repeats: true) { [weak self] in
            self?.sendRaw(["type": "ping"])
        }
    }

    private func receiveLoop(_ t: URLSessionWebSocketTask) {
        t.receive { [weak self] result in
            guard let self = self else { return }
            self.onMain {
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
                case .failure(let err):
                    Trace.log("ws.receive fail \(err.localizedDescription)")
                    if self.task === t { self.onClosed() }
                }
            }
        }
    }

    private func onClosed() {
        task = nil
        connected = false
        ready = false
        let p = pending; pending.removeAll()
        for (_, cb) in p { cb(.failure(.ws("连接已断开"))) }
        let q = outbox; outbox.removeAll()
        for it in q { it.completion(.failure(.ws("连接已断开，请重进房间"))) }
        pingTimer?.invalidate(); pingTimer = nil
        watchdog?.invalidate(); watchdog = nil
        guard wanted, !reconnectScheduled else { return }
        reconnectScheduled = true
        retry += 1
        let delay = min(pow(2.0, Double(min(retry, 4))), 10.0)
        statusText = "重连中…"
        Trace.log("ws.reconnect in \(Int(delay))s (try \(retry))")
        retryTimer = makeTimer(delay, repeats: false) { [weak self] in
            guard let self = self else { return }
            self.reconnectScheduled = false
            self.open()
        }
    }

    private func handle(_ text: String) {
        lastRecv = Date()
        guard let d = text.data(using: .utf8),
              let o = (try? JSONSerialization.jsonObject(with: d)) as? JSONObject else { return }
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
            ready = true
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
            task?.cancel(with: .goingAway, reason: nil)
        default:
            break
        }
    }

    private func sendRaw(_ obj: JSONObject) {
        guard let t = task, t.state == .running,
              let d = try? JSONSerialization.data(withJSONObject: obj) else { return }
        t.send(.data(d)) { err in
            if let err = err { Trace.log("ws.send fail \(err.localizedDescription)") }
        }
    }

    // MARK: 请求

    func request(_ action: String, _ data: JSONObject = [:],
                 completion: @escaping (Result<JSONObject, NetError>) -> Void) {
        guard wanted else {
            completion(.failure(.ws("未连接")))
            return
        }
        seq += 1
        let id = "c-\(seq)"

        if !ready || task == nil {
            // 握手未完成：排队，等 didOpen 后自动补发
            Trace.log("ws.queue \(action)")
            outbox.append(OutItem(id: id, action: action, data: data, completion: completion))
            _ = makeTimer(12, repeats: false) { [weak self] in
                guard let self = self else { return }
                if let idx = self.outbox.firstIndex(where: { $0.id == id }) {
                    let it = self.outbox.remove(at: idx)
                    it.completion(.failure(.ws("连接超时，请检查网络后重试")))
                }
            }
            return
        }
        sendRequest(id: id, action: action, data: data, completion: completion)
    }

    private func sendRequest(id: String, action: String, data: JSONObject,
                            completion: @escaping (Result<JSONObject, NetError>) -> Void) {
        pending[id] = completion
        sendRaw(["type": "req", "id": id, "action": action, "data": data])
        _ = makeTimer(10, repeats: false) { [weak self] in
            guard let self = self else { return }
            if let cb = self.pending.removeValue(forKey: id) {
                cb(.failure(.ws("请求超时")))
            }
        }
    }

    private func flushOutbox() {
        guard ready else { return }
        let items = outbox
        outbox.removeAll()
        if !items.isEmpty { Trace.log("ws.flush \(items.count)") }
        for it in items {
            sendRequest(id: it.id, action: it.action, data: it.data, completion: it.completion)
        }
    }

    func joinRoom(_ code: String, completion: @escaping (Result<JSONObject, NetError>) -> Void) {
        roomCode = code
        request("room.join", ["code": code], completion: completion)
    }

    func rejoinIfNeeded() {
        if let c = roomCode {
            request("room.join", ["code": c]) { _ in }
        }
    }
}
