import Foundation

protocol ClockProvider {
    func now() -> Date
    func currentTimeMillis() -> Int64
    func today() -> LocalDay
}

struct SystemClockProvider: ClockProvider {
    func now() -> Date { Date() }
    func currentTimeMillis() -> Int64 { Int64(Date().timeIntervalSince1970 * 1_000.0) }
    func today() -> LocalDay { LocalDay(date: Date()) }
}

@MainActor
final class TdhViewModel: ObservableObject {
    @Published var selectedTab: AppTab = .registro

    // Registro e Resumo
    @Published private(set) var activities: [ActivityItem] = []
    @Published private(set) var selectedActivityId: Int64?
    @Published private(set) var timerStatus: TimerStatus = .idle
    @Published private(set) var elapsedMillis: Int64 = 0
    @Published private(set) var summaries: [ActivitySummary] = []
    @Published private(set) var totalSessionsCount: Int = 0
    @Published private(set) var totalFocusedMillis: Int64 = 0

    // Agenda separada
    @Published private(set) var todayDay: LocalDay
    @Published private(set) var displayedMonth: YearMonth
    @Published private(set) var selectedAgendaDay: LocalDay
    @Published private(set) var agendaEvents: [AgendaEvent] = []
    @Published private(set) var agendaNotificationSettings: AgendaNotificationSettings = AgendaNotificationSettings()
    @Published private(set) var hasNotificationPermission: Bool = false

    // Mensagens e validação
    @Published var feedbackMessage: String?
    @Published var addActivityError: String?
    @Published var agendaFormError: String?

    private let repository: TdhRepository
    private let reminderScheduler: ReminderScheduler
    private let clock: ClockProvider

    private var accumulatedMillis: Int64 = 0
    private var startedAtEpochMillis: Int64?
    private var tickerTask: Task<Void, Never>?
    private var feedbackDismissTask: Task<Void, Never>?

    var selectedActivity: ActivityItem? {
        activities.first { $0.id == selectedActivityId }
    }

    var eventsByDay: [LocalDay: [AgendaEvent]] {
        Dictionary(grouping: agendaEvents, by: { $0.localDay })
    }

    var selectedDayEvents: [AgendaEvent] {
        agendaEvents.filter { $0.localDay == selectedAgendaDay }
    }

    var upcomingEvents: [AgendaEvent] {
        Array(
            agendaEvents
                .filter { !$0.isCompleted && $0.localDay >= todayDay }
                .prefix(4)
        )
    }

    init(
        repository: TdhRepository,
        reminderScheduler: ReminderScheduler,
        clock: ClockProvider = SystemClockProvider()
    ) {
        self.repository = repository
        self.reminderScheduler = reminderScheduler
        self.clock = clock

        let today = clock.today()
        self.todayDay = today
        self.displayedMonth = YearMonth(day: today)
        self.selectedAgendaDay = today

        loadInitialData()
    }

    deinit {
        tickerTask?.cancel()
        feedbackDismissTask?.cancel()
    }

    private func loadInitialData() {
        activities = repository.getActivities()
        let sessions = repository.getSessions()
        applySessions(sessions)

        agendaEvents = repository.getAgendaEvents()
        agendaNotificationSettings = repository.getAgendaNotificationSettings()

        if let restored = repository.loadActiveTimer(),
           activities.contains(where: { $0.id == restored.activityId }) {
            selectedActivityId = restored.activityId
            accumulatedMillis = max(0, restored.accumulatedMillis)
            if restored.isPaused {
                startedAtEpochMillis = nil
                timerStatus = .paused
                elapsedMillis = accumulatedMillis
            } else {
                startedAtEpochMillis = restored.startedAtEpochMillis ?? clock.currentTimeMillis()
                timerStatus = .running
                elapsedMillis = computeCurrentElapsedMillis()
                startTicker()
            }
        } else {
            repository.saveActiveTimer(nil)
            selectedActivityId = activities.first?.id
            timerStatus = .idle
            elapsedMillis = 0
        }

        Task {
            await refreshNotificationPermission()
        }
    }

    func refreshNotificationPermission() async {
        hasNotificationPermission = await reminderScheduler.checkAuthorizationStatus()
    }

    func requestNotificationPermission() {
        Task {
            let granted = await reminderScheduler.requestAuthorization()
            if granted {
    hasNotificationPermission = true
} else {
    hasNotificationPermission = await reminderScheduler.checkAuthorizationStatus()
}
        }
    }

    func selectTab(_ tab: AppTab) {
        selectedTab = tab
    }

    func openAgendaFromNotification(dateIso: String?) {
        let targetDay = dateIso.flatMap { LocalDay(isoString: $0) } ?? clock.today()
        selectedTab = .agenda
        selectedAgendaDay = targetDay
        displayedMonth = YearMonth(day: targetDay)
    }

