import Foundation

enum LaunchdError: LocalizedError {
    case plistWriteFailed(String)
    case launchctlFailed(String)
    case logDirCreationFailed(String)

    var errorDescription: String? {
        switch self {
        case .plistWriteFailed(let msg):   return "Failed to write plist: \(msg)"
        case .launchctlFailed(let msg):    return "launchctl failed: \(msg)"
        case .logDirCreationFailed(let m): return "Failed to create log directory: \(m)"
        }
    }
}

final class LaunchdService {

    static let shared = LaunchdService()
    private init() {}

    // MARK: - Install / Uninstall

    func install(job: Job) throws {
        try ensureLogDirectory(for: job)
        let plist = buildPlist(for: job)
        let data = try PropertyListSerialization.data(fromPropertyList: plist,
                                                       format: .xml,
                                                       options: 0)
        guard let path = URL(string: "file://\(job.plistPath)"),
              (try? data.write(to: path)) != nil else {
            throw LaunchdError.plistWriteFailed(job.plistPath)
        }

        // Unload first in case it already exists, then load if enabled
        _ = runLaunchctl(["bootout", "gui/\(getuid())", job.plistPath])
        if job.enabled {
            let result = runLaunchctl(["bootstrap", "gui/\(getuid())", job.plistPath])
            if result.exitCode != 0 {
                throw LaunchdError.launchctlFailed(result.output)
            }
        }
    }

    func uninstall(job: Job) {
        _ = runLaunchctl(["bootout", "gui/\(getuid())", job.plistPath])
        try? FileManager.default.removeItem(atPath: job.plistPath)
    }

    func enable(job: Job) throws {
        if !FileManager.default.fileExists(atPath: job.plistPath) {
            try install(job: job)
            return
        }
        let result = runLaunchctl(["bootstrap", "gui/\(getuid())", job.plistPath])
        if result.exitCode != 0 {
            throw LaunchdError.launchctlFailed(result.output)
        }
    }

    func disable(job: Job) {
        _ = runLaunchctl(["bootout", "gui/\(getuid())", job.plistPath])
    }

    func runNow(job: Job) throws {
        // Write plist if needed for RunAtLoad one-shot, or use launchctl kickstart
        if !FileManager.default.fileExists(atPath: job.plistPath) {
            try install(job: job)
        }
        let result = runLaunchctl(["kickstart", "-k", "gui/\(getuid())/\(job.launchdLabel)"])
        if result.exitCode != 0 {
            // Fallback: run directly
            runDirectly(job: job)
        }
    }

    // MARK: - Status

    func isLoaded(job: Job) -> Bool {
        let result = runLaunchctl(["list", job.launchdLabel])
        return result.exitCode == 0
    }

    // MARK: - Logs

    func logContents(for job: Job) -> String {
        let stdout = (try? String(contentsOfFile: job.logPath)) ?? ""
        let stderr = (try? String(contentsOfFile: job.errorLogPath)) ?? ""
        var combined = ""
        if !stdout.isEmpty { combined += "--- stdout ---\n\(stdout)" }
        if !stderr.isEmpty {
            if !combined.isEmpty { combined += "\n" }
            combined += "--- stderr ---\n\(stderr)"
        }
        return combined.isEmpty ? "No log output yet." : combined
    }

    func clearLogs(for job: Job) {
        try? "".write(toFile: job.logPath, atomically: true, encoding: .utf8)
        try? "".write(toFile: job.errorLogPath, atomically: true, encoding: .utf8)
    }

    // MARK: - Private Helpers

    private func buildPlist(for job: Job) -> [String: Any] {
        var plist: [String: Any] = [
            "Label": job.launchdLabel,
            "ProgramArguments": job.programArguments,
            "StandardOutPath": job.logPath,
            "StandardErrorPath": job.errorLogPath,
            "RunAtLoad": false
        ]
        // Merge schedule keys
        for (k, v) in job.schedule.launchdDict {
            plist[k] = v
        }
        return plist
    }

    private func ensureLogDirectory(for job: Job) throws {
        let logsDir = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Logs/MacScheduler")
        do {
            try FileManager.default.createDirectory(at: logsDir,
                                                     withIntermediateDirectories: true)
        } catch {
            throw LaunchdError.logDirCreationFailed(error.localizedDescription)
        }
    }

    private func runDirectly(job: Job) {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: job.pythonPath)
        task.arguments = Array(job.programArguments.dropFirst())
        task.standardOutput = FileHandle(forWritingAtPath: job.logPath)
        task.standardError = FileHandle(forWritingAtPath: job.errorLogPath)
        try? task.run()
    }

    @discardableResult
    private func runLaunchctl(_ args: [String]) -> (output: String, exitCode: Int32) {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/bin/launchctl")
        task.arguments = args
        let pipe = Pipe()
        let errPipe = Pipe()
        task.standardOutput = pipe
        task.standardError = errPipe
        do { try task.run() } catch { return (error.localizedDescription, -1) }
        task.waitUntilExit()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
        let out = String(data: data + errData, encoding: .utf8) ?? ""
        return (out, task.terminationStatus)
    }
}
