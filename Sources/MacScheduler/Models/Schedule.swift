import Foundation

enum ScheduleType: String, Codable, CaseIterable, Identifiable {
    case everyNMinutes  = "Every N Minutes"
    case everyNHours    = "Every N Hours"
    case everyNDays     = "Every N Days"
    case dailyAtTime    = "Daily at Time"
    case weeklyAtTime   = "Weekly at Time"
    case monthlyAtTime  = "Monthly at Time"

    var id: String { rawValue }

    var supportsInterval: Bool {
        switch self {
        case .everyNMinutes, .everyNHours, .everyNDays: return true
        default: return false
        }
    }
}

struct Schedule: Codable, Equatable {
    var type: ScheduleType = .dailyAtTime

    // For interval-based
    var intervalValue: Int = 1  // N minutes/hours/days

    // For calendar-based
    var hour: Int = 9
    var minute: Int = 0
    var weekday: Int? = nil   // 0=Sunday, 1=Monday ... 6=Saturday
    var day: Int? = nil       // Day of month 1-31

    // Human-readable summary
    var summary: String {
        switch type {
        case .everyNMinutes:
            return "Every \(intervalValue) minute\(intervalValue == 1 ? "" : "s")"
        case .everyNHours:
            return "Every \(intervalValue) hour\(intervalValue == 1 ? "" : "s")"
        case .everyNDays:
            return "Every \(intervalValue) day\(intervalValue == 1 ? "" : "s")"
        case .dailyAtTime:
            return "Daily at \(timeString)"
        case .weeklyAtTime:
            let dayName = weekdayName(weekday ?? 1)
            return "Every \(dayName) at \(timeString)"
        case .monthlyAtTime:
            let d = day ?? 1
            return "Day \(d) of each month at \(timeString)"
        }
    }

    private var timeString: String {
        let h = String(format: "%02d", hour)
        let m = String(format: "%02d", minute)
        return "\(h):\(m)"
    }

    private func weekdayName(_ w: Int) -> String {
        let names = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
        guard w >= 0 && w < names.count else { return "Monday" }
        return names[w]
    }

    // Build the launchd plist dictionary fragment
    var launchdDict: [String: Any] {
        switch type {
        case .everyNMinutes:
            return ["StartInterval": intervalValue * 60]
        case .everyNHours:
            return ["StartInterval": intervalValue * 3600]
        case .everyNDays:
            return ["StartInterval": intervalValue * 86400]
        case .dailyAtTime:
            return ["StartCalendarInterval": ["Hour": hour, "Minute": minute]]
        case .weeklyAtTime:
            var cal: [String: Any] = ["Hour": hour, "Minute": minute]
            if let w = weekday { cal["Weekday"] = w }
            return ["StartCalendarInterval": cal]
        case .monthlyAtTime:
            var cal: [String: Any] = ["Hour": hour, "Minute": minute]
            if let d = day { cal["Day"] = d }
            return ["StartCalendarInterval": cal]
        }
    }
}
