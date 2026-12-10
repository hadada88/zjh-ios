import SwiftUI

@main
struct ZhaJinHuaAppApp: App {
    @AppStorage("zjh_mode") private var mode = "online"
    @StateObject private var engine = GameEngine()

    init() {
        CrashGuard.install()
    }

    var body: some Scene {
        WindowGroup {
            if mode == "online" {
                OnlineView()
            } else {
                // 单机模式：退出到模式选择
                OfflineWrapper(engine: engine, mode: $mode)
            }
        }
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
