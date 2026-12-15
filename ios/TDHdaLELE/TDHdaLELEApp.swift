import SwiftUI

@main
struct TDHdaLELEApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var viewModel: TdhViewModel

    init() {
        let repository = JsonFileTdhRepository()
        let scheduler = UserNotificationReminderScheduler()
        let vm = TdhViewModel(
            repository: repository,
            reminderScheduler: scheduler
        )
        scheduler.onNotificationTapped = { dateIso in
            Task { @MainActor in
                vm.openAgendaFromNotification(dateIso: dateIso)
            }
        }
        _viewModel = StateObject(wrappedValue: vm)
    }

    var body: some Scene {
        WindowGroup {
            ContentView(viewModel: viewModel)
                .preferredColorScheme(.dark)
                .tint(AppTheme.pinkPrimary)
                .environment(\.locale, Locale(identifier: "pt_BR"))
                .onChange(of: scenePhase) { newPhase in
                    if newPhase == .active {
                        Task {
                            await viewModel.refreshNotificationPermission()
                        }
                    }
                }
        }
    }
}
