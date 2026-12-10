import Foundation

// 全局 C 函数指针（不能捕获上下文），signal handler 里只做最安全的写入
private func zjhSignalHandler(_ sig: Int32) {
    let name: String
    switch sig {
    case SIGABRT: name = "SIGABRT (运行时异常)"
    case SIGSEGV: name = "SIGSEGV (内存访问)"
    case SIGILL:  name = "SIGILL (非法指令)"
    default:      name = "Signal \(sig)"
    }
    UserDefaults.standard.set(name, forKey: "zjh_last_crash")
}

// 轻量崩溃捕获：把崩溃原因写入 UserDefaults，下次启动读出显示，避免无限闪退且便于定位
enum CrashGuard {
    static let crashKey = "zjh_last_crash"

    static func install() {
        NSSetUncaughtExceptionHandler { ex in
            UserDefaults.standard.set("EXC: \(ex.name) - \(ex.reason)", forKey: crashKey)
        }
        signal(SIGABRT, zjhSignalHandler)
        signal(SIGSEGV, zjhSignalHandler)
        signal(SIGILL,  zjhSignalHandler)
    }

    static func mark(_ s: String) {
        UserDefaults.standard.set(s, forKey: crashKey)
    }

    static func take() -> String? {
        let s = UserDefaults.standard.string(forKey: crashKey)
        if s != nil { UserDefaults.standard.removeObject(forKey: crashKey) }
        return s
    }
}
