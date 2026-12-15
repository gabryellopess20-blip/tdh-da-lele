import SwiftUI

struct AgendaView: View {
    @ObservedObject var viewModel: TdhViewModel

    @State private var showEventSheet = false
    @State private var editingEvent: AgendaEvent?
    @State private var showNotificationSheet = false
    @State private var eventToDelete: AgendaEvent?

    private let calendarColumns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)

    var body: some View {
        let eventsByDay = viewModel.eventsByDay
        let selectedEvents = viewModel.selectedDayEvents
        let upcoming = viewModel.upcomingEvents
        let showJumpToday = viewModel.displayedMonth != YearMonth(day: viewModel.todayDay)
            || viewModel.selectedAgendaDay != viewModel.todayDay

        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                notificationStrip

                monthlyCalendarCard(
                    eventsByDay: eventsByDay,
                    showJumpToday: showJumpToday
                )

                // Cabeçalho do dia selecionado + "+ Novo"
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(CalendarUtils.formatDayHeading(day: viewModel.selectedAgendaDay, today: viewModel.todayDay))
                            .font(.headline)
                            .foregroundColor(AppTheme.textPrimary)

                        Text(
                            selectedEvents.isEmpty
                                ? "Dia livre"
                                : (selectedEvents.count == 1 ? "1 compromisso" : "\(selectedEvents.count) compromissos")
                        )
                        .font(.caption)
                        .foregroundColor(AppTheme.textMuted)
                    }

                    Spacer()

                    Button {
                        viewModel.clearAgendaFormError()
                        editingEvent = nil
                        showEventSheet = true
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "plus")
                                .font(.system(size: 13, weight: .bold))
                            Text("Novo")
                                .font(.subheadline.weight(.bold))
                        }
                        .foregroundColor(AppTheme.pinkOnPrimary)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(AppTheme.pinkPrimary, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.top, 2)

                if selectedEvents.isEmpty {
                    VStack(spacing: 6) {
                        Text("Nenhum compromisso neste dia")
                            .font(.body.weight(.medium))
                            .foregroundColor(AppTheme.textSecondary)

                        Text("Toque em \"+ Novo\" para agendar uma atividade ou compromisso futuro.")
                            .font(.subheadline)
                            .foregroundColor(AppTheme.textMuted)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 22)
                    .frame(maxWidth: .infinity)
                    .background(AppTheme.darkSurface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .stroke(AppTheme.darkBorder, lineWidth: 1)
                    )

                    if !upcoming.isEmpty {
                        Text("Próximos agendados")
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(AppTheme.pinkSoft)
                            .padding(.top, 4)

                        VStack(spacing: 10) {
                            ForEach(upcoming) { event in
                                upcomingCard(event)
                            }
                        }
                    }
                } else {
                    VStack(spacing: 12) {
                        ForEach(selectedEvents) { event in
                            agendaEventCard(event)
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
            .padding(.bottom, 16)
        }
        .sheet(isPresented: $showEventSheet) {
            AgendaEventSheet(
                viewModel: viewModel,
                initialEvent: editingEvent,
                defaultDay: viewModel.selectedAgendaDay
            )
        }
        .sheet(isPresented: $showNotificationSheet) {
            AgendaNotificationSettingsSheet(viewModel: viewModel)
        }
        .alert(
            "Excluir compromisso?",
            isPresented: Binding(
                get: { eventToDelete != nil },
                set: { if !$0 { eventToDelete = nil } }
            ),
            presenting: eventToDelete
        ) { item in
            Button("Manter", role: .cancel) { eventToDelete = nil }
            Button("Excluir", role: .destructive) {
                viewModel.deleteAgendaEvent(item.id)
                eventToDelete = nil
            }
        } message: { item in
            Text("\"\(item.title)\" será removido da agenda e suas notificações serão canceladas.")
        }
    }

    private var notificationStrip: some View {
        let settings = viewModel.agendaNotificationSettings
        let isActive = settings.hasAnyReminderActive && viewModel.hasNotificationPermission
        let statusText: String
        if !settings.enabled {
            statusText = "Notificações desativadas"
        } else if !settings.hasAnyReminderActive {
            statusText = "Nenhum lembrete selecionado"
        } else if !viewModel.hasNotificationPermission {
            statusText = "Permitir notificações no iPhone"
        } else {
            statusText = CalendarUtils.formatNotificationSummary(settings)
        }

        return Button {
            showNotificationSheet = true
        } label: {
            HStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(isActive ? AppTheme.pinkContainer : AppTheme.darkSurfaceElevated)
                        .frame(width: 34, height: 34)
                    Image(systemName: settings.hasAnyReminderActive ? "bell.fill" : "bell.slash.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(isActive ? AppTheme.pinkPrimary : AppTheme.textMuted)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text("Avisos da agenda")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(AppTheme.textPrimary)
                    Text(statusText)
                        .font(.caption)
                        .foregroundColor(isActive ? AppTheme.pinkSoft : AppTheme.textSecondary)
                        .lineLimit(1)
                }

                Spacer()

                Text("Configurar")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(AppTheme.pinkSoft)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(AppTheme.pinkContainer, in: Capsule())
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity)
            .background(
                isActive ? AppTheme.darkSurfaceSelected : AppTheme.darkSurface,
                in: RoundedRectangle(cornerRadius: 18, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(isActive ? AppTheme.pinkPrimary.opacity(0.45) : AppTheme.darkBorder, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func monthlyCalendarCard(
        eventsByDay: [LocalDay: [AgendaEvent]],
        showJumpToday: Bool
    ) -> some View {
        let cells = CalendarUtils.buildMonthGrid(yearMonth: viewModel.displayedMonth)

        return VStack(spacing: 12) {
            // Navegação de mês
            HStack {
                Button {
                    viewModel.navigateAgendaMonth(deltaMonths: -1)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(AppTheme.pinkSoft)
                        .frame(width: 38, height: 38)
                        .background(AppTheme.darkSurfaceElevated, in: Circle())
                }
                .buttonStyle(.plain)

                Spacer()

                HStack(spacing: 8) {
                    Text(CalendarUtils.formatMonthYear(viewModel.displayedMonth))
                        .font(.headline.weight(.bold))
                        .foregroundColor(AppTheme.textPrimary)

                    if showJumpToday {
                        Button {
                            viewModel.jumpAgendaToToday()
                        } label: {
                            Text("Hoje")
                                .font(.caption.weight(.semibold))
                                .foregroundColor(AppTheme.pinkSoft)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(AppTheme.pinkContainer, in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }

                Spacer()

                Button {
                    viewModel.navigateAgendaMonth(deltaMonths: 1)
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(AppTheme.pinkSoft)
                        .frame(width: 38, height: 38)
                        .background(AppTheme.darkSurfaceElevated, in: Circle())
                }
                .buttonStyle(.plain)
            }

            // Dias da semana (Dom a Sáb)
            LazyVGrid(columns: calendarColumns, spacing: 6) {
                ForEach(Array(CalendarUtils.weekdayInitials.enumerated()), id: \.offset) { idx, letter in
                    Text(letter)
                        .font(.caption.weight(.semibold))
                        .foregroundColor(idx == 0 ? AppTheme.pinkPrimary : AppTheme.textMuted)
                        .frame(maxWidth: .infinity)
                }
            }

            // Grade de dias
            LazyVGrid(columns: calendarColumns, spacing: 6) {
                ForEach(cells) { cell in
                    let dayEvents = eventsByDay[cell.day] ?? []
                    calendarDayCell(
                        cell: cell,
                        isSelected: cell.day == viewModel.selectedAgendaDay,
                        isToday: cell.day == viewModel.todayDay,
                        pendingCount: dayEvents.filter { !$0.isCompleted }.count,
                        totalCount: dayEvents.count
                    )
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 16)
        .background(AppTheme.darkSurface, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .stroke(AppTheme.pinkTrack, lineWidth: 1)
        )
    }

    private func calendarDayCell(
        cell: CalendarDayCell,
        isSelected: Bool,
        isToday: Bool,
        pendingCount: Int,
        totalCount: Int
    ) -> some View {
        let textColor: Color
        if isSelected {
            textColor = AppTheme.pinkOnPrimary
        } else if isToday {
            textColor = AppTheme.pinkSoft
        } else if cell.isCurrentMonth {
            textColor = AppTheme.textPrimary
        } else {
            textColor = AppTheme.textMuted.opacity(0.42)
        }

        return Button {
            viewModel.selectAgendaDay(cell.day)
        } label: {
            VStack(spacing: 2) {
                Text("\(cell.day.day)")
                    .font(.subheadline.weight(isSelected || isToday ? .bold : .medium))
                    .foregroundColor(textColor)

                if totalCount > 0 {
                    HStack(spacing: 2) {
                        ForEach(0..<min(totalCount, 3), id: \.self) { _ in
                            Circle()
                                .fill(
                                    isSelected
                                        ? AppTheme.pinkOnPrimary
                                        : (pendingCount > 0 ? AppTheme.pinkPrimary : AppTheme.pinkMuted)
                                )
                                .frame(width: 4, height: 4)
                        }
                    }
                }
            }
            .frame(width: 40, height: 40)
            .background {
                if isSelected {
                    Circle().fill(AppTheme.pinkPrimary)
                } else if isToday {
                    Circle()
                        .fill(AppTheme.pinkContainer.opacity(0.45))
                        .overlay(Circle().stroke(AppTheme.pinkPrimary, lineWidth: 1.4))
                }
            }
            .frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(.plain)
    }

    private func agendaEventCard(_ event: AgendaEvent) -> some View {
        let alertActive = viewModel.agendaNotificationSettings.hasAnyReminderActive
            && viewModel.hasNotificationPermission
            && event.notifyEnabled
            && !event.isCompleted

        return HStack(spacing: 12) {
            Button {
                viewModel.toggleAgendaEventCompleted(event.id)
            } label: {
                ZStack {
                    Circle()
                        .fill(event.isCompleted ? AppTheme.pinkPrimary : AppTheme.darkBackground)
                        .frame(width: 28, height: 28)
                        .overlay(
                            Circle()
                                .stroke(event.isCompleted ? AppTheme.pinkPrimary : AppTheme.pinkMuted, lineWidth: 1.5)
                        )

                    if event.isCompleted {
                        Image(systemName: "checkmark")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(AppTheme.pinkOnPrimary)
                    }
                }
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(CalendarUtils.formatTime(hour: event.hour, minute: event.minute))
                        .font(.caption.weight(.bold))
                        .monospacedDigit()
                        .foregroundColor(event.isCompleted ? AppTheme.textMuted : AppTheme.pinkSoft)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 3)
                        .background(
                            event.isCompleted ? AppTheme.darkSurfaceElevated : AppTheme.pinkContainer,
                            in: Capsule()
                        )

                    if alertActive {
                        Image(systemName: "bell.fill")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(AppTheme.pinkPrimary)
                    }
                }

                Text(event.title)
                    .font(.headline)
                    .foregroundColor(event.isCompleted ? AppTheme.textMuted : AppTheme.textPrimary)
                    .strikethrough(event.isCompleted, color: AppTheme.textMuted)
                    .lineLimit(2)

                if !event.notes.isEmpty {
                    Text(event.notes)
                        .font(.subheadline)
                        .foregroundColor(event.isCompleted ? AppTheme.textMuted : AppTheme.textSecondary)
                        .lineLimit(2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .onTapGesture {
                viewModel.clearAgendaFormError()
                editingEvent = event
                showEventSheet = true
            }

            Button {
                eventToDelete = event
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(AppTheme.roseDanger.opacity(0.85))
                    .frame(width: 32, height: 32)
            }
            .buttonStyle(.plain)
        }
        .padding(.leading, 14)
        .padding(.trailing, 8)
        .padding(.vertical, 14)
        .background(
            event.isCompleted ? AppTheme.darkSurface.opacity(0.72) : AppTheme.darkSurface,
            in: RoundedRectangle(cornerRadius: 20, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(event.isCompleted ? AppTheme.darkBorder : AppTheme.pinkTrack, lineWidth: 1)
        )
    }

    private func upcomingCard(_ event: AgendaEvent) -> some View {
        Button {
            viewModel.selectAgendaDay(event.localDay)
        } label: {
            HStack(spacing: 12) {
                Text("\(CalendarUtils.formatCompactDate(event.localDay)) • \(CalendarUtils.formatTime(hour: event.hour, minute: event.minute))")
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                    .foregroundColor(AppTheme.pinkSoft)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(AppTheme.pinkContainer, in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                Text(event.title)
                    .font(.body)
                    .foregroundColor(AppTheme.textPrimary)
                    .lineLimit(1)

                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(AppTheme.darkSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(AppTheme.darkBorder, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

private struct AgendaEventSheet: View {
    @ObservedObject var viewModel: TdhViewModel
    let initialEvent: AgendaEvent?
    let defaultDay: LocalDay

    @Environment(\.dismiss) private var dismiss

    @State private var title: String
    @State private var notes: String
    @State private var selectedDate: Date
    @State private var notifyEnabled: Bool

    init(viewModel: TdhViewModel, initialEvent: AgendaEvent?, defaultDay: LocalDay) {
        self.viewModel = viewModel
        self.initialEvent = initialEvent
        self.defaultDay = defaultDay

        _title = State(initialValue: initialEvent?.title ?? "")
        _notes = State(initialValue: initialEvent?.notes ?? "")
        let baseDay = initialEvent?.localDay ?? defaultDay
        let hour = initialEvent?.hour ?? 9
        let minute = initialEvent?.minute ?? 0
        _selectedDate = State(initialValue: baseDay.toDate(hour: hour, minute: minute))
        _notifyEnabled = State(initialValue: initialEvent?.notifyEnabled ?? true)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.darkBackground.ignoresSafeArea()

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 14) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Título")
                                .font(.caption.weight(.semibold))
                                .foregroundColor(AppTheme.pinkSoft)

                            TextField("Ex: Consulta médica, Prova", text: $title)
                                .textInputAutocapitalization(.sentences)
                                .onChange(of: title) { newValue in
                                    if newValue.count > 48 {
                                        title = String(newValue.prefix(48))
                                    }
                                    viewModel.clearAgendaFormError()
                                }
                                .padding(14)
                                .foregroundColor(AppTheme.textPrimary)
                                .background(AppTheme.darkSurface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .stroke(
                                            viewModel.agendaFormError != nil ? AppTheme.roseDanger : AppTheme.darkBorder,
                                            lineWidth: 1
                                        )
                                )

                            if let error = viewModel.agendaFormError {
                                Text(error)
                                    .font(.caption)
                                    .foregroundColor(AppTheme.roseDanger)
                            }
                        }

                        // Data e horário nativos em tema escuro rosa
                        VStack(spacing: 12) {
                            DatePicker(
                                "Data",
                                selection: $selectedDate,
                                displayedComponents: [.date]
                            )
                            .foregroundColor(AppTheme.textPrimary)

                            Divider().overlay(AppTheme.darkBorder)

                            DatePicker(
                                "Horário",
                                selection: $selectedDate,
                                displayedComponents: [.hourAndMinute]
                            )
                            .foregroundColor(AppTheme.textPrimary)
                        }
                        .padding(14)
                        .background(AppTheme.darkSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(AppTheme.darkBorder, lineWidth: 1)
                        )

                        VStack(alignment: .leading, spacing: 6) {
                            Text("Observação (opcional)")
                                .font(.caption.weight(.semibold))
                                .foregroundColor(AppTheme.textSecondary)

                            TextField("Detalhes rápidos...", text: $notes, axis: .vertical)
                                .lineLimit(2...3)
                                .textInputAutocapitalization(.sentences)
                                .onChange(of: notes) { newValue in
                                    if newValue.count > 120 {
                                        notes = String(newValue.prefix(120))
                                    }
                                    viewModel.clearAgendaFormError()
                                }
                                .padding(14)
                                .foregroundColor(AppTheme.textPrimary)
                                .background(AppTheme.darkSurface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .stroke(AppTheme.darkBorder, lineWidth: 1)
                                )
                        }

                        // Lembrete individual
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Notificar compromisso")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundColor(AppTheme.textPrimary)
                                Text(
                                    viewModel.agendaNotificationSettings.hasAnyReminderActive
                                        ? CalendarUtils.formatNotificationSummary(viewModel.agendaNotificationSettings)
                                        : "Ative os avisos no topo da Agenda"
                                )
                                .font(.caption)
                                .foregroundColor(AppTheme.textMuted)
                            }

                            Spacer()

                            Toggle("", isOn: $notifyEnabled)
                                .labelsHidden()
                                .tint(AppTheme.pinkPrimary)
                        }
                        .padding(14)
                        .background(AppTheme.darkSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(AppTheme.darkBorder, lineWidth: 1)
                        )
                    }
                    .padding(20)
                }
            }
            .navigationTitle(initialEvent == nil ? "Novo compromisso" : "Editar compromisso")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") {
                        viewModel.clearAgendaFormError()
                        dismiss()
                    }
                    .foregroundColor(AppTheme.textSecondary)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salvar") {
                        saveEvent()
                    }
                    .fontWeight(.bold)
                    .foregroundColor(AppTheme.pinkPrimary)
                }
            }
        }
        .preferredColorScheme(.dark)
        .tint(AppTheme.pinkPrimary)
        .environment(\.locale, Locale(identifier: "pt_BR"))
    }

    private func saveEvent() {
        let cal = Calendar(identifier: .gregorian)
        let comps = cal.dateComponents([.year, .month, .day, .hour, .minute], from: selectedDate)
        let chosenDay = LocalDay(
            year: comps.year ?? defaultDay.year,
            month: comps.month ?? defaultDay.month,
            day: comps.day ?? defaultDay.day
        )
        let saved = viewModel.saveAgendaEvent(
            existingId: initialEvent?.id ?? 0,
            rawTitle: title,
            rawNotes: notes,
            day: chosenDay,
            hour: comps.hour ?? 9,
            minute: comps.minute ?? 0,
            notifyEnabled: notifyEnabled,
            isCompleted: initialEvent?.isCompleted ?? false
        )
        if saved {
            dismiss()
        }
    }
}

private struct AgendaNotificationSettingsSheet: View {
    @ObservedObject var viewModel: TdhViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var enabled: Bool
    @State private var notifyHoursEnabled: Bool
    @State private var hoursBefore: Int
    @State private var notifyDaysEnabled: Bool
    @State private var daysBefore: Int

    init(viewModel: TdhViewModel) {
        self.viewModel = viewModel
        let current = viewModel.agendaNotificationSettings
        _enabled = State(initialValue: current.enabled)
        _notifyHoursEnabled = State(initialValue: current.notifyHoursEnabled)
        _hoursBefore = State(initialValue: current.hoursBefore)
        _notifyDaysEnabled = State(initialValue: current.notifyDaysEnabled)
        _daysBefore = State(initialValue: current.daysBefore)
    }

    private var draftSettings: AgendaNotificationSettings {
        AgendaNotificationSettings(
            enabled: enabled,
            notifyHoursEnabled: notifyHoursEnabled,
            hoursBefore: hoursBefore,
            notifyDaysEnabled: notifyDaysEnabled,
            daysBefore: daysBefore
        )
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.darkBackground.ignoresSafeArea()

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 14) {
                        // Chave principal
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Ativar lembretes")
                                    .font(.headline)
                                    .foregroundColor(AppTheme.textPrimary)
                                Text("Receba avisos em horas e em dias antes")
                                    .font(.caption)
                                    .foregroundColor(AppTheme.textSecondary)
                            }
                            Spacer()
                            Toggle("", isOn: $enabled)
                                .labelsHidden()
                                .tint(AppTheme.pinkPrimary)
                        }
                        .padding(14)
                        .background(AppTheme.darkSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(AppTheme.darkBorder, lineWidth: 1)
                        )

                        if draftSettings.hasAnyReminderActive && !viewModel.hasNotificationPermission {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("O iPhone precisa da sua permissão para exibir os avisos da agenda.")
                                    .font(.subheadline)
                                    .foregroundColor(AppTheme.pinkSoft)

                                Button("Permitir notificações agora") {
                                    viewModel.requestNotificationPermission()
                                }
                                .font(.subheadline.weight(.bold))
                                .foregroundColor(AppTheme.pinkPrimary)
                            }
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(
                                AppTheme.pinkContainer.opacity(0.7),
                                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .stroke(AppTheme.pinkPrimary.opacity(0.5), lineWidth: 1)
                            )
                        }

                        // 1º lembrete: Horas antes
                        ReminderLeadCard(
                            title: "Aviso em horas antes",
                            valueLabel: CalendarUtils.formatHoursBefore(hoursBefore),
                            masterEnabled: enabled,
                            sectionEnabled: $notifyHoursEnabled,
                            value: $hoursBefore,
                            range: CalendarUtils.minHoursBefore...CalendarUtils.maxHoursBefore,
                            quickOptions: CalendarUtils.quickHoursOptions,
                            quickLabel: { "\($0)h" }
                        )

                        // 2º lembrete: Dias antes
                        ReminderLeadCard(
                            title: "Aviso em dias antes",
                            valueLabel: CalendarUtils.formatDaysBefore(daysBefore),
                            masterEnabled: enabled,
                            sectionEnabled: $notifyDaysEnabled,
                            value: $daysBefore,
                            range: CalendarUtils.minDaysBefore...CalendarUtils.maxDaysBefore,
                            quickOptions: CalendarUtils.quickDaysOptions,
                            quickLabel: { $0 == 1 ? "1 dia" : "\($0) dias" }
                        )

                        Text("Os dois lembretes podem ficar ativos juntos para cada compromisso futuro.")
                            .font(.caption)
                            .foregroundColor(AppTheme.textMuted)
                            .padding(.top, 2)
                    }
                    .padding(20)
                }
            }
            .navigationTitle("Notificações da Agenda")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") {
                        dismiss()
                    }
                    .foregroundColor(AppTheme.textSecondary)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salvar") {
                        viewModel.updateAgendaNotificationSettings(draftSettings)
                        dismiss()
                    }
                    .fontWeight(.bold)
                    .foregroundColor(AppTheme.pinkPrimary)
                }
            }
        }
        .preferredColorScheme(.dark)
        .tint(AppTheme.pinkPrimary)
    }
}

