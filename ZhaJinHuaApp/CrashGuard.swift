import Foundation

// 崩溃日志文件（App 沙盒 Documents）
private let zjhCrashFile: String = {
    let dir = NSSearchPathForDirectoriesInDomains(.documentDirectory, .userDomainMask, true).first ?? NSTemporaryDirectory()
    return (dir as NSString).appendingPathComponent("crash.txt")
}()

// async-signal-safe：用 open/write 写文件，signal handler 里绝不用 UserDefaults/Foundation
private func zjhSafeWrite(_ text: String) {
    var bytes = Array(text.utf8)
    bytes.append(10)
    let fd = zjhCrashFile.withCString { open($0, O_WRONLY | O_CREAT | O_TRUNC, 0o666) }
    if fd >= 0 {
        _ = bytes.withUnsafeBufferPointer { write(fd, $0.baseAddress, $0.count) }
        close(fd)
    }
}

private func zjhSignalHandler(_ sig: Int32) {
    let name: String
    switch sig {
    case SIGABRT: name = "SIGABRT (运行时异常 / fatalError)"
    case SIGSEGV: name = "SIGSEGV (非法内存访问)"
    case SIGILL:  name = "SIGILL (非法指令)"
    case SIGBUS:  name = "SIGBUS (总线错误)"
    case SIGTRAP: name = "SIGTRAP (断点陷阱)"
    default:      name = "Signal \(sig)"
    }
    zjhSafeWrite(name)
}

private func zjhExceptionHandler(_ ex: NSException) {
    zjhSafeWrite("NSException: \(ex.name) - \(ex.reason)")
}

enum CrashGuard {
    static func install() {
        NSSetUncaughtExceptionHandler(zjhExceptionHandler)
        signal(SIGABRT, zjhSignalHandler)
        signal(SIGSEGV, zjhSignalHandler)
        signal(SIGILL,  zjhSignalHandler)
        signal(SIGBUS,  zjhSignalHandler)
        signal(SIGTRAP, zjhSignalHandler)
    }

    static func readCrash() -> String? {
        guard let s = try? String(contentsOfFile: zjhCrashFile, encoding: .utf8), !s.isEmpty else { return nil }
        return s
    }

    static func clearCrash() {
        try? FileManager.default.removeItem(atPath: zjhCrashFile)
    }
}
