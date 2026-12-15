import XCTest
@testable import TDHdaLELE

final class TdhCoreTests: XCTestCase {

    func testTimeFormatterFormatsStopwatchCorrectly() {
        XCTAssertEqual(TimeFormatter.formatStopwatch(0), "00:00")
        XCTAssertEqual(TimeFormatter.formatStopwatch(59_000), "00:59")
        XCTAssertEqual(TimeFormatter.formatStopwatch((12 * 60 + 34) * 1_000), "12:34")
        XCTAssertEqual(TimeFormatter.formatStopwatch((3_600 + 5 * 60 + 9) * 1_000), "1:05:09")
    }

    func testTimeFormatterFormatsReadableDurationCorrectly() {
        XCTAssertEqual(TimeFormatter.formatReadableDuration(0), "0s")
        XCTAssertEqual(TimeFormatter.formatReadableDuration(45_000), "45s")
        XCTAssertEqual(TimeFormatter.formatReadableDuration(600_000), "10min")
        XCTAssertEqual(TimeFormatter.formatReadableDuration(750_000), "12min 30s")
        XCTAssertEqual(TimeFormatter.formatReadableDuration(3_600_000), "1h")
        XCTAssertEqual(TimeFormatter.formatReadableDuration(4_500_000), "1h 15min")
    }

    func testSummaryCalculatorComputesAveragesMinMaxAndOrdering() {
        let sessions = [
            ActivitySession(id: 1, activityId: 1, activityName: "Estudar", durationMillis: 600_000, completedAtMillis: 1_000),
            ActivitySession(id: 2, activityId: 1, activityName: "Estudar", durationMillis: 1_200_000, completedAtMillis: 2_000),
            ActivitySession(id: 3, activityId: 2, activityName: "Tomar banho", durationMillis: 300_000, completedAtMillis: 3_000),
            ActivitySession(id: 4, activityId: 2, activityName: "Tomar banho", durationMillis: 420_000, completedAtMillis: 4_000),
            ActivitySession(id: 5, activityId: 2, activityName: "Tomar banho", durationMillis: 480_000, completedAtMillis: 5_000)
        ]

        let summaries = SummaryCalculator.calculate(sessions: sessions)
        XCTAssertEqual(summaries.count, 2)

        XCTAssertEqual(summaries[0].activityName, "Estudar")
        XCTAssertEqual(summaries[0].sessionCount, 2)
        XCTAssertEqual(summaries[0].averageMillis, 900_000)
        XCTAssertEqual(summaries[0].minMillis, 600_000)
        XCTAssertEqual(summaries[0].maxMillis, 1_200_000)

        XCTAssertEqual(summaries[1].activityName, "Tomar banho")
        XCTAssertEqual(summaries[1].sessionCount, 3)
        XCTAssertEqual(summaries[1].averageMillis, 400_000)
        XCTAssertEqual(summaries[1].minMillis, 300_000)
        XCTAssertEqual(summaries[1].maxMillis, 480_000)
    }

