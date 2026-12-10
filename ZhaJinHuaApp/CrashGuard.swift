import Foundation

private let zjhCrashKey = "zjh_last_crash"

// 全局 C 函数指针（不能捕获上下文）
private func zjhSignalHandler(_ sig: Int32) {
    let name: String
    switch sig {
    case SIGABRT: name = "SIGABRT (运行时异常)"
    case SIGSEGV: name = "SIGSEGV (内存访问)"
    case SIGILL:  name = "SIGILL (非法指令)"
    default:      name = "Signal \(sig)"
    }
    UserDefaults.standard.set(name, forKey: zjhCrashKey)
}

private func zjhExceptionHandler(_ ex: NSException) {
    UserDefaults.standard.set("EXC: \(ex.name) - \(ex.reason)", forKey: zjhCrashKey)
}

// 轻量崩溃捕获：崩溃原因写入 UserDefaults，下次启动显示，避免无限闪退且便于定位
enum CrashGuard {
    static let crashKey = zjhCrashKey

    static func install() {
        NSSetUncaughtExceptionHandler(zjhExceptionHandler)
        signal(SIGABRT, zjhSignalHandler)
        signal(SIGSEGV, zjhSignalHandler)
        signal(SIGILL,  zjhSignalHandler)
    }

    static func mark(_ s: String) {
        UserDefaults.standard.set(s, forKey: zjhCrashKey)
    }

    static func take() -> String? {
        let s = UserDefaults.standard.string(forKey: zjhCrashKey)
        if s != nil { UserDefaults.standard.removeObject(forKey: zjhCrashKey) }
        return s
    }
}
