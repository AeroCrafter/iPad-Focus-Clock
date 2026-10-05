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
    }

    private var regularLayout: some View {
        HStack(spacing: 18) {
            NavigationRail()
                .frame(width: 160)

            Rectangle()
                .fill(FocusClockTheme.hairline)
                .frame(width: 1)

            pageContent
        }
        .padding(.leading, 26)
        .padding(.trailing, 34)
        .padding(.vertical, 24)
    }

    private var compactLayout: some View {
        VStack(spacing: 0) {
            pageContent

            Rectangle()
                .fill(FocusClockTheme.hairline)
                .frame(height: 1)

            CompactNavigationBar()
                .frame(height: 82)
        }
        .padding(.horizontal, 18)
        .padding(.top, 16)
        .padding(.bottom, 10)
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
                            .font(.system(size: 18, weight: .semibold))
                        Text(model.localizedTitle(for: page))
                            .font(.caption2.weight(.medium))
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, minHeight: 58)
                    .foregroundStyle(model.page == page ? .white : FocusClockTheme.secondaryText)
                    .background(
                        model.page == page
                            ? FocusClockTheme.accent.opacity(0.18)
                            : Color.clear,
                        in: RoundedRectangle(cornerRadius: 18, style: .continuous)
                    )
                    .overlay {
                        if model.page == page {
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .stroke(FocusClockTheme.accent.opacity(0.36), lineWidth: 0.8)
                        }
                    }
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("page-\(page.rawValue)")
            }
        }
        .padding(8)
        .focusGlassCard(radius: 25)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("compact-navigation")
    }
}

private struct NavigationRail: View {
    @EnvironmentObject private var model: FocusClockAppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 11) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(FocusClockTheme.accent.opacity(0.18))
                    Image(systemName: "circle.dotted")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(FocusClockTheme.accent)
                }
                .frame(width: 42, height: 42)

                VStack(alignment: .leading, spacing: 2) {
                    Text("FOCUS")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .tracking(2.4)
                    Text("CLOCK")
                        .font(.system(size: 9, weight: .semibold, design: .rounded))
                        .tracking(2.2)
                        .foregroundStyle(FocusClockTheme.faintText)
                }
            }
            .padding(.bottom, 18)

            ForEach(FocusClockAppModel.Page.allCases) { page in
                Button {
                    model.page = page
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: page.symbol)
                            .font(.system(size: 18, weight: .semibold))
                            .frame(width: 24)
                        Text(model.localizedTitle(for: page))
                            .font(.system(size: 14, weight: .semibold))
                        Spacer(minLength: 0)
                        if model.page == page {
                            Circle()
                                .fill(FocusClockTheme.accent)
                                .frame(width: 6, height: 6)
                        }
                    }
                    .padding(.horizontal, 14)
                    .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                    .foregroundStyle(model.page == page ? .white : FocusClockTheme.secondaryText)
                    .background(
                        model.page == page
                            ? FocusClockTheme.accent.opacity(0.16)
                            : Color.clear,
                        in: RoundedRectangle(cornerRadius: 17, style: .continuous)
                    )
                    .overlay {
                        if model.page == page {
                            RoundedRectangle(cornerRadius: 17, style: .continuous)
                                .stroke(FocusClockTheme.accent.opacity(0.32), lineWidth: 0.8)
                        }
                    }
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("page-\(page.rawValue)")
            }

            Spacer()

            HStack(spacing: 8) {
                Image(systemName: "sparkles")
                    .font(.caption)
                Text("MAKE SPACE FOR WHAT MATTERS")
                    .font(.system(size: 9, weight: .semibold, design: .rounded))
                    .tracking(1.2)
                    .lineLimit(2)
            }
                .foregroundStyle(FocusClockTheme.faintText)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 10)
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