    func testCalendarUtilsMonthGridAndDualReminders() {
        let utc = TimeZone(secondsFromGMT: 0)!
        let dec2026 = YearMonth(year: 2026, month: 12)
        let cells = CalendarUtils.buildMonthGrid(yearMonth: dec2026, timeZone: utc)

        XCTAssertEqual(cells.count % 7, 0)
        XCTAssertEqual(cells.first?.day, LocalDay(year: 2026, month: 11, day: 29))
        XCTAssertEqual(cells.first?.isCurrentMonth, false)
        XCTAssertEqual(cells.filter(\.isCurrentMonth).count, 31)

        let event = AgendaEvent(
            id: 10,
            title: "Consulta médica",
            dateIso: "2026-12-20",
            hour: 14,
            minute: 30,
            notifyEnabled: true,
            isCompleted: false
        )
        let eventDate = event.localDay.toDate(hour: 14, minute: 30, timeZone: utc)
        let settings = AgendaNotificationSettings(
            enabled: true,
            notifyHoursEnabled: true,
            hoursBefore: 3,
            notifyDaysEnabled: true,
            daysBefore: 2
        )

        // 5 dias antes -> agenda ambos (2 dias antes e 3 horas antes)
        let both = CalendarUtils.computeReminderTriggers(
            event: event,
            settings: settings,
            now: eventDate.addingTimeInterval(-5 * 24 * 3_600),
            timeZone: utc
        )
        XCTAssertEqual(both.count, 2)
        let daysReminder = both.first { $0.kind == .days }
        let hoursReminder = both.first { $0.kind == .hours }
        XCTAssertEqual(daysReminder?.amount, 2)
        XCTAssertEqual(daysReminder?.triggerDate, eventDate.addingTimeInterval(-2 * 24 * 3_600))
        XCTAssertEqual(hoursReminder?.amount, 3)
        XCTAssertEqual(hoursReminder?.triggerDate, eventDate.addingTimeInterval(-3 * 3_600))

        // 10 horas antes -> aviso em dias já passou, agenda só o de horas
        let onlyHours = CalendarUtils.computeReminderTriggers(
            event: event,
            settings: settings,
            now: eventDate.addingTimeInterval(-10 * 3_600),
            timeZone: utc
        )
        XCTAssertEqual(onlyHours.count, 1)
        XCTAssertEqual(onlyHours.first?.kind, .hours)
        XCTAssertEqual(onlyHours.first?.amount, 3)

        // 30 minutos antes -> fallback para o horário exato do compromisso
        let fallback = CalendarUtils.computeReminderTriggers(
            event: event,
            settings: settings,
            now: eventDate.addingTimeInterval(-30 * 60),
            timeZone: utc
        )
        XCTAssertEqual(fallback.count, 1)
        XCTAssertEqual(fallback.first?.kind, .hours)
        XCTAssertEqual(fallback.first?.amount, 0)
        XCTAssertEqual(fallback.first?.triggerDate, eventDate)

        // Evento passado -> nenhum lembrete
        let past = CalendarUtils.computeReminderTriggers(
            event: event,
            settings: settings,
            now: eventDate.addingTimeInterval(60),
            timeZone: utc
        )
        XCTAssertTrue(past.isEmpty)
    }

    @MainActor
    func testViewModelTimerAndAgendaSeparation() {
        let repo = FakeTdhRepository()
        let scheduler = FakeReminderScheduler()
        let clock = FakeClock(
            epochMillis: 1_765_620_000_000,
            todayDay: LocalDay(year: 2026, month: 12, day: 13)
        )
        let vm = TdhViewModel(repository: repo, reminderScheduler: scheduler, clock: clock)

        // Cronômetro: iniciar -> 30s -> pausar -> 60s pausado -> retomar -> 90s -> concluir (total 120s)
        vm.startTimer()
        XCTAssertEqual(vm.timerStatus, .running)
        clock.advance(millis: 30_000)
        vm.pauseTimer()
        XCTAssertEqual(vm.timerStatus, .paused)
        XCTAssertEqual(vm.elapsedMillis, 30_000)
        clock.advance(millis: 60_000)
        vm.resumeTimer()
        clock.advance(millis: 90_000)
        vm.finishAndSaveTimer()

        XCTAssertEqual(vm.timerStatus, .idle)
        XCTAssertEqual(vm.totalSessionsCount, 1)
        XCTAssertEqual(vm.totalFocusedMillis, 120_000)
        XCTAssertEqual(vm.summaries.first?.averageMillis, 120_000)

        // Agenda separada + configurações em horas e dias
        let saved = vm.saveAgendaEvent(
            rawTitle: "Consulta médica",
            rawNotes: "Levar exames",
            day: LocalDay(year: 2026, month: 12, day: 20),
            hour: 15,
            minute: 30,
            notifyEnabled: true
        )
        XCTAssertTrue(saved)
        XCTAssertEqual(vm.agendaEvents.count, 1)
        XCTAssertEqual(vm.totalSessionsCount, 1) // Não afeta o registro de atividades
        XCTAssertEqual(scheduler.scheduledEvents.count, 1)

        vm.updateAgendaNotificationSettings(
            AgendaNotificationSettings(
                enabled: true,
                notifyHoursEnabled: true,
                hoursBefore: 4,
                notifyDaysEnabled: true,
                daysBefore: 2
            )
        )
        XCTAssertEqual(vm.agendaNotificationSettings.hoursBefore, 4)
        XCTAssertEqual(vm.agendaNotificationSettings.daysBefore, 2)
        XCTAssertEqual(scheduler.rescheduleCalls, 1)

        let eventId = vm.agendaEvents.first!.id
        vm.deleteAgendaEvent(eventId)
        XCTAssertTrue(vm.agendaEvents.isEmpty)
        XCTAssertTrue(scheduler.canceledIds.contains(eventId))
    }
}

private final class FakeClock: ClockProvider {
    private var epochMillis: Int64
    private let todayDay: LocalDay

    init(epochMillis: Int64, todayDay: LocalDay) {
        self.epochMillis = epochMillis
        self.todayDay = todayDay
    }

    func now() -> Date {
        Date(timeIntervalSince1970: TimeInterval(epochMillis) / 1_000.0)
    }

