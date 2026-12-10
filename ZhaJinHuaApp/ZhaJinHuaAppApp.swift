import SwiftUI

@main
struct ZhaJinHuaAppApp: App {
    @AppStorage("zjh_mode") private var mode = "online"
    @StateObject private var engine = GameEngine()
    @State private var crashReport: String? = nil

    init() {
        CrashGuard.install()
        // 启动时若发现崩溃报告，先显示出来；同时清掉 token 避免恢复流程再次崩溃形成死循环
        if let crash = CrashGuard.readCrash() {
            crashReport = crash
            CrashGuard.clearCrash()
            UserDefaults.standard.removeObject(forKey: NetConfig.tokenKey)
        }
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if let crash = crashReport {
                    CrashReportView(crash: crash) { crashReport = nil }
                } else if mode == "online" {
                    OnlineView()
                } else {
                    OfflineWrapper(engine: engine, mode: $mode)
                }
            }
        }
    }
}

// 崩溃报告页：把原因直接展示给用户，可复制
struct CrashReportView: View {
    let crash: String
    let onDismiss: () -> Void
    var body: some View {
        VStack(spacing: 18) {
            Spacer()
            Text("⚠️ 上次异常退出").font(.title2.bold()).foregroundColor(.orange)
            Text(crash)
                .font(.system(size: 14, design: .monospaced))
                .foregroundColor(.white)
                .padding()
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.white.opacity(0.08))
                .cornerRadius(10)
                .padding(.horizontal, 24)
            Text("请把上面的内容截图发给开发者，帮助定位问题")
                .font(.caption).foregroundColor(.white.opacity(0.6)).multilineTextAlignment(.center)
            Button("我已记录，继续") { onDismiss() }
                .font(.headline).padding(.horizontal, 30).padding(.vertical, 12)
                .background(Color.red).foregroundColor(.white).cornerRadius(10)
            Spacer()
        }
        .background(Color(red: 0.08, green: 0.06, blue: 0.06).ignoresSafeArea())
    }
}

// 单机模式外壳，加一个返回按钮切换到联机
struct OfflineWrapper: View {
    @ObservedObject var engine: GameEngine
    @Binding var mode: String
    var body: some View {
        ZStack(alignment: .topLeading) {
            GameView(engine: engine)
            Button {
                mode = "online"
            } label: {
                Image(systemName: "wifi").font(.system(size: 18))
                    .foregroundColor(.white).padding(10)
                    .background(Color.black.opacity(0.4)).clipShape(Circle())
            }
            .padding(12)
        }
    }
}
