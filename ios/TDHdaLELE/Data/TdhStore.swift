import Foundation

protocol TdhRepository {
    func getActivities() -> [ActivityItem]
    func addActivity(name: String) -> ActivityItem?
    func deleteActivity(activityId: Int64)
    func getSessions() -> [ActivitySession]
    func recordSession(activityId: Int64, durationMillis: Int64, completedAtMillis: Int64) -> ActivitySession?
    func deleteSession(sessionId: Int64)
    func loadActiveTimer() -> ActiveTimerSnapshot?
    func saveActiveTimer(_ snapshot: ActiveTimerSnapshot?)

    func getAgendaEvents() -> [AgendaEvent]
    func upsertAgendaEvent(_ event: AgendaEvent) -> AgendaEvent?
    func setAgendaEventCompleted(eventId: Int64, completed: Bool) -> AgendaEvent?
    func deleteAgendaEvent(eventId: Int64)
    func getAgendaNotificationSettings() -> AgendaNotificationSettings
    func saveAgendaNotificationSettings(_ settings: AgendaNotificationSettings)
}

final class JsonFileTdhRepository: TdhRepository {
    private struct PersistedStore: Codable {
        var nextActivityId: Int64
        var nextSessionId: Int64
        var nextAgendaId: Int64
        var activities: [ActivityItem]
        var sessions: [ActivitySession]
        var agendaEvents: [AgendaEvent]
    }

    static let defaultActivities = [
        "Estudar",
        "Ler",
        "Arrumar o quarto",
        "Tomar banho",
        "Fazer tarefas",
        "Exercício"
    ]

    private let fileURL: URL
    private let userDefaults: UserDefaults
    private var store: PersistedStore

    private let activeTimerKey = "tdh_active_timer_snapshot_v1"
    private let notificationSettingsKey = "tdh_agenda_notification_settings_v2"

    init(fileURL: URL? = nil, userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
        if let customURL = fileURL {
            self.fileURL = customURL
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.temporaryDirectory
            let folder = appSupport.appendingPathComponent("TDHdaLELE", isDirectory: true)
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            self.fileURL = folder.appendingPathComponent("tdh_da_lele_store.json")
        }

        if let data = try? Data(contentsOf: self.fileURL),
           let decoded = try? JSONDecoder().decode(PersistedStore.self, from: data) {
            self.store = decoded
        } else {
            let seeded = Self.defaultActivities.enumerated().map { index, name in
                ActivityItem(id: Int64(index + 1), name: name, isCustom: false)
            }
            self.store = PersistedStore(
                nextActivityId: Int64(seeded.count + 1),
                nextSessionId: 1,
                nextAgendaId: 1,
                activities: seeded,
                sessions: [],
                agendaEvents: []
            )
            persistToDisk()
        }
    }

    func getActivities() -> [ActivityItem] {
        store.activities
    }

    func addActivity(name: String) -> ActivityItem? {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanName.isEmpty else { return nil }
        guard !store.activities.contains(where: { $0.name.caseInsensitiveCompare(cleanName) == .orderedSame }) else {
            return nil
        }

        let created = ActivityItem(id: store.nextActivityId, name: cleanName, isCustom: true)
        store.nextActivityId += 1
        store.activities.append(created)
        persistToDisk()
        return created
    }

    func deleteActivity(activityId: Int64) {
        store.activities.removeAll { $0.id == activityId }
        store.sessions.removeAll { $0.activityId == activityId }
        persistToDisk()
    }

    func getSessions() -> [ActivitySession] {
        store.sessions.sorted { lhs, rhs in
            if lhs.completedAtMillis != rhs.completedAtMillis {
                return lhs.completedAtMillis > rhs.completedAtMillis
            }
            return lhs.id > rhs.id
        }
    }

    func recordSession(activityId: Int64, durationMillis: Int64, completedAtMillis: Int64) -> ActivitySession? {
        guard let activity = store.activities.first(where: { $0.id == activityId }) else {
            return nil
        }

        let session = ActivitySession(
            id: store.nextSessionId,
            activityId: activityId,
            activityName: activity.name,
            durationMillis: durationMillis,
            completedAtMillis: completedAtMillis
        )
        store.nextSessionId += 1
        store.sessions.append(session)
        persistToDisk()
        return session
    }

    func deleteSession(sessionId: Int64) {
        store.sessions.removeAll { $0.id == sessionId }
        persistToDisk()
    }