    func currentTimeMillis() -> Int64 { epochMillis }
    func today() -> LocalDay { todayDay }

    func advance(millis: Int64) {
        epochMillis += millis
    }
}

private final class FakeReminderScheduler: ReminderScheduler {
    var scheduledEvents: [AgendaEvent] = []
    var canceledIds: [Int64] = []
    var rescheduleCalls = 0

    func scheduleForEvent(_ event: AgendaEvent, settings: AgendaNotificationSettings) {
        scheduledEvents.append(event)
    }

    func cancelForEvent(eventId: Int64) {
        canceledIds.append(eventId)
    }

    func rescheduleAll(events: [AgendaEvent], settings: AgendaNotificationSettings) {
        rescheduleCalls += 1
    }

    func checkAuthorizationStatus() async -> Bool { true }
    func requestAuthorization() async -> Bool { true }
}

private final class FakeTdhRepository: TdhRepository {
    private var nextActivityId: Int64 = 3
    private var nextSessionId: Int64 = 1
    private var nextAgendaId: Int64 = 1

    private var activities = [
        ActivityItem(id: 1, name: "Estudar"),
        ActivityItem(id: 2, name: "Ler")
    ]
    private var sessions: [ActivitySession] = []
    private var agendaEvents: [AgendaEvent] = []
    private var activeTimer: ActiveTimerSnapshot?
    private var settings = AgendaNotificationSettings()

    func getActivities() -> [ActivityItem] { activities }

    func addActivity(name: String) -> ActivityItem? {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty,
              !activities.contains(where: { $0.name.caseInsensitiveCompare(clean) == .orderedSame }) else {
            return nil
        }
        let item = ActivityItem(id: nextActivityId, name: clean, isCustom: true)
        nextActivityId += 1
        activities.append(item)
        return item
    }

    func deleteActivity(activityId: Int64) {
        activities.removeAll { $0.id == activityId }
        sessions.removeAll { $0.activityId == activityId }
    }

    func getSessions() -> [ActivitySession] { sessions }

    func recordSession(activityId: Int64, durationMillis: Int64, completedAtMillis: Int64) -> ActivitySession? {
        guard let act = activities.first(where: { $0.id == activityId }) else { return nil }
        let s = ActivitySession(
            id: nextSessionId,
            activityId: activityId,
            activityName: act.name,
            durationMillis: durationMillis,
            completedAtMillis: completedAtMillis
        )
        nextSessionId += 1
        sessions.append(s)
        return s
    }

    func deleteSession(sessionId: Int64) {
        sessions.removeAll { $0.id == sessionId }
    }

    func loadActiveTimer() -> ActiveTimerSnapshot? { activeTimer }
    func saveActiveTimer(_ snapshot: ActiveTimerSnapshot?) { activeTimer = snapshot }

    func getAgendaEvents() -> [AgendaEvent] { agendaEvents }

    func upsertAgendaEvent(_ event: AgendaEvent) -> AgendaEvent? {
        let created = AgendaEvent(
            id: event.id > 0 ? event.id : nextAgendaId,
            title: event.title,
            notes: event.notes,
            dateIso: event.dateIso,
            hour: event.hour,
            minute: event.minute,
            notifyEnabled: event.notifyEnabled,
            isCompleted: event.isCompleted,
            createdAtMillis: event.createdAtMillis
        )
        if event.id <= 0 {
            nextAgendaId += 1
            agendaEvents.append(created)
        } else if let idx = agendaEvents.firstIndex(where: { $0.id == event.id }) {
            agendaEvents[idx] = created
        }
        return created
    }

    func setAgendaEventCompleted(eventId: Int64, completed: Bool) -> AgendaEvent? {
        guard let idx = agendaEvents.firstIndex(where: { $0.id == eventId }) else { return nil }
        let cur = agendaEvents[idx]
        let updated = AgendaEvent(
            id: cur.id,
            title: cur.title,
            notes: cur.notes,
            dateIso: cur.dateIso,
            hour: cur.hour,
            minute: cur.minute,
            notifyEnabled: cur.notifyEnabled,
            isCompleted: completed,
            createdAtMillis: cur.createdAtMillis
        )
        agendaEvents[idx] = updated
        return updated
    }

    func deleteAgendaEvent(eventId: Int64) {
        agendaEvents.removeAll { $0.id == eventId }
    }

    func getAgendaNotificationSettings() -> AgendaNotificationSettings { settings }
    func saveAgendaNotificationSettings(_ settings: AgendaNotificationSettings) { self.settings = settings }
}
