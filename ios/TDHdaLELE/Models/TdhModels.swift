import Foundation

enum AppTab: String, CaseIterable, Hashable {
    case registro
    case agenda
    case resumo
}

enum TimerStatus: String, Codable, Equatable {
    case idle
    case running
    case paused
}

struct ActivityItem: Identifiable, Codable, Equatable, Hashable {
    let id: Int64
    let name: String
    let isCustom: Bool

    init(id: Int64, name: String, isCustom: Bool = false) {
        self.id = id
        self.name = name
        self.isCustom = isCustom
    }
}

struct ActivitySession: Identifiable, Codable, Equatable, Hashable {
    let id: Int64
    let activityId: Int64
    let activityName: String
    let durationMillis: Int64
    let completedAtMillis: Int64
}

struct ActivitySummary: Identifiable, Equatable {
    var id: Int64 { activityId }
    let activityId: Int64
    let activityName: String
    let sessionCount: Int
    let averageMillis: Int64
    let totalMillis: Int64
    let minMillis: Int64
    let maxMillis: Int64
    let lastCompletedAtMillis: Int64
    let recentSessions: [ActivitySession]
}

struct ActiveTimerSnapshot: Codable, Equatable {
    let activityId: Int64
    let accumulatedMillis: Int64
    let startedAtEpochMillis: Int64?
    let isPaused: Bool
}

struct LocalDay: Hashable, Comparable, Codable {
    let year: Int
    let month: Int
    let day: Int

    var isoString: String {
        String(format: "%04d-%02d-%02d", year, month, day)
    }

    init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    init?(isoString: String) {
        let parts = isoString.split(separator: "-")
        guard parts.count == 3,
              let y = Int(parts[0]),
              let m = Int(parts[1]),
              let d = Int(parts[2]),
              (1...12).contains(m),
              (1...31).contains(d) else {
            return nil
        }
        self.year = y
        self.month = m
        self.day = d
    }

    init(date: Date, timeZone: TimeZone = .current) {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let comps = cal.dateComponents([.year, .month, .day], from: date)
        self.year = comps.year ?? 2026
        self.month = comps.month ?? 1
        self.day = comps.day ?? 1
    }

    func toDate(hour: Int = 0, minute: Int = 0, timeZone: TimeZone = .current) -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        var comps = DateComponents()
        comps.year = year
        comps.month = month
        comps.day = day
        comps.hour = min(max(hour, 0), 23)
        comps.minute = min(max(minute, 0), 59)
        comps.second = 0
        return cal.date(from: comps) ?? Date()
    }

    func addingDays(_ delta: Int, timeZone: TimeZone = .current) -> LocalDay {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let base = toDate(hour: 12, minute: 0, timeZone: timeZone)
        let moved = cal.date(byAdding: .day, value: delta, to: base) ?? base
        return LocalDay(date: moved, timeZone: timeZone)
    }

    /// Domingo = 1, Segunda = 2, ..., Sábado = 7
    func weekdayIndex(timeZone: TimeZone = .current) -> Int {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        return cal.component(.weekday, from: toDate(hour: 12, minute: 0, timeZone: timeZone))
    }

    static func < (lhs: LocalDay, rhs: LocalDay) -> Bool {
        if lhs.year != rhs.year { return lhs.year < rhs.year }
        if lhs.month != rhs.month { return lhs.month < rhs.month }
        return lhs.day < rhs.day
    }
}

struct YearMonth: Hashable, Comparable {
    let year: Int
    let month: Int

    init(year: Int, month: Int) {
        self.year = year
        self.month = month
    }

    init(day: LocalDay) {
        self.year = day.year
        self.month = day.month
    }

    func addingMonths(_ delta: Int) -> YearMonth {
        let totalMonths = (year * 12 + (month - 1)) + delta
        let newYear = Int(floor(Double(totalMonths) / 12.0))
        let rem = ((totalMonths % 12) + 12) % 12
        return YearMonth(year: newYear, month: rem + 1)
    }

    func numberOfDays(timeZone: TimeZone = .current) -> Int {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let firstDay = LocalDay(year: year, month: month, day: 1).toDate(hour: 12, minute: 0, timeZone: timeZone)
        return cal.range(of: .day, in: .month, for: firstDay)?.count ?? 30
    }

    static func < (lhs: YearMonth, rhs: YearMonth) -> Bool {
        if lhs.year != rhs.year { return lhs.year < rhs.year }
        return lhs.month < rhs.month
    }
}

struct AgendaEvent: Identifiable, Codable, Equatable, Hashable {
    let id: Int64
    let title: String
    let notes: String
    let dateIso: String // YYYY-MM-DD
    let hour: Int
    let minute: Int
    let notifyEnabled: Bool
    let isCompleted: Bool
    let createdAtMillis: Int64

    var localDay: LocalDay {
        LocalDay(isoString: dateIso) ?? LocalDay(date: Date())
    }

    init(
        id: Int64 = 0,
        title: String,
        notes: String = "",
        dateIso: String,
        hour: Int,
        minute: Int,
        notifyEnabled: Bool = true,
        isCompleted: Bool = false,
        createdAtMillis: Int64 = 0
    ) {
        self.id = id
        self.title = title
        self.notes = notes
        self.dateIso = dateIso
        self.hour = hour
        self.minute = minute
        self.notifyEnabled = notifyEnabled
        self.isCompleted = isCompleted
        self.createdAtMillis = createdAtMillis
    }
}

struct AgendaNotificationSettings: Codable, Equatable {
    var enabled: Bool
    var notifyHoursEnabled: Bool
    var hoursBefore: Int
    var notifyDaysEnabled: Bool
    var daysBefore: Int

    init(
        enabled: Bool = true,
        notifyHoursEnabled: Bool = true,
        hoursBefore: Int = 1,
        notifyDaysEnabled: Bool = true,
        daysBefore: Int = 1
    ) {
        self.enabled = enabled
        self.notifyHoursEnabled = notifyHoursEnabled
        self.hoursBefore = hoursBefore
        self.notifyDaysEnabled = notifyDaysEnabled
        self.daysBefore = daysBefore
    }

    var hasAnyReminderActive: Bool {
        enabled && (
            (notifyHoursEnabled && hoursBefore > 0) ||
            (notifyDaysEnabled && daysBefore > 0)
        )
    }
}