    // MARK: - Registro de Atividades (Cronômetro)

    func selectActivity(_ activityId: Int64) {
        guard timerStatus == .idle else { return }
        guard activities.contains(where: { $0.id == activityId }) else { return }
        selectedActivityId = activityId
    }

    func startTimer() {
        guard let activityId = selectedActivityId, timerStatus == .idle else { return }

        accumulatedMillis = 0
        startedAtEpochMillis = clock.currentTimeMillis()
        timerStatus = .running
        elapsedMillis = 0
        feedbackMessage = nil

        repository.saveActiveTimer(
            ActiveTimerSnapshot(
                activityId: activityId,
                accumulatedMillis: 0,
                startedAtEpochMillis: startedAtEpochMillis,
                isPaused: false
            )
        )
        startTicker()
    }

    func pauseTimer() {
        guard let activityId = selectedActivityId, timerStatus == .running else { return }

        accumulatedMillis = computeCurrentElapsedMillis()
        startedAtEpochMillis = nil
        stopTicker()

        timerStatus = .paused
        elapsedMillis = accumulatedMillis

        repository.saveActiveTimer(
            ActiveTimerSnapshot(
                activityId: activityId,
                accumulatedMillis: accumulatedMillis,
                startedAtEpochMillis: nil,
                isPaused: true
            )
        )
    }

    func resumeTimer() {
        guard let activityId = selectedActivityId, timerStatus == .paused else { return }

        startedAtEpochMillis = clock.currentTimeMillis()
        timerStatus = .running

        repository.saveActiveTimer(
            ActiveTimerSnapshot(
                activityId: activityId,
                accumulatedMillis: accumulatedMillis,
                startedAtEpochMillis: startedAtEpochMillis,
                isPaused: false
            )
        )
        startTicker()
    }

    func finishAndSaveTimer() {
        guard let activity = selectedActivity, timerStatus != .idle else { return }

        let finalDuration = max(1_000, computeCurrentElapsedMillis())
        let completedAt = clock.currentTimeMillis()

        stopTicker()
        accumulatedMillis = 0
        startedAtEpochMillis = nil
        timerStatus = .idle
        elapsedMillis = 0

        repository.saveActiveTimer(nil)
        _ = repository.recordSession(
            activityId: activity.id,
            durationMillis: finalDuration,
            completedAtMillis: completedAt
        )
        applySessions(repository.getSessions())

        let formatted = TimeFormatter.formatReadableDuration(finalDuration)
        showFeedback("\(activity.name) salvo • \(formatted)")
    }

    func cancelTimer() {
        guard timerStatus != .idle else { return }

        stopTicker()
        accumulatedMillis = 0
        startedAtEpochMillis = nil
        timerStatus = .idle
        elapsedMillis = 0
        repository.saveActiveTimer(nil)
    }

    @discardableResult
    func addActivity(rawName: String) -> Bool {
        let clean = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        if clean.isEmpty {
            addActivityError = "Digite o nome da atividade."
            return false
        }
        if clean.count > 32 {
            addActivityError = "Use no máximo 32 caracteres."
            return false
        }

        guard let created = repository.addActivity(name: clean) else {
            addActivityError = "Essa atividade já existe."
            return false
        }

        activities = repository.getActivities()
        if timerStatus == .idle {
            selectedActivityId = created.id
        }
        addActivityError = nil
        return true
    }

    func deleteActivity(_ activityId: Int64) {
        if timerStatus != .idle && selectedActivityId == activityId {
            return
        }
        repository.deleteActivity(activityId: activityId)
        activities = repository.getActivities()
        if selectedActivityId == activityId {
            selectedActivityId = activities.first?.id
        }
        applySessions(repository.getSessions())
    }

    func deleteSession(_ sessionId: Int64) {
        repository.deleteSession(sessionId: sessionId)
        applySessions(repository.getSessions())
    }

    // MARK: - Seção Agenda (Calendário mensal e notificações em horas/dias)

    func selectAgendaDay(_ day: LocalDay) {
        selectedAgendaDay = day
        displayedMonth = YearMonth(day: day)
    }

    func navigateAgendaMonth(deltaMonths: Int) {
        displayedMonth = displayedMonth.addingMonths(deltaMonths)
    }

    func jumpAgendaToToday() {
        let today = clock.today()
        todayDay = today
        selectedAgendaDay = today
        displayedMonth = YearMonth(day: today)
    }

