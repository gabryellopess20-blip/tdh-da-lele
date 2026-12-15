import SwiftUI

struct ContentView: View {
    @ObservedObject var viewModel: TdhViewModel

    var body: some View {
        ZStack(alignment: .bottom) {
            AppTheme.darkBackground
                .ignoresSafeArea()

            VStack(spacing: 0) {
                topHeader

                Group {
                    switch viewModel.selectedTab {
                    case .registro:
                        RegistroView(viewModel: viewModel)
                    case .agenda:
                        AgendaView(viewModel: viewModel)
                    case .resumo:
                        ResumoView(viewModel: viewModel)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .animation(.easeInOut(duration: 0.18), value: viewModel.selectedTab)

                bottomTabBar
            }

            if let message = viewModel.feedbackMessage {
                feedbackToast(message)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 86)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.22), value: viewModel.feedbackMessage)
    }

    private var topHeader: some View {
        HStack(spacing: 12) {
            HStack(spacing: 12) {
                Image("AppLogo")
                    .resizable()
                    .scaledToFill()
                    .frame(width: 38, height: 38)
                    .clipShape(Circle())
                    .overlay(
                        Circle()
                            .stroke(AppTheme.pinkPrimary, lineWidth: 1.5)
                    )

                Text("TDH da LELÊ")
                    .font(.title3.weight(.bold))
                    .foregroundColor(AppTheme.textPrimary)
            }

            Spacer()

            if viewModel.selectedTab != .registro && viewModel.timerStatus != .idle {
                Button {
                    viewModel.selectTab(.registro)
                } label: {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(AppTheme.pinkPrimary)
                            .frame(width: 7, height: 7)
                        Text(TimeFormatter.formatStopwatch(viewModel.elapsedMillis))
                            .font(.subheadline.weight(.semibold))
                            .monospacedDigit()
                            .foregroundColor(AppTheme.pinkSoft)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(AppTheme.pinkContainer, in: Capsule())
                    .overlay(
                        Capsule()
                            .stroke(AppTheme.pinkPrimary, lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(AppTheme.darkBackground)
    }

    private var bottomTabBar: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(AppTheme.darkBorder)
                .frame(height: 1)

            HStack(spacing: 0) {
                tabButton(tab: .registro, title: "Registro", systemImage: "timer")
                tabButton(tab: .agenda, title: "Agenda", systemImage: "calendar")
                tabButton(tab: .resumo, title: "Resumo", systemImage: "chart.bar.fill")
            }
            .padding(.horizontal, 12)
            .padding(.top, 8)
            .padding(.bottom, 6)
            .background(AppTheme.darkSurface.ignoresSafeArea(edges: .bottom))
        }
    }

    private func tabButton(tab: AppTab, title: String, systemImage: String) -> some View {
        let isSelected = viewModel.selectedTab == tab

        return Button {
            viewModel.selectTab(tab)
        } label: {
            VStack(spacing: 4) {
                ZStack {
                    if isSelected {
                        Capsule()
                            .fill(AppTheme.pinkContainer)
                            .frame(width: 58, height: 32)
                    }
                    Image(systemName: systemImage)
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(isSelected ? AppTheme.pinkPrimary : AppTheme.textMuted)
                }
                .frame(height: 32)

                Text(title)
                    .font(.caption.weight(isSelected ? .bold : .medium))
                    .foregroundColor(isSelected ? AppTheme.pinkSoft : AppTheme.textMuted)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func feedbackToast(_ text: String) -> some View {
        Text(text)
            .font(.subheadline.weight(.medium))
            .foregroundColor(AppTheme.pinkSoft)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity)
            .background(AppTheme.pinkContainer, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(AppTheme.pinkPrimary.opacity(0.45), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.35), radius: 12, y: 6)
    }
}
