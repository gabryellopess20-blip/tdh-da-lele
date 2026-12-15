import SwiftUI

struct ResumoView: View {
    @ObservedObject var viewModel: TdhViewModel
    @State private var expandedActivityId: Int64?

    var body: some View {
        if viewModel.summaries.isEmpty {
            emptyState
        } else {
            let maxAverage = max(Int64(1), viewModel.summaries.map(\.averageMillis).max() ?? 1)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    // Resumo geral enxuto
                    HStack(spacing: 12) {
                        overviewCard(
                            label: "Registros",
                            value: "\(viewModel.totalSessionsCount)",
                            subtitle: viewModel.totalSessionsCount == 1 ? "sessão salva" : "sessões salvas",
                            valueColor: AppTheme.pinkPrimary
                        )

                        overviewCard(
                            label: "Tempo total",
                            value: TimeFormatter.formatReadableDuration(viewModel.totalFocusedMillis),
                            subtitle: "\(viewModel.summaries.count) \(viewModel.summaries.count == 1 ? "atividade" : "atividades")",
                            valueColor: AppTheme.pinkSoft
                        )
                    }

                    Text("Tempo médio por atividade")
                        .font(.headline)
                        .foregroundColor(AppTheme.textPrimary)
                        .padding(.top, 6)

                    ForEach(viewModel.summaries) { summary in
                        let ratio = min(max(Double(summary.averageMillis) / Double(maxAverage), 0.08), 1.0)
                        let isExpanded = expandedActivityId == summary.activityId

                        activitySummaryCard(
                            summary: summary,
                            progressRatio: ratio,
                            expanded: isExpanded
                        )
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
                .padding(.bottom, 16)
            }
        }
    }

    private func overviewCard(label: String, value: String, subtitle: String, valueColor: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.caption)
                .foregroundColor(AppTheme.textSecondary)

            Text(value)
                .font(.title2.weight(.bold))
                .monospacedDigit()
                .foregroundColor(valueColor)
                .lineLimit(1)

            Text(subtitle)
                .font(.caption)
                .foregroundColor(AppTheme.textMuted)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.darkSurface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(AppTheme.pinkTrack, lineWidth: 1)
        )
    }

    private func activitySummaryCard(
        summary: ActivitySummary,
        progressRatio: Double,
        expanded: Bool
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(summary.activityName)
                        .font(.headline)
                        .foregroundColor(AppTheme.textPrimary)
                        .lineLimit(2)

                    Text(summary.sessionCount == 1 ? "1 registro" : "\(summary.sessionCount) registros")
                        .font(.caption)
                        .foregroundColor(AppTheme.textMuted)
                }

                Spacer(minLength: 12)

                VStack(alignment: .trailing, spacing: 1) {
                    Text("média")
                        .font(.caption)
                        .foregroundColor(AppTheme.textSecondary)

                    Text(TimeFormatter.formatReadableDuration(summary.averageMillis))
                        .font(.title3.weight(.bold))
                        .monospacedDigit()
                        .foregroundColor(AppTheme.pinkPrimary)
                }
            }

            // Barra visual proporcional rosa
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(AppTheme.pinkTrack)
                        .frame(height: 8)

                    Capsule()
                        .fill(AppTheme.pinkBarGradient)
                        .frame(width: max(12, geo.size.width * progressRatio), height: 8)
                }
            }
            .frame(height: 8)

            HStack {
                Text(
                    "Menor: \(TimeFormatter.formatReadableDuration(summary.minMillis))  •  Maior: \(TimeFormatter.formatReadableDuration(summary.maxMillis))"
                )
                .font(.caption)
                .foregroundColor(AppTheme.textSecondary)

                Spacer()

                Image(systemName: expanded ? "chevron.up" : "chevron.down")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(AppTheme.textMuted)
            }

            if expanded {
                VStack(alignment: .leading, spacing: 8) {
                    Divider().overlay(AppTheme.darkBorder)

                    Text("Registros recentes")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(AppTheme.pinkSoft)

                    ForEach(Array(summary.recentSessions.prefix(8))) { session in
                        HStack {
                            Text(TimeFormatter.formatShortDateTime(session.completedAtMillis))
                                .font(.subheadline)
                                .foregroundColor(AppTheme.textSecondary)

                            Spacer()

                            Text(TimeFormatter.formatReadableDuration(session.durationMillis))
                                .font(.subheadline.weight(.semibold))
                                .monospacedDigit()
                                .foregroundColor(AppTheme.textPrimary)

                            Button {
                                viewModel.deleteSession(session.id)
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(AppTheme.roseDanger.opacity(0.85))
                                    .frame(width: 28, height: 28)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.leading, 12)
                        .padding(.trailing, 4)
                        .padding(.vertical, 6)
                        .background(
                            AppTheme.darkSurfaceElevated,
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                        )
                    }
                }
                .padding(.top, 2)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .background(AppTheme.darkSurface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(expanded ? AppTheme.pinkPrimary.opacity(0.6) : AppTheme.darkBorder, lineWidth: 1)
        )
        .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .onTapGesture {
            withAnimation(.easeInOut(duration: 0.2)) {
                expandedActivityId = expanded ? nil : summary.activityId
            }
        }
    }

    private var emptyState: some View {
        VStack {
            Spacer()

            VStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(AppTheme.pinkContainer)
                        .frame(width: 64, height: 64)
                    Image(systemName: "chart.bar.fill")
                        .font(.system(size: 26, weight: .semibold))
                        .foregroundColor(AppTheme.pinkPrimary)
                }

                Text("Nenhum registro ainda")
                    .font(.title3.weight(.bold))
                    .foregroundColor(AppTheme.textPrimary)

                Text("Escolha uma atividade na aba Registro e cronometre o tempo para ver a média de cada uma aqui.")
                    .font(.subheadline)
                    .foregroundColor(AppTheme.textSecondary)
                    .multilineTextAlignment(.center)

                Button {
                    viewModel.selectTab(.registro)
                } label: {
                    Text("Ir para Registro")
                        .font(.subheadline.weight(.bold))
                        .foregroundColor(AppTheme.pinkOnPrimary)
                        .padding(.horizontal, 24)
                        .padding(.vertical, 14)
                        .background(AppTheme.pinkPrimary, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(.plain)
                .padding(.top, 4)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 32)
            .frame(maxWidth: .infinity)
            .background(AppTheme.darkSurface, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .stroke(AppTheme.pinkTrack, lineWidth: 1)
            )
            .padding(.horizontal, 24)

            Spacer()
        }
    }
}
