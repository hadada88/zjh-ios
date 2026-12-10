import Foundation
import UIKit

// MARK: - 沙盒路径

private func zjhDocPath(_ name: String) -> String {
    let dir = NSSearchPathForDirectoriesInDomains(.documentDirectory, .userDomainMask, true).first
        ?? NSTemporaryDirectory()
    return (dir as NSString).appendingPathComponent(name)
}

private let zjhCrashFile = zjhDocPath("crash.txt")
private let zjhTraceFile = zjhDocPath("trace.log")
private let zjhPrevFile = zjhDocPath("trace_prev.log")

// MARK: - async-signal-safe 写文件（供崩溃回调使用，不用 Foundation 对象方法）

private func zjhSafeWrite(_ text: String) {
    var bytes = Array(text.utf8)
    bytes.append(10)
    let fd = zjhCrashFile.withCString { open($0, O_WRONLY | O_CREAT | O_APPEND, 0o666) }
    if fd >= 0 {
        _ = bytes.withUnsafeBufferPointer { write(fd, $0.baseAddress, $0.count) }
        close(fd)
    }
}

private func zjhSignalHandler(_ sig: Int32) {
    let name: String
    switch sig {
    case SIGABRT: name = "CRASH SIGABRT 运行时异常/fatalError"
    case SIGSEGV: name = "CRASH SIGSEGV 非法内存访问"
    case SIGILL:  name = "CRASH SIGILL 非法指令"
    case SIGBUS:  name = "CRASH SIGBUS 总线错误"
    case SIGTRAP: name = "CRASH SIGTRAP 陷阱"
    default:      name = "CRASH Signal \(sig)"
    }
    zjhSafeWrite(name)
}

private func zjhExceptionHandler(_ ex: NSException) {
    zjhSafeWrite("CRASH NSException \(ex.name) - \(ex.reason ?? "")")
}

// MARK: - 运行日志（每步一行，崩溃后据此定位最后一步）

enum Trace {
    private static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss.SSS"
        return f
    }()

    static func log(_ s: String) {
        let line = "\(formatter.string(from: Date())) \(s)\n"
        if let h = FileHandle(forWritingAtPath: zjhTraceFile) {
            h.seekToEndOfFile()
            h.write(line.data(using: .utf8) ?? Data())
            h.closeFile()
        } else {
            try? line.write(toFile: zjhTraceFile, atomically: true, encoding: .utf8)
        }
    }

    /// 开新会话：把上一次的日志转存为 prev，然后清空当前日志
    static func beginSession() {
        if let s = try? String(contentsOfFile: zjhTraceFile, encoding: .utf8), !s.isEmpty {
            try? s.write(toFile: zjhPrevFile, atomically: true, encoding: .utf8)
        }
        try? FileManager.default.removeItem(atPath: zjhTraceFile)
        log("session.begin")
    }

    static func clearPrev() {
        try? FileManager.default.removeItem(atPath: zjhPrevFile)
    }

    /// 上次会话异常终止时，返回最后若干行
    static func detectCrash() -> String? {
        // 1) 优先用 signal 捕获到的崩溃原因
        if let c = try? String(contentsOfFile: zjhCrashFile, encoding: .utf8),
           !c.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            try? FileManager.default.removeItem(atPath: zjhCrashFile)
            return c.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        // 2) 没有信号记录，就用日志尾部推断
        guard let s = try? String(contentsOfFile: zjhPrevFile, encoding: .utf8) else { return nil }
        let lines = s.split(separator: "\n").map(String.init).filter { !$0.isEmpty }
        guard let last = lines.last else { return nil }
        if last.contains("willTerminate") { return nil }
        let touched = lines.contains {
            $0.contains("login.tap") || $0.contains("HTTP>") || $0.contains("restore.start") || $0.contains("ws.open")
        }
        guard touched else { return nil }
        return lines.suffix(14).joined(separator: "\n")
    }
}

// MARK: - 崩溃捕获安装

enum CrashGuard {
    static func install() {
        NSSetUncaughtExceptionHandler(zjhExceptionHandler)
        signal(SIGABRT, zjhSignalHandler)
        signal(SIGSEGV, zjhSignalHandler)
        signal(SIGILL,  zjhSignalHandler)
        signal(SIGBUS,  zjhSignalHandler)
        signal(SIGTRAP, zjhSignalHandler)
    }

    static func clearCrash() {
        try? FileManager.default.removeItem(atPath: zjhCrashFile)
        Trace.clearPrev()
    }
}
