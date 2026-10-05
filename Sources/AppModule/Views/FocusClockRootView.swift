import SwiftUI
import FocusClockCore

#if os(iOS)
import UIKit
#endif

struct FocusClockRootView: View {
    @EnvironmentObject private var model: FocusClockAppModel
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            if model.isFocusing {
                FocusSessionView()
            } else {
                DashboardShellView()
            }
        }
        .background(FocusClockTheme.background)
        .preferredColorScheme(.dark)
#if os(iOS)
        .statusBarHidden(model.isFocusing)
        .persistentSystemOverlays(model.isFocusing ? .hidden : .automatic)
#endif
        .animation(.easeInOut(duration: 0.25), value: model.isFocusing)
        .onAppear { updateIdleTimer() }
        .onChange(of: model.isFocusing) { _, _ in updateIdleTimer() }
        .onChange(of: model.settings.keepScreenAwake) { _, _ in updateIdleTimer() }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            model.refreshProtectionStatus()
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

private struct DashboardShellView: View {
    @EnvironmentObject private var model: FocusClockAppModel

    var body: some View {
        GeometryReader { proxy in
            switch DashboardLayoutPolicy.presentation(forWidth: Double(proxy.size.width)) {
            case .regular:
                regularLayout
            case .compact:
                compactLayout
            }
        }
        .background(FocusClockTheme.pageGradient)
    }

    private var regularLayout: some View {
        HStack(spacing: 0) {
            NavigationRail()
                .frame(width: 148)

            Rectangle()
                .fill(Color.white.opacity(0.08))
                .frame(width: 1)

            pageContent
        }
        .padding(.leading, 24)
        .padding(.trailing, 32)
        .padding(.vertical, 28)
    }

    private var compactLayout: some View {
        VStack(spacing: 0) {
            pageContent

            Rectangle()
                .fill(Color.white.opacity(0.08))
                .frame(height: 1)

            CompactNavigationBar()
                .frame(height: 76)
        }
        .padding(.horizontal, 12)
        .padding(.top, 12)
        .padding(.bottom, 6)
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
                            .font(.system(size: 19, weight: .medium))
                        Text(model.localizedTitle(for: page))
                            .font(.caption2.weight(.medium))
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, minHeight: 58)
                    .foregroundStyle(model.page == page ? .white : FocusClockTheme.secondaryText)
                }
                .focusGlassButton()
                .tint(model.page == page ? FocusClockTheme.accent : .clear)
                .accessibilityIdentifier("page-\(page.rawValue)")
            }
        }
        .padding(.horizontal, 4)
        .padding(.vertical, 8)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("compact-navigation")
    }
}

private struct NavigationRail: View {
    @EnvironmentObject private var model: FocusClockAppModel

    var body: some View {
        VStack(spacing: 20) {
            ZStack {
                Circle()
                    .fill(FocusClockTheme.accent.opacity(0.12))
                    .frame(width: 48, height: 48)
                Image(systemName: "circle.dotted")
                    .font(.system(size: 23, weight: .medium))
                    .foregroundStyle(FocusClockTheme.accent)
            }
            .padding(.bottom, 18)

            ForEach(FocusClockAppModel.Page.allCases) { page in
                Button {
                    model.page = page
                } label: {
                    VStack(spacing: 8) {
                        Image(systemName: page.symbol)
                            .font(.system(size: 21, weight: .medium))
                            .frame(height: 24)
                        Text(model.localizedTitle(for: page))
                            .font(.system(size: 13, weight: .medium))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .foregroundStyle(model.page == page ? .white : FocusClockTheme.secondaryText)
                }
                .focusGlassButton()
                .tint(model.page == page ? FocusClockTheme.accent : .clear)
                .accessibilityIdentifier("page-\(page.rawValue)")
            }

            Spacer()

            Text("FOCUS\nCLOCK")
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .tracking(2.2)
                .multilineTextAlignment(.center)
                .foregroundStyle(FocusClockTheme.faintText)
        }
        .padding(.vertical, 8)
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
