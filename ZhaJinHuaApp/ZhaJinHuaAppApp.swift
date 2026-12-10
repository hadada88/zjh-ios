import SwiftUI

@main
struct ZhaJinHuaAppApp: App {
    @StateObject private var engine = GameEngine()

    var body: some Scene {
        WindowGroup {
            GameView(engine: engine)
        }
    }
}
