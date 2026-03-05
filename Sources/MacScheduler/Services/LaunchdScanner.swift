import Foundation

final class LaunchdScanner {

    static let shared = LaunchdScanner()
    private init() {}

    /// Scans ~/Library/LaunchAgents for plist files NOT managed by this app.
    /// Excludes any label in `managedLabels`.
    func discoverExternalJobs(excluding managedLabels: Set<String>) -> [ExternalLaunchdJob] {
        let agentsDir = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents")

        guard let contents = try? FileManager.default.contentsOfDirectory(
            at: agentsDir,
            includingPropertiesForKeys: nil
        ) else { return [] }

        var results: [ExternalLaunchdJob] = []

        for url in contents where url.pathExtension == "plist" {
            guard
                let data    = try? Data(contentsOf: url),
                let plist   = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
                let label   = plist["Label"] as? String
            else { continue }

            // Skip jobs owned by this app
            if label.hasPrefix("com.macscheduler.") { continue }
            if managedLabels.contains(label) { continue }

            let args = plist["ProgramArguments"] as? [String] ?? []
            let (schedule, desc) = parseSchedule(from: plist)
            let (isPython, pythonPath, scriptPath, extraArgs) = detectPython(in: args)

            let job = ExternalLaunchdJob(
                label:               label,
                plistPath:           url.path,
                programArguments:    args,
                scheduleDescription: desc,
                parsedSchedule:      schedule,
                importedName:        labelToName(label),
                isPythonScript:      isPython,
                detectedPythonPath:  pythonPath,
                detectedScriptPath:  scriptPath,
                detectedExtraArgs:   extraArgs
            )
            results.append(job)
        }

        return results.sorted { $0.label < $1.label }
    }

    // MARK: - Schedule Parsing

    private func parseSchedule(from plist: [String: Any]) -> (Schedule?, String) {
        var s = Schedule()

        // StartInterval (seconds)
        if let raw = plist["StartInterval"] as? Int {
            if raw >= 86400, raw % 86400 == 0 {
                s.type = .everyNDays;    s.intervalValue = raw / 86400
            } else if raw >= 3600, raw % 3600 == 0 {
                s.type = .everyNHours;   s.intervalValue = raw / 3600
            } else if raw >= 60, raw % 60 == 0 {
                s.type = .everyNMinutes; s.intervalValue = raw / 60
            } else {
                return (nil, "Every \(raw)s (raw interval)")
            }
            return (s, s.summary)
        }

        // StartCalendarInterval (single dict)
        if let cal = plist["StartCalendarInterval"] as? [String: Int] {
            return (buildCalendarSchedule(from: cal), buildCalendarSchedule(from: cal).summary)
        }

        // StartCalendarInterval (array of dicts — multiple times/days)
        if let calArray = plist["StartCalendarInterval"] as? [[String: Int]], let first = calArray.first {
            let parsed = buildCalendarSchedule(from: first)
            let desc   = calArray.count > 1
                ? "\(parsed.summary) (+\(calArray.count - 1) more)"
                : parsed.summary
            return (parsed, desc)
        }

        if plist["RunAtLoad"] as? Bool == true {
            return (nil, "At Login (RunAtLoad)")
        }

        if plist["WatchPaths"] != nil  { return (nil, "File Watch trigger") }
        if plist["QueueDirectories"] != nil { return (nil, "Directory Queue trigger") }
        if plist["OnDemand"] as? Bool == true { return (nil, "On Demand") }

        return (nil, "No schedule found in plist")
    }

    private func buildCalendarSchedule(from cal: [String: Int]) -> Schedule {
        var s = Schedule()
        s.hour   = cal["Hour"]   ?? 0
        s.minute = cal["Minute"] ?? 0
        if let w = cal["Weekday"] { s.type = .weeklyAtTime;  s.weekday = w }
        else if let d = cal["Day"] { s.type = .monthlyAtTime; s.day = d }
        else { s.type = .dailyAtTime }
        return s
    }

    // MARK: - Python Detection

    private func detectPython(in args: [String]) -> (Bool, String, String, String) {
        guard let first = args.first else { return (false, "/usr/bin/python3", "", "") }

        let pythonKeywords = ["python", "python3", "python2", "pypy"]
        let isPython = pythonKeywords.contains(where: { first.lowercased().contains($0) })

        if isPython {
            let pythonPath  = first
            let scriptPath  = args.count > 1 ? args[1] : ""
            let extra       = args.count > 2 ? args[2...].joined(separator: " ") : ""
            return (true, pythonPath, scriptPath, extra)
        }

        // Detect "python script.py" nested in a shell -c string
        if (first == "/bin/sh" || first == "/bin/bash" || first == "/bin/zsh"),
           args.contains("-c"),
           let cmd = args.last {
            let lower = cmd.lowercased()
            if lower.contains("python") || lower.contains(".py") {
                return (true, "/usr/bin/python3", "", cmd)
            }
        }

        return (false, "/usr/bin/python3", "", "")
    }

    // MARK: - Helpers

    /// Converts a reverse-DNS label like com.company.my-cool-job → "My Cool Job"
    private func labelToName(_ label: String) -> String {
        let last = label.split(separator: ".").last.map(String.init) ?? label
        return last
            .replacingOccurrences(of: "-", with: " ")
            .replacingOccurrences(of: "_", with: " ")
            .split(separator: " ")
            .map { $0.capitalized }
            .joined(separator: " ")
    }
}
