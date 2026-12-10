import SwiftUI

@main
struct ZhaJinHuaAppApp: App {
    @State private var mode: String
    @StateObject private var engine = GameEngine()
    @State private var crashReport: String? = nil

    init() {
        // 1. 先装崩溃捕获（必须在任何业务代码之前）
        CrashGuard.install()

        // 2. 把上一轮日志转存为 prev，再开新会话
        Trace.beginSession()
        Trace.log("app.init begin")

        // 2.5 版本号变了就丢弃旧崩溃记录，避免升级后误报上一版的问题
        let build = (Bundle.main.infoDictionary?["CFBundleVersion"] as? String) ?? "0"
        let lastBuild = UserDefaults.standard.string(forKey: "zjh_build") ?? ""
        if lastBuild != build {
            CrashGuard.clearCrash()
            UserDefaults.standard.set(build, forKey: "zjh_build")
            Trace.log("build changed \(lastBuild) -> \(build), old crash log discarded")
        }

        // 3. 取上次异常记录（注意：@State 只能在 init 里用 _xxx = State(...) 赋值才生效）
        let prev = Trace.detectCrash()
        _crashReport = State(initialValue: prev)
        _mode = State(initialValue: UserDefaults.standard.string(forKey: "zjh_mode") ?? "online")

        // 4. 上次崩过，就清掉 token，避免一进 App 就自动恢复登录再次崩溃
        if prev != nil {
            UserDefaults.standard.removeObject(forKey: NetConfig.tokenKey)
            Trace.log("prev crash detected -> token cleared")
        }

        _ = NotificationCenter.default.addObserver(
            forName: UIApplication.willTerminateNotification,
            object: nil,
            queue: .main
        ) { _ in
            Trace.log("app.willTerminate")
        }
        _ = NotificationCenter.default.addObserver(
            forName: UIApplication.didEnterBackgroundNotification,
            object: nil,
            queue: .main
        ) { _ in
            Trace.log("app.background")
        }
        _ = NotificationCenter.default.addObserver(
            forName: UIApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { _ in
            Trace.log("app.active")
        }

        Trace.log("app.init done mode=\(_mode.wrappedValue) crash=\(prev == nil ? "no" : "yes")")
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if let crash = crashReport {
                    CrashReportView(crash: crash) {
                        CrashGuard.clearCrash()
                        crashReport = nil
                        Trace.log("crash.report dismissed")
                    }
                } else if mode == "online" {
                    OnlineView(mode: $mode)
                } else {
                    OfflineWrapper(engine: engine, mode: $mode)
                }
            }
        }
    }
}

// MARK: - 崩溃报告页

struct CrashReportView: View {
    let crash: String
    let onDismiss: () -> Void

    var body: some View {
        VStack(spacing: 18) {
            Spacer()
            Text("上次运行在中途停止了").font(.title3.bold()).foregroundColor(.orange)
            Text("下面是崩溃前最后几步记录，请截图发给开发者")
                .font(.caption).foregroundColor(.white.opacity(0.65))
                .multilineTextAlignment(.center)
            Text(crash)
                .font(.system(size: 12, design: .monospaced))
                .foregroundColor(.white)
                .padding()
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.white.opacity(0.08))
                .cornerRadius(10)
                .padding(.horizontal, 20)
            Button("我已记录，继续") { onDismiss() }
                .font(.headline).padding(.horizontal, 30).padding(.vertical, 12)
                .background(Color.red).foregroundColor(.white).cornerRadius(10)
            Spacer()
        }
        .background(Color(red: 0.08, green: 0.06, blue: 0.06).ignoresSafeArea())
    }
}

// MARK: - 单机模式外壳

struct OfflineWrapper: View {
    @ObservedObject var engine: GameEngine
    @Binding var mode: String

    var body: some View {
        ZStack(alignment: .topLeading) {
            GameView(engine: engine)
            Button {
                mode = "online"
                UserDefaults.standard.set("online", forKey: "zjh_mode")
            } label: {
                Image(systemName: "wifi").font(.system(size: 18))
                    .foregroundColor(.white).padding(10)
                    .background(Color.black.opacity(0.4)).clipShape(Circle())
            }
            .padding(12)
        }
    }
}
