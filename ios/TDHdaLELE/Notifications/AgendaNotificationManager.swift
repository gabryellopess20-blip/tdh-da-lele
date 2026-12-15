import Foundation
import UserNotifications

protocol ReminderScheduler {
    func scheduleForEvent(_ event: AgendaEvent, settings: AgendaNotificationSettings)
    func cancelForEvent(eventId: Int64)
    func rescheduleAll(events: [AgendaEvent], settings: AgendaNotificationSettings)
    func checkAuthorizationStatus() async -> Bool
    func requestAuthorization() async -> Bool
}

final class UserNotificationReminderScheduler: NSObject, ReminderScheduler, UNUserNotificationCenterDelegate {
    private let center: UNUserNotificationCenter
    var onNotificationTapped: ((String?) -> Void)?

    static let userInfoOpenTabKey = "openTab"
    static let userInfoEventDateKey = "eventDateIso"
    static let agendaTabValue = "AGENDA"

    init(center: UNUserNotificationCenter = .current()) {
        self.center = center
        super.init()
        self.center.delegate = self
    }

    func scheduleForEvent(_ event: AgendaEvent, settings: AgendaNotificationSettings) {
        cancelForEvent(eventId: event.id)

        let reminders = CalendarUtils.computeReminderTriggers(
            event: event,
            settings: settings,
            now: Date()
        )
        guard !reminders.isEmpty else { return }

        let compactDate = CalendarUtils.formatCompactDate(event.localDay)
        let formattedTime = CalendarUtils.formatTime(hour: event.hour, minute: event.minute)

        for reminder in reminders {
            let content = UNMutableNotificationContent()
            content.title = event.title
            content.sound = .default
            content.userInfo = [
                Self.userInfoOpenTabKey: Self.agendaTabValue,
                Self.userInfoEventDateKey: event.dateIso
            ]

            let timingMessage: String
            switch reminder.kind {
            case .days:
                if reminder.amount == 1 {
                    timingMessage = "Amanhã (\(compactDate) às \(formattedTime))"
                } else {
                    timingMessage = "Em \(reminder.amount) dias (\(compactDate) às \(formattedTime))"
                }
            case .hours:
                if reminder.amount == 1 {
                    timingMessage = "Em 1 hora (às \(formattedTime))"
                } else if reminder.amount > 1 {
                    timingMessage = "Em \(reminder.amount) horas (às \(formattedTime))"
                } else {
                    timingMessage = "Agora • marcado para \(formattedTime)"
                }
            }

            if !event.notes.isEmpty {
                content.body = "\(timingMessage) • \(event.notes)"
            } else {
                content.body = timingMessage
            }

            let components = Calendar.current.dateComponents(
                [.year, .month, .day, .hour, .minute, .second],
                from: reminder.triggerDate
            )
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            let request = UNNotificationRequest(
                identifier: identifier(eventId: event.id, kind: reminder.kind),
                content: content,
                trigger: trigger
            )

            center.add(request) { _ in }
        }
    }

    func cancelForEvent(eventId: Int64) {
        let ids = ReminderKind.allCases.map { identifier(eventId: eventId, kind: $0) }
        center.removePendingNotificationRequests(withIdentifiers: ids)
        center.removeDeliveredNotifications(withIdentifiers: ids)
    }

    func rescheduleAll(events: [AgendaEvent], settings: AgendaNotificationSettings) {
        for event in events {
            scheduleForEvent(event, settings: settings)
        }
    }

    func checkAuthorizationStatus() async -> Bool {
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        default:
            return false
        }
    }

    func requestAuthorization() async -> Bool {
        do {
            return try await center.requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            return false
        }
    }

    private func identifier(eventId: Int64, kind: ReminderKind) -> String {
        "tdh_agenda_\(eventId)_\(kind.rawValue.lowercased())"
    }

    // Exibe a notificação mesmo com o aplicativo aberto
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound, .list])
    }

    // Ao tocar na notificação, abre a aba Agenda no dia exato do compromisso
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let userInfo = response.notification.request.content.userInfo
        if let tab = userInfo[Self.userInfoOpenTabKey] as? String, tab == Self.agendaTabValue {
            let dateIso = userInfo[Self.userInfoEventDateKey] as? String
            DispatchQueue.main.async { [weak self] in
                self?.onNotificationTapped?(dateIso)
            }
        }
        completionHandler()
    }
}
