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
