import SwiftUI
import FocusClockCore

#if os(iOS)
import UIKit
#endif

struct FocusClockRootView: View {
    @EnvironmentObject private var model: FocusClockAppModel
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack {
            Group {
                if model.isFocusing {
                    FocusSessionView()
                } else {
                    DashboardShellView()
                }
            }

            if let notice = model.completionNotice {
                Color.black.opacity(0.68)
                    .ignoresSafeArea()
                    .transition(.opacity)

                FocusCompletionDialog(notice: notice)
                    .transition(.scale(scale: 0.94).combined(with: .opacity))
            }
        }
        .background(FocusClockTheme.background)
        .preferredColorScheme(.dark)
#if os(iOS)
        .statusBarHidden(model.isFocusing)
        .persistentSystemOverlays(model.isFocusing ? .hidden : .automatic)
#endif
        .animation(.easeInOut(duration: 0.25), value: model.isFocusing)
        .animation(.spring(response: 0.42, dampingFraction: 0.86), value: model.completionNotice?.id)
        .onAppear { updateIdleTimer() }
        .onChange(of: model.isFocusing) { _, _ in updateIdleTimer() }
        .onChange(of: model.settings.keepScreenAwake) { _, _ in updateIdleTimer() }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                model.refreshProtectionStatus()
            case .background:
                model.handleAppEnteredBackground()
            case .inactive:
                break
            @unknown default:
                break
            }
        }
        .onDisappear {
#if os(iOS)
            UIApplication.shared.isIdleTimerDisabled = false
#endif
        }
    }

    private func updateIdleTimer() {
#if os(iOS)
        UIApplication.shared.isIdleTimerDisabled = model.isFocusing && model.settings.keepScreenAwake
#endif
    }
}

private struct FocusCompletionDialog: View {
    @EnvironmentObject private var model: FocusClockAppModel
    let notice: FocusClockAppModel.CompletionNotice

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                Circle()
                    .fill(FocusClockTheme.mint.opacity(0.08))
                    .frame(width: 112, height: 112)
                    .blur(radius: 8)

                Circle()
                    .stroke(FocusClockTheme.mint.opacity(0.20), lineWidth: 1)
                    .frame(width: 88, height: 88)

                Image(systemName: "checkmark")
                    .font(.system(size: 32, weight: .semibold))
                    .foregroundStyle(FocusClockTheme.mint)
            }
            .padding(.bottom, 22)

            Text(model.settings.language == .chinese ? "专注完成" : "Focus complete")
                .font(.system(size: 34, weight: .bold, design: .rounded))
                .foregroundStyle(.white)

            Text(model.settings.language == .chinese ? "做得很好，这次专注已经保存。" : "Well done. This focus session has been saved.")
                .font(.system(size: 16, weight: .medium, design: .rounded))
                .foregroundStyle(FocusClockTheme.secondaryText)
                .multilineTextAlignment(.center)
                .padding(.top, 9)

            HStack(spacing: 10) {
                Image(systemName: "timer")
                    .foregroundStyle(FocusClockTheme.mint)
                Text(durationText)
                    .monospacedDigit()
                Text(model.settings.language == .chinese ? "已完成" : "completed")
                    .foregroundStyle(FocusClockTheme.secondaryText)
            }
            .font(.system(size: 14, weight: .semibold, design: .rounded))
            .padding(.horizontal, 18)
            .frame(minHeight: 42)
            .focusGlass(in: Capsule(), tint: FocusClockTheme.mint.opacity(0.09))
            .padding(.top, 22)

            Button {
                model.dismissCompletionNotice()
            } label: {
                Text(model.settings.language == .chinese ? "完成" : "Done")
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .background(Color.white, in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("dismiss-completion")
            .padding(.top, 28)
        }
        .padding(.horizontal, 34)
        .padding(.vertical, 36)
        .frame(maxWidth: 510)
        .focusGlassCard(radius: 34, tint: FocusClockTheme.mint.opacity(0.06))
        .shadow(color: .black.opacity(0.65), radius: 54, y: 28)
        .padding(28)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("focus-completion-dialog")
    }

    private var durationText: String {
        let totalSeconds = max(0, Int(notice.plannedDuration.rounded()))
        if totalSeconds >= 3_600 {
            return String(
                format: "%02d:%02d:%02d",
                totalSeconds / 3_600,
                (totalSeconds % 3_600) / 60,
                totalSeconds % 60
            )
        }
        return String(format: "%02d:%02d", totalSeconds / 60, totalSeconds % 60)
    }
}