    @discardableResult
    func saveAgendaEvent(
        existingId: Int64 = 0,
        rawTitle: String,
        rawNotes: String,
        day: LocalDay,
        hour: Int,
        minute: Int,
        notifyEnabled: Bool,
        isCompleted: Bool = false
    ) -> Bool {
        let cleanTitle = rawTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanNotes = rawNotes.trimmingCharacters(in: .whitespacesAndNewlines)

        if cleanTitle.isEmpty {
            agendaFormError = "Digite um título para o compromisso."
            return false
        }
        if cleanTitle.count > 48 {
            agendaFormError = "Use no máximo 48 caracteres no título."
            return false
        }
        if cleanNotes.count > 120 {
            agendaFormError = "Use no máximo 120 caracteres na observação."
            return false
        }

        let draft = AgendaEvent(
            id: existingId,
            title: cleanTitle,
            notes: cleanNotes,
            dateIso: day.isoString,
            hour: min(max(hour, 0), 23),
            minute: min(max(minute, 0), 59),
            notifyEnabled: notifyEnabled,
            isCompleted: isCompleted,
            createdAtMillis: clock.currentTimeMillis()
        )

        guard let saved = repository.upsertAgendaEvent(draft) else {
            agendaFormError = "Não foi possível salvar o compromisso."
            return false
        }

        reminderScheduler.scheduleForEvent(saved, settings: agendaNotificationSettings)
        agendaEvents = repository.getAgendaEvents()
        selectedAgendaDay = saved.localDay
        displayedMonth = YearMonth(day: saved.localDay)
        agendaFormError = nil

        let whenText = "\(CalendarUtils.formatCompactDate(saved.localDay)) às \(CalendarUtils.formatTime(hour: saved.hour, minute: saved.minute))"
        let actionWord = existingId > 0 ? "atualizado" : "agendado"
        showFeedback("\(saved.title) \(actionWord) • \(whenText)")

        if notifyEnabled && agendaNotificationSettings.hasAnyReminderActive && !hasNotificationPermission {
            requestNotificationPermission()
        }
        return true
    }

    func toggleAgendaEventCompleted(_ eventId: Int64) {
        guard let current = agendaEvents.first(where: { $0.id == eventId }) else { return }
        if let updated = repository.setAgendaEventCompleted(eventId: eventId, completed: !current.isCompleted) {
            reminderScheduler.scheduleForEvent(updated, settings: agendaNotificationSettings)
            agendaEvents = repository.getAgendaEvents()
        }
    }

    func deleteAgendaEvent(_ eventId: Int64) {
        reminderScheduler.cancelForEvent(eventId: eventId)
        repository.deleteAgendaEvent(eventId: eventId)
        agendaEvents = repository.getAgendaEvents()
        showFeedback("Compromisso removido")
    }

    func updateAgendaNotificationSettings(_ newSettings: AgendaNotificationSettings) {
        let sanitized = AgendaNotificationSettings(
            enabled: newSettings.enabled,
            notifyHoursEnabled: newSettings.notifyHoursEnabled,
            hoursBefore: min(max(newSettings.hoursBefore, CalendarUtils.minHoursBefore), CalendarUtils.maxHoursBefore),
            notifyDaysEnabled: newSettings.notifyDaysEnabled,
            daysBefore: min(max(newSettings.daysBefore, CalendarUtils.minDaysBefore), CalendarUtils.maxDaysBefore)
        )

        repository.saveAgendaNotificationSettings(sanitized)
        agendaNotificationSettings = sanitized
        reminderScheduler.rescheduleAll(events: agendaEvents, settings: sanitized)

        if sanitized.hasAnyReminderActive {
            showFeedback("Avisos salvos • \(CalendarUtils.formatNotificationSummary(sanitized))")
            if !hasNotificationPermission {
                requestNotificationPermission()
            }
        } else {
            showFeedback("Notificações da agenda desativadas")
        }
    }

    func clearAddActivityError() {
        addActivityError = nil
    }

    func clearAgendaFormError() {
        agendaFormError = nil
    }

    func showFeedback(_ message: String) {
        feedbackDismissTask?.cancel()
        feedbackMessage = message
        feedbackDismissTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_800_000_000)
            guard !Task.isCancelled else { return }
            self?.feedbackMessage = nil
        }
    }

    private func applySessions(_ sessions: [ActivitySession]) {
        summaries = SummaryCalculator.calculate(sessions: sessions)
        totalSessionsCount = sessions.count
        totalFocusedMillis = sessions.reduce(Int64(0)) { $0 + $1.durationMillis }
    }

    private func computeCurrentElapsedMillis() -> Int64 {
        if let started = startedAtEpochMillis {
            let delta = max(0, clock.currentTimeMillis() - started)
            return accumulatedMillis + delta
        }
        return accumulatedMillis
    }

    private func startTicker() {
        stopTicker()
        tickerTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { break }
                let current = self.computeCurrentElapsedMillis()
                if self.elapsedMillis != current {
                    self.elapsedMillis = current
                }
                try? await Task.sleep(nanoseconds: 200_000_000)
            }
        }
    }

    private func stopTicker() {
        tickerTask?.cancel()
        tickerTask = nil
    }
}
