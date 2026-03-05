import Foundation

struct Job: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var name: String
    var scriptPath: String
    var pythonPath: String = "/usr/bin/python3"
    var additionalArgs: String = ""
    var schedule: Schedule = Schedule()
    var enabled: Bool = true
    var notes: String = ""
    var createdAt: Date = Date()

    var launchdLabel: String {
        "com.macscheduler.\(id.uuidString.lowercased())"
    }

    var logPath: String {
        let logsDir = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Logs/MacScheduler")
            .path
        return "\(logsDir)/\(id.uuidString)-stdout.log"
    }

    var errorLogPath: String {
        let logsDir = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Logs/MacScheduler")
            .path
        return "\(logsDir)/\(id.uuidString)-stderr.log"
    }

    var plistPath: String {
        let agentsDir = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents")
            .path
        return "\(agentsDir)/\(launchdLabel).plist"
    }

    var scriptFileName: String {
        URL(fileURLWithPath: scriptPath).lastPathComponent
    }

    var programArguments: [String] {
        var args = [pythonPath, scriptPath]
        let extra = additionalArgs.split(separator: " ").map(String.init)
        args.append(contentsOf: extra)
        return args
    }

    static var preview: Job {
        Job(name: "Daily Backup", scriptPath: "/Users/me/scripts/backup.py")
    }
}