private struct DashboardShellView: View {
    @EnvironmentObject private var model: FocusClockAppModel

    var body: some View {
        ZStack {
            FocusPageBackground()

            GeometryReader { proxy in
                switch DashboardLayoutPolicy.presentation(forWidth: Double(proxy.size.width)) {
                case .regular:
                    regularLayout
                case .compact:
                    compactLayout
                }
            }
        }
        .contentShape(Rectangle())
        .simultaneousGesture(pageSwipeGesture)
    }

    private var pageSwipeGesture: some Gesture {
        DragGesture(minimumDistance: 36)
            .onEnded { gesture in
                guard abs(gesture.translation.width) > abs(gesture.translation.height) * 1.25,
                      abs(gesture.translation.width) > 70 else { return }
                withAnimation(.easeInOut(duration: 0.22)) {
                    model.navigatePage(by: gesture.translation.width < 0 ? 1 : -1)
                }
            }
    }

    private var regularLayout: some View {
        VStack(spacing: 0) {
            MinimalTopNavigation()
                .frame(height: 72)
            pageContent
        }
        .padding(.horizontal, 26)
        .padding(.top, 14)
        .padding(.bottom, 20)
    }

    private var compactLayout: some View {
        VStack(spacing: 0) {
            pageContent
            CompactNavigationBar()
                .frame(height: 72)
        }
        .padding(.horizontal, 14)
        .padding(.top, 10)
        .padding(.bottom, 8)
    }

    @ViewBuilder
    private var pageContent: some View {
        Group {
            switch model.page {
            case .focus:
                FocusHomeView()
            case .history:
                HistoryView()
            case .analysis:
                AnalysisView()
            case .settings:
                SettingsView()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct MinimalTopNavigation: View {
    @EnvironmentObject private var model: FocusClockAppModel

    var body: some View {
        ZStack {
            HStack(spacing: 22) {
                HStack(spacing: 10) {
                    Image(systemName: "circle.dotted")
                        .font(.system(size: 16, weight: .semibold))
                    Text("FOCUS CLOCK")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .tracking(2)
                }
                .foregroundStyle(Color.white.opacity(0.82))

                Spacer()

                HStack(spacing: 7) {
                    Circle()
                        .fill(FocusClockTheme.mint)
                        .frame(width: 5, height: 5)
                    Text(model.settings.language == .chinese ? "准备就绪" : "READY")
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .tracking(1.5)
                }
                .foregroundStyle(FocusClockTheme.faintText)
            }

            HStack(spacing: 4) {
                ForEach(FocusClockAppModel.Page.allCases) { page in
                    Button {
                        model.page = page
                    } label: {
                        Text(model.localizedTitle(for: page))
                            .font(.system(size: 14, weight: .semibold, design: .rounded))
                            .padding(.horizontal, 16)
                            .frame(minHeight: 40)
                        .foregroundStyle(model.page == page ? .white : FocusClockTheme.faintText)
                        .background(
                            model.page == page ? Color.white.opacity(0.09) : Color.clear,
                            in: Capsule()
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("page-\(page.rawValue)")
                }
            }
            .padding(5)
            .focusGlass(in: Capsule(), interactive: true)
        }
        .padding(.horizontal, 8)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("dashboard-top-navigation")
    }
}

private struct CompactNavigationBar: View {
    @EnvironmentObject private var model: FocusClockAppModel

    var body: some View {
        HStack(spacing: 8) {
            ForEach(FocusClockAppModel.Page.allCases) { page in
                Button {
                    model.page = page
                } label: {
                    VStack(spacing: 5) {
                        Image(systemName: page.symbol)
                            .font(.system(size: 18, weight: .semibold))
                        Text(model.localizedTitle(for: page))
                            .font(.caption2.weight(.medium))
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, minHeight: 58)
                    .foregroundStyle(model.page == page ? .white : FocusClockTheme.secondaryText)
                    .background(
                        model.page == page
                            ? Color.white.opacity(0.08)
                            : Color.clear,
                        in: RoundedRectangle(cornerRadius: 15, style: .continuous)
                    )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("page-\(page.rawValue)")
            }
        }
        .padding(.horizontal, 5)
        .padding(.top, 7)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(FocusClockTheme.hairline)
                .frame(height: 1)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("compact-navigation")
    }
}

private extension FocusClockAppModel {
    func localizedTitle(for page: Page) -> String {
        switch page {
        case .focus: text.focus
        case .history: text.history
        case .analysis: text.analysis
        case .settings: text.settings
        }
    }
}
