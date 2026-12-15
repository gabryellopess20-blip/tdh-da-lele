import SwiftUI

struct RegistroView: View {
    @ObservedObject var viewModel: TdhViewModel

    @State private var showAddActivitySheet = false
    @State private var activityToDelete: ActivityItem?
    @State private var showCancelConfirm = false
    @State private var pulseActive = false

    private let gridColumns = [
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10)
    ]

    var body: some View {
        Group {
            if viewModel.timerStatus == .idle {
                idleContent
                    .transition(.opacity)
            } else {
                activeFocusContent
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.22), value: viewModel.timerStatus == .idle)
        .sheet(isPresented: $showAddActivitySheet) {
            AddActivitySheet(viewModel: viewModel)
        }
        .alert(
            "Remover atividade?",
            isPresented: Binding(
                get: { activityToDelete != nil },
                set: { if !$0 { activityToDelete = nil } }
            ),
            presenting: activityToDelete
        ) { item in
            Button("Manter", role: .cancel) { activityToDelete = nil }
            Button("Remover", role: .destructive) {
                viewModel.deleteActivity(item.id)
                activityToDelete = nil
            }
        } message: { item in
            Text("A atividade \"\(item.name)\" e os registros salvos dela serão removidos.")
        }
        .alert("Descartar este tempo?", isPresented: $showCancelConfirm) {
            Button("Continuar", role: .cancel) {}
            Button("Descartar", role: .destructive) {
                viewModel.cancelTimer()
            }
        } message: {
            Text("O cronômetro voltará ao início sem salvar este registro.")
        }
    }

    private var idleContent: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 20) {
                // Cartão principal do cronômetro
                VStack(spacing: 16) {
                    Text(viewModel.selectedActivity?.name ?? "Escolha uma atividade")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(AppTheme.pinkSoft)
                        .lineLimit(1)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 7)
                        .background(AppTheme.pinkContainer, in: Capsule())

                    Text("00:00")
                        .font(.system(size: 50, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundColor(AppTheme.textPrimary)

                    Text(
                        viewModel.selectedActivity != nil
                            ? "Pronto para começar sem distrações"
                            : "Adicione ou toque em uma atividade abaixo"
                    )
                    .font(.subheadline)
                    .foregroundColor(AppTheme.textSecondary)
                    .multilineTextAlignment(.center)

                    Button {
                        viewModel.startTimer()
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "play.fill")
                                .font(.system(size: 16, weight: .bold))
                            Text("Iniciar atividade")
                                .font(.headline.weight(.bold))
                        }
                        .foregroundColor(
                            viewModel.selectedActivity != nil ? AppTheme.pinkOnPrimary : AppTheme.textMuted
                        )
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(
                            viewModel.selectedActivity != nil
                                ? AppTheme.pinkPrimary
                                : AppTheme.darkSurfaceElevated,
                            in: RoundedRectangle(cornerRadius: 18, style: .continuous)
                        )
                    }
                    .disabled(viewModel.selectedActivity == nil)
                    .buttonStyle(.plain)
                    .padding(.top, 4)
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 24)
                .frame(maxWidth: .infinity)
                .background(AppTheme.darkSurface, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .stroke(AppTheme.pinkTrack, lineWidth: 1)
                )

                // Seletor de atividades
                VStack(spacing: 12) {
                    HStack {
                        Text("Selecione a atividade")
                            .font(.headline)
                            .foregroundColor(AppTheme.textPrimary)

                        Spacer()

                        Button {
                            viewModel.clearAddActivityError()
                            showAddActivitySheet = true
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "plus")
                                    .font(.system(size: 12, weight: .bold))
                                Text("Nova")
                                    .font(.caption.weight(.semibold))
                            }
                            .foregroundColor(AppTheme.pinkSoft)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(AppTheme.pinkContainer, in: Capsule())
                            .overlay(
                                Capsule()
                                    .stroke(AppTheme.pinkMuted.opacity(0.6), lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }

                    if viewModel.activities.isEmpty {
                        Text("Toque em \"+ Nova\" para criar sua primeira atividade.")
                            .font(.subheadline)
                            .foregroundColor(AppTheme.textSecondary)
                            .multilineTextAlignment(.center)
                            .padding(20)
                            .frame(maxWidth: .infinity)
                            .background(AppTheme.darkSurface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 20, style: .continuous)
                                    .stroke(AppTheme.darkBorder, lineWidth: 1)
                            )
                    } else {
                        LazyVGrid(columns: gridColumns, spacing: 10) {
                            ForEach(viewModel.activities) { item in
                                activityCard(item)
                            }
                        }

                        Text("Toque para escolher • Segure para remover")
                            .font(.caption)
                            .foregroundColor(AppTheme.textMuted)
                            .padding(.top, 2)
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
    }

    private func activityCard(_ item: ActivityItem) -> some View {
        let isSelected = item.id == viewModel.selectedActivityId

        return HStack(spacing: 10) {
            Circle()
                .fill(isSelected ? AppTheme.pinkPrimary : AppTheme.pinkMuted.opacity(0.45))
                .frame(width: 10, height: 10)

            Text(item.name)
                .font(.body.weight(isSelected ? .semibold : .regular))
                .foregroundColor(isSelected ? AppTheme.textPrimary : AppTheme.textSecondary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, minHeight: 54, alignment: .leading)
        .background(
            isSelected ? AppTheme.darkSurfaceSelected : AppTheme.darkSurface,
            in: RoundedRectangle(cornerRadius: 18, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(isSelected ? AppTheme.pinkPrimary : AppTheme.darkBorder, lineWidth: isSelected ? 1.5 : 1)
        )
        .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .onTapGesture {
            viewModel.selectActivity(item.id)
        }
        .onLongPressGesture {
            activityToDelete = item
        }
        .contextMenu {
            Button(role: .destructive) {
                activityToDelete = item
            } label: {
                Label("Remover atividade", systemImage: "trash")
            }
        }
    }

    private var activeFocusContent: some View {
        let isRunning = viewModel.timerStatus == .running
        let minuteFraction = Double(viewModel.elapsedMillis % 60_000) / 60_000.0
        let progress = viewModel.elapsedMillis == 0 ? 0.025 : max(0.025, minuteFraction)

        return ScrollView(showsIndicators: false) {
            VStack(spacing: 28) {
                VStack(spacing: 10) {
                    HStack(spacing: 8) {
                        Circle()
                            .fill(isRunning ? AppTheme.pinkPrimary : AppTheme.textMuted)
                            .opacity(isRunning ? (pulseActive ? 1.0 : 0.45) : 1.0)
                            .frame(width: 8, height: 8)
                            .animation(
                                isRunning
                                    ? .easeInOut(duration: 1.4).repeatForever(autoreverses: true)
                                    : .default,
                                value: pulseActive
                            )

                        Text(isRunning ? "Foco em andamento" : "Pausado")
                            .font(.caption.weight(.semibold))
                            .foregroundColor(isRunning ? AppTheme.pinkSoft : AppTheme.textSecondary)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(
                        isRunning ? AppTheme.pinkContainer : AppTheme.darkSurfaceElevated,
                        in: Capsule()
                    )

                    Text(viewModel.selectedActivity?.name ?? "Atividade")
                        .font(.title2.weight(.bold))
                        .foregroundColor(AppTheme.textPrimary)
                        .multilineTextAlignment(.center)
                }

                // Anel circular rosa minimalista
                ZStack {
                    Circle()
                        .fill(AppTheme.darkSurface)
                        .padding(12)

                    Circle()
                        .stroke(AppTheme.pinkTrack, lineWidth: 12)

                    Circle()
                        .trim(from: 0, to: progress)
                        .stroke(
                            AppTheme.pinkRingGradient,
                            style: StrokeStyle(lineWidth: 12, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))

                    VStack(spacing: 4) {
                        Text(TimeFormatter.formatStopwatch(viewModel.elapsedMillis))
                            .font(.system(size: 48, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundColor(AppTheme.textPrimary)

                        Text(isRunning ? "Um passo de cada vez" : "Retome quando quiser")
                            .font(.caption)
                            .foregroundColor(AppTheme.textSecondary)
                    }
                }
                .frame(width: 244, height: 244)
                .padding(.vertical, 8)

                // Controles
                VStack(spacing: 12) {
                    Button {
                        viewModel.finishAndSaveTimer()
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "checkmark")
                                .font(.system(size: 16, weight: .bold))
                            Text("Concluir e salvar")
                                .font(.headline.weight(.bold))
                        }
                        .foregroundColor(AppTheme.pinkOnPrimary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(AppTheme.pinkPrimary, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }
                    .buttonStyle(.plain)

                    Button {
                        if isRunning {
                            viewModel.pauseTimer()
                        } else {
                            viewModel.resumeTimer()
                        }
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: isRunning ? "pause.fill" : "play.fill")
                                .font(.system(size: 15, weight: .semibold))
                            Text(isRunning ? "Pausar" : "Retomar")
                                .font(.headline)
                        }
                        .foregroundColor(AppTheme.pinkSoft)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .background(AppTheme.darkSurface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .stroke(AppTheme.pinkPrimary.opacity(0.7), lineWidth: 1.2)
                        )
                    }
                    .buttonStyle(.plain)

                    Button {
                        if viewModel.elapsedMillis >= 5_000 {
                            showCancelConfirm = true
                        } else {
                            viewModel.cancelTimer()
                        }
                    } label: {
                        Text("Cancelar registro")
                            .font(.subheadline)
                            .foregroundColor(AppTheme.textMuted)
                            .padding(.vertical, 8)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 20)
        }
        .onAppear {
            pulseActive = true
        }
        .onDisappear {
            pulseActive = false
        }
    }
}

private struct AddActivitySheet: View {
    @ObservedObject var viewModel: TdhViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var activityName = ""

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.darkBackground.ignoresSafeArea()

                VStack(alignment: .leading, spacing: 14) {
                    Text("Digite o nome da atividade que você deseja cronometrar.")
                        .font(.subheadline)
                        .foregroundColor(AppTheme.textSecondary)

                    TextField("Ex: Escovar os dentes", text: $activityName)
                        .textInputAutocapitalization(.sentences)
                        .submitLabel(.done)
                        .onChange(of: activityName) { newValue in
                            if newValue.count > 32 {
                                activityName = String(newValue.prefix(32))
                            }
                            viewModel.clearAddActivityError()
                        }
                        .onSubmit {
                            saveAndDismiss()
                        }
                        .padding(14)
                        .foregroundColor(AppTheme.textPrimary)
                        .background(AppTheme.darkSurface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(
                                    viewModel.addActivityError != nil ? AppTheme.roseDanger : AppTheme.pinkPrimary.opacity(0.7),
                                    lineWidth: 1.2
                                )
                        )

                    if let error = viewModel.addActivityError {
                        Text(error)
                            .font(.caption)
                            .foregroundColor(AppTheme.roseDanger)
                    }

                    Spacer()
                }
                .padding(20)
            }
            .navigationTitle("Nova atividade")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") {
                        viewModel.clearAddActivityError()
                        dismiss()
                    }
                    .foregroundColor(AppTheme.textSecondary)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Adicionar") {
                        saveAndDismiss()
                    }
                    .fontWeight(.bold)
                    .foregroundColor(AppTheme.pinkPrimary)
                }
            }
        }
        .presentationDetents([.medium])
        .preferredColorScheme(.dark)
    }

    private func saveAndDismiss() {
        if viewModel.addActivity(rawName: activityName) {
            dismiss()
        }
    }
}