private struct ReminderLeadCard: View {
    let title: String
    let valueLabel: String
    let masterEnabled: Bool
    @Binding var sectionEnabled: Bool
    @Binding var value: Int
    let range: ClosedRange<Int>
    let quickOptions: [Int]
    let quickLabel: (Int) -> String

    private var active: Bool { masterEnabled && sectionEnabled }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(masterEnabled ? AppTheme.textPrimary : AppTheme.textMuted)
                Spacer()
                Toggle("", isOn: $sectionEnabled)
                    .labelsHidden()
                    .disabled(!masterEnabled)
                    .tint(AppTheme.pinkPrimary)
            }

            HStack {
                Button {
                    if value > range.lowerBound { value -= 1 }
                } label: {
                    Image(systemName: "minus")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(active && value > range.lowerBound ? AppTheme.pinkSoft : AppTheme.textMuted)
                        .frame(width: 36, height: 36)
                        .background(
                            active && value > range.lowerBound ? AppTheme.pinkContainer : AppTheme.darkSurfaceElevated,
                            in: Circle()
                        )
                }
                .disabled(!active || value <= range.lowerBound)
                .buttonStyle(.plain)

                Spacer()

                Text(valueLabel)
                    .font(.headline.weight(.bold))
                    .foregroundColor(active ? AppTheme.pinkPrimary : AppTheme.textMuted)

                Spacer()

                Button {
                    if value < range.upperBound { value += 1 }
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(active && value < range.upperBound ? AppTheme.pinkSoft : AppTheme.textMuted)
                        .frame(width: 36, height: 36)
                        .background(
                            active && value < range.upperBound ? AppTheme.pinkContainer : AppTheme.darkSurfaceElevated,
                            in: Circle()
                        )
                }
                .disabled(!active || value >= range.upperBound)
                .buttonStyle(.plain)
            }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 56), spacing: 6)], spacing: 6) {
                ForEach(quickOptions, id: \.self) { option in
                    let isSelected = value == option
                    Button {
                        if active { value = option }
                    } label: {
                        Text(quickLabel(option))
                            .font(.caption.weight(isSelected && active ? .bold : .medium))
                            .foregroundColor(
                                !active
                                    ? AppTheme.textMuted
                                    : (isSelected ? AppTheme.pinkOnPrimary : AppTheme.textSecondary)
                            )
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                            .background(
                                !active
                                    ? AppTheme.darkBackground
                                    : (isSelected ? AppTheme.pinkPrimary : AppTheme.darkSurfaceElevated),
                                in: Capsule()
                            )
                            .overlay(
                                Capsule()
                                    .stroke(
                                        !active
                                            ? AppTheme.darkBorder
                                            : (isSelected ? AppTheme.pinkPrimary : AppTheme.darkBorder),
                                        lineWidth: 1
                                    )
                            )
                    }
                    .disabled(!active)
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(14)
        .background(AppTheme.darkSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(active ? AppTheme.pinkPrimary.opacity(0.45) : AppTheme.darkBorder, lineWidth: 1)
        )
    }
}
