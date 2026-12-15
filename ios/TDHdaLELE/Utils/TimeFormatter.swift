import Foundation

enum TimeFormatter {
    static func formatStopwatch(_ durationMillis: Int64) -> String {
        let totalSeconds = max(0, durationMillis) / 1_000
        let hours = totalSeconds / 3_600
        let minutes = (totalSeconds % 3_600) / 60
        let seconds = totalSeconds % 60

        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        } else {
            return String(format: "%02d:%02d", minutes, seconds)
        }
    }

    static func formatReadableDuration(_ durationMillis: Int64) -> String {
        let totalSeconds = (max(0, durationMillis) + 500) / 1_000
        if totalSeconds < 60 {
            return "\(totalSeconds)s"
        }

        let hours = totalSeconds / 3_600
        let minutes = (totalSeconds % 3_600) / 60
        let seconds = totalSeconds % 60

        if hours > 0 && minutes > 0 {
            return "\(hours)h \(minutes)min"
        } else if hours > 0 {
            return "\(hours)h"
        } else if seconds > 0 {
            return "\(minutes)min \(seconds)s"
        } else {
            return "\(minutes)min"
        }
    }

    static func formatShortDateTime(_ epochMillis: Int64) -> String {
        let date = Date(timeIntervalSince1970: TimeInterval(epochMillis) / 1_000.0)
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "pt_BR")
        formatter.dateFormat = "dd/MM • HH:mm"
        return formatter.string(from: date)
    }
}
