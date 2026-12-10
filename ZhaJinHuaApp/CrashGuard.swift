import Foundation

// 轻量崩溃捕获：把崩溃原因写入 UserDefaults，下次启动读出显示，避免无限闪退且便于定位
enum CrashGuard {
    static let crashKey = "zjh_last_crash"

    static func install() {
        NSSetUncaughtExceptionHandler { ex in
            mark("EXC: \(ex.name) - \(ex.reason)")
        }
        signal(SIGABRT) { _ in CrashGuard.mark("SIGABRT (运行时异常)") }
        signal(SIGSEGV) { _ in CrashGuard.mark("SIGSEGV (内存访问)") }
        signal(SIGILL)  { _ in CrashGuard.mark("SIGILL (非法指令)") }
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