    func loadActiveTimer() -> ActiveTimerSnapshot? {
        guard let data = userDefaults.data(forKey: activeTimerKey) else { return nil }
        return try? JSONDecoder().decode(ActiveTimerSnapshot.self, from: data)
    }

    func saveActiveTimer(_ snapshot: ActiveTimerSnapshot?) {
        if let snapshot, let data = try? JSONEncoder().encode(snapshot) {
            userDefaults.set(data, forKey: activeTimerKey)
        } else {
            userDefaults.removeObject(forKey: activeTimerKey)
        }
    }

    func getAgendaEvents() -> [AgendaEvent] {
        store.agendaEvents.sorted { lhs, rhs in
            if lhs.dateIso != rhs.dateIso { return lhs.dateIso < rhs.dateIso }
            if lhs.hour != rhs.hour { return lhs.hour < rhs.hour }
            if lhs.minute != rhs.minute { return lhs.minute < rhs.minute }
            return lhs.id < rhs.id
        }
    }

    func upsertAgendaEvent(_ event: AgendaEvent) -> AgendaEvent? {
        let cleanTitle = event.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanTitle.isEmpty else { return nil }
        let cleanNotes = event.notes.trimmingCharacters(in: .whitespacesAndNewlines)

        if event.id <= 0 {
            let created = AgendaEvent(
                id: store.nextAgendaId,
                title: cleanTitle,
                notes: cleanNotes,
                dateIso: event.dateIso,
                hour: min(max(event.hour, 0), 23),
                minute: min(max(event.minute, 0), 59),
                notifyEnabled: event.notifyEnabled,
                isCompleted: event.isCompleted,
                createdAtMillis: event.createdAtMillis
            )
            store.nextAgendaId += 1
            store.agendaEvents.append(created)
            persistToDisk()
            return created
        } else if let idx = store.agendaEvents.firstIndex(where: { $0.id == event.id }) {
            let updated = AgendaEvent(
                id: event.id,
                title: cleanTitle,
                notes: cleanNotes,
                dateIso: event.dateIso,
                hour: min(max(event.hour, 0), 23),
                minute: min(max(event.minute, 0), 59),
                notifyEnabled: event.notifyEnabled,
                isCompleted: event.isCompleted,
                createdAtMillis: store.agendaEvents[idx].createdAtMillis
            )
            store.agendaEvents[idx] = updated
            persistToDisk()
            return updated
        }
        return nil
    }

    func setAgendaEventCompleted(eventId: Int64, completed: Bool) -> AgendaEvent? {
        guard let idx = store.agendaEvents.firstIndex(where: { $0.id == eventId }) else {
            return nil
        }
        let current = store.agendaEvents[idx]
        let updated = AgendaEvent(
            id: current.id,
            title: current.title,
            notes: current.notes,
            dateIso: current.dateIso,
            hour: current.hour,
            minute: current.minute,
            notifyEnabled: current.notifyEnabled,
            isCompleted: completed,
            createdAtMillis: current.createdAtMillis
        )
        store.agendaEvents[idx] = updated
        persistToDisk()
        return updated
    }

    func deleteAgendaEvent(eventId: Int64) {
        store.agendaEvents.removeAll { $0.id == eventId }
        persistToDisk()
    }

    func getAgendaNotificationSettings() -> AgendaNotificationSettings {
        guard let data = userDefaults.data(forKey: notificationSettingsKey),
              let decoded = try? JSONDecoder().decode(AgendaNotificationSettings.self, from: data) else {
            return AgendaNotificationSettings()
        }
        return AgendaNotificationSettings(
            enabled: decoded.enabled,
            notifyHoursEnabled: decoded.notifyHoursEnabled,
            hoursBefore: min(max(decoded.hoursBefore, CalendarUtils.minHoursBefore), CalendarUtils.maxHoursBefore),
            notifyDaysEnabled: decoded.notifyDaysEnabled,
            daysBefore: min(max(decoded.daysBefore, CalendarUtils.minDaysBefore), CalendarUtils.maxDaysBefore)
        )
    }

    func saveAgendaNotificationSettings(_ settings: AgendaNotificationSettings) {
        if let data = try? JSONEncoder().encode(settings) {
            userDefaults.set(data, forKey: notificationSettingsKey)
        }
    }

    private func persistToDisk() {
        if let data = try? JSONEncoder().encode(store) {
            try? data.write(to: fileURL, options: [.atomic])
        }
    }
}
