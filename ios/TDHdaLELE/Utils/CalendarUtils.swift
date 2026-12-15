import Foundation

struct CalendarDayCell: Identifiable, Hashable {
    var id: String { day.isoString }
    let day: LocalDay
    let isCurrentMonth: Bool
}

enum ReminderKind: String, CaseIterable, Codable {
    case days = "DAYS"
    case hours = "HOURS"
}

struct ScheduledReminder: Equatable {
    let kind: ReminderKind
    let triggerDate: Date
    let amount: Int
}

enum CalendarUtils {
    static let weekdayInitials = ["D", "S", "T", "Q", "Q", "S", "S"]
    static let quickHoursOptions = [1, 2, 3, 6, 12]
    static let quickDaysOptions = [1, 2, 3, 7]

    static let minHoursBefore = 1
    static let maxHoursBefore = 23
    static let minDaysBefore = 1
    static let maxDaysBefore = 30

    private static let monthNamesPt = [
        "Janeiro", "Fevereiro", "Março", "Abril", "Maio", "Junho",
        "Julho", "Agosto", "Setembro", "Outubro", "Novembro", "Dezembro"
    ]

    private static let monthNamesLowerPt = [
        "janeiro", "fevereiro", "março", "abril", "maio", "junho",
        "julho", "agosto", "setembro", "outubro", "novembro", "dezembro"
    ]

    private static let shortWeekdaysPt = [
        1: "Dom",
        2: "Seg",
        3: "Ter",
        4: "Qua",
        5: "Qui",
        6: "Sex",
        7: "Sáb"
    ]

    static func buildMonthGrid(yearMonth: YearMonth, timeZone: TimeZone = .current) -> [CalendarDayCell] {
        let firstOfMonth = LocalDay(year: yearMonth.year, month: yearMonth.month, day: 1)
        // Domingo = 1 -> leadingDays = 0; Segunda = 2 -> 1; ...; Sábado = 7 -> 6
        let leadingDays = firstOfMonth.weekdayIndex(timeZone: timeZone) - 1
        let daysInMonth = yearMonth.numberOfDays(timeZone: timeZone)
        let totalCells = ((leadingDays + daysInMonth + 6) / 7) * 7

        let firstCellDay = firstOfMonth.addingDays(-leadingDays, timeZone: timeZone)
        return (0..<totalCells).map { offset in
            let currentDay = firstCellDay.addingDays(offset, timeZone: timeZone)
            let isCurrent = currentDay.month == yearMonth.month && currentDay.year == yearMonth.year
            return CalendarDayCell(day: currentDay, isCurrentMonth: isCurrent)
        }
    }

    static func formatMonthYear(_ yearMonth: YearMonth) -> String {
        let index = min(max(yearMonth.month - 1, 0), 11)
        return "\(monthNamesPt[index]) \(yearMonth.year)"
    }

    static func formatDayHeading(day: LocalDay, today: LocalDay, timeZone: TimeZone = .current) -> String {
        let monthIndex = min(max(day.month - 1, 0), 11)
        let dayAndMonth = "\(day.day) de \(monthNamesLowerPt[monthIndex])"
        if day == today {
            return "Hoje • \(dayAndMonth)"
        } else if day == today.addingDays(1, timeZone: timeZone) {
            return "Amanhã • \(dayAndMonth)"
        } else if day == today.addingDays(-1, timeZone: timeZone) {
            return "Ontem • \(dayAndMonth)"
        } else {
            let weekday = shortWeekdaysPt[day.weekdayIndex(timeZone: timeZone)] ?? ""
            return "\(weekday), \(dayAndMonth)"
        }
    }

    static func formatCompactDate(_ day: LocalDay) -> String {
        String(format: "%02d/%02d", day.day, day.month)
    }

    static func formatFullDate(_ day: LocalDay) -> String {
        String(format: "%02d/%02d/%04d", day.day, day.month, day.year)
    }

    static func formatTime(hour: Int, minute: Int) -> String {
        String(format: "%02d:%02d", min(max(hour, 0), 23), min(max(minute, 0), 59))
    }

    static func formatHoursBefore(_ hours: Int) -> String {
        let safe = max(1, hours)
        return safe == 1 ? "1 hora antes" : "\(safe) horas antes"
    }

    static func formatDaysBefore(_ days: Int) -> String {
        let safe = max(1, days)
        return safe == 1 ? "1 dia antes" : "\(safe) dias antes"
    }

    static func formatNotificationSummary(_ settings: AgendaNotificationSettings) -> String {
        guard settings.enabled else { return "Notificações desativadas" }

        var parts: [String] = []
        if settings.notifyHoursEnabled && settings.hoursBefore > 0 {
            parts.append(formatHoursBefore(settings.hoursBefore))
        }
        if settings.notifyDaysEnabled && settings.daysBefore > 0 {
            parts.append(formatDaysBefore(settings.daysBefore))
        }

        return parts.isEmpty ? "Nenhum lembrete selecionado" : parts.joined(separator: " • ")
    }

    static func computeReminderTriggers(
        event: AgendaEvent,
        settings: AgendaNotificationSettings,
        now: Date,
        timeZone: TimeZone = .current
    ) -> [ScheduledReminder] {
        guard settings.enabled, event.notifyEnabled, !event.isCompleted else {
            return []
        }

        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone

        let eventDate = event.localDay.toDate(hour: event.hour, minute: event.minute, timeZone: timeZone)
        guard eventDate > now else {
            return []
        }

        var reminders: [ScheduledReminder] = []

        if settings.notifyDaysEnabled && settings.daysBefore > 0 {
            let daysBefore = min(max(settings.daysBefore, minDaysBefore), maxDaysBefore)
            if let daysTrigger = cal.date(byAdding: .day, value: -daysBefore, to: eventDate),
               daysTrigger > now {
                reminders.append(
                    ScheduledReminder(
                        kind: .days,
                        triggerDate: daysTrigger,
                        amount: daysBefore
                    )
                )
            }
        }

        if settings.notifyHoursEnabled && settings.hoursBefore > 0 {
            let hoursBefore = min(max(settings.hoursBefore, minHoursBefore), maxHoursBefore)
            if let hoursTrigger = cal.date(byAdding: .hour, value: -hoursBefore, to: eventDate),
               hoursTrigger > now {
                reminders.append(
                    ScheduledReminder(
                        kind: .hours,
                        triggerDate: hoursTrigger,
                        amount: hoursBefore
                    )
                )
            } else {
                // Falta menos tempo que as horas configuradas: avisa na hora exata do compromisso
                reminders.append(
                    ScheduledReminder(
                        kind: .hours,
                        triggerDate: eventDate,
                        amount: 0
                    )
                )
            }
        }

        return reminders
    }
}
