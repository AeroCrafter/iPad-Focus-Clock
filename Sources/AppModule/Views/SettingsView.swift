import SwiftUI
import FocusClockCore
#if os(iOS)
import UIKit
#endif

struct SettingsView: View {
    @EnvironmentObject private var model: FocusClockAppModel
    @Environment(\.scenePhase) private var scenePhase
    @State private var showQuoteStudio = false
    @State private var showBackgroundPicker = false

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 22) {
                PageHeader(
                    eyebrow: model.text.preferences.uppercased(),
                    title: model.text.settings,
                    subtitle: model.settings.language == .chinese ? "让专注变成适合你的样子。" : "Make focus feel like yours."
                )

                SettingsGroup(title: model.text.preferences) {
                    SettingsValueRow(symbol: "globe", title: model.settings.language == .chinese ? "语言" : "Language", detail: model.settings.language.title) {
                        Menu {
                            ForEach(AppLanguage.allCases) { language in
                                Button(language.title) {
                                    model.updateSettings { $0.language = language }
                                }
                            }
                        } label: {
                            SettingsValueLabel(value: model.settings.language.title)
                        }
                        .focusGlassButton()
                        .accessibilityIdentifier("language-picker")
                    }
                    SettingsValueRow(symbol: "clock", title: model.settings.language == .chinese ? "默认专注" : "Default focus", detail: model.text.minuteValue(model.settings.defaultDurationMinutes)) {
                        Menu {
                            ForEach(FocusDurationPolicy.options, id: \.self) { minutes in
                                Button(model.text.minuteValue(minutes)) {
                                    model.updateSettings { $0.defaultDurationMinutes = minutes }
                                }
                            }
                        } label: {
                            SettingsValueLabel(value: model.text.minuteValue(model.settings.defaultDurationMinutes))
                        }
                        .focusGlassButton()
                        .accessibilityIdentifier("default-duration-picker")
                    }
                }

                SettingsGroup(title: model.text.focusBehavior) {
                    SettingsValueRow(symbol: "lock", title: model.settings.language == .chinese ? "锁定模式" : "Lock mode", detail: model.text.modeTitle(model.settings.defaultMode)) {
                        Menu {
                            ForEach(FocusMode.allCases) { mode in
                                Button(model.text.modeTitle(mode)) {
                                    model.updateSettings { $0.defaultMode = mode }
                                }
                            }
                        } label: {
                            SettingsValueLabel(value: model.text.modeTitle(model.settings.defaultMode))
                        }
                        .focusGlassButton()
                        .accessibilityIdentifier("default-mode-picker")
                    }
                    SettingsValueRow(symbol: "photo", title: model.settings.language == .chinese ? "背景" : "Background", detail: model.selectedBackgroundTitle) {
                        Button {
                            showBackgroundPicker = true
                        } label: {
                            SettingsValueLabel(value: model.text.backgroundTitle(model.settings.background))
                        }
                        .focusGlassButton()
                        .accessibilityIdentifier("background-picker")
                    }
                    SettingsToggleRow(symbol: "sun.max", title: model.settings.language == .chinese ? "保持屏幕常亮" : "Keep screen awake", isOn: Binding(
                        get: { model.settings.keepScreenAwake },
                        set: { value in model.updateSettings { $0.keepScreenAwake = value } }
                    ))
                }

                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: "info.circle")
                        .foregroundStyle(FocusClockTheme.accent)
                    VStack(alignment: .leading, spacing: 5) {
                        Text(model.text.systemCapabilityTitle)
                            .font(.subheadline.weight(.semibold))
                        Text(model.text.systemCapabilityDetail)
                            .font(.caption)
                            .foregroundStyle(FocusClockTheme.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(18)
                .focusGlassCard(radius: 20)

                SystemProtectionCard(
                    guidedAccessEnabled: model.guidedAccessEnabled,
                    systemFocusEnabled: model.systemFocusEnabled,
                    onOpen: { model.showProtectionGuide = true }
                )

                SettingsGroup(title: model.text.intelligence) {
                    SettingsToggleRow(symbol: "sparkles", title: model.settings.language == .chinese ? "AI 建议" : "AI suggestions", isOn: Binding(
                        get: { model.settings.aiSuggestions },
                        set: { value in model.updateSettings { $0.aiSuggestions = value } }
                    ))
                    Button {
                        showQuoteStudio = true
                    } label: {
                        SettingsRowLabel(symbol: "quote.opening", title: model.settings.language == .chinese ? "名言来源与编辑" : "Quote source & editing")
                        Spacer()
                        Image(systemName: "chevron.right")
                            .foregroundStyle(FocusClockTheme.secondaryText)
                    }
                    .frame(minHeight: 60)
                    .focusGlassButton()
                    .accessibilityIdentifier("quote-studio")
                }

                Button {
                    model.resetSettings()
                } label: {
                    HStack {
                        Image(systemName: "arrow.counterclockwise")
                        Text(model.settings.language == .chinese ? "恢复默认设置" : "Reset preferences")
                        Spacer()
                        Image(systemName: "chevron.right")
                    }
                    .foregroundStyle(FocusClockTheme.secondaryText)
                    .padding(.horizontal, 18)
                    .frame(height: 56)
                }
                .focusGlassButton()
                .accessibilityIdentifier("reset-preferences")
            }
            .frame(maxWidth: 1120, alignment: .leading)
            .padding(.horizontal, 32)
            .padding(.vertical, 10)
        }
        .sheet(isPresented: $showQuoteStudio) {
            QuoteStudioView()
                .environmentObject(model)
                .presentationDetents([.large])
        }
        .sheet(isPresented: $showBackgroundPicker) {
            BackgroundPickerView()
                .environmentObject(model)
                .presentationDetents([.large])
        }
        .sheet(isPresented: Binding(
            get: { model.showProtectionGuide },
            set: { model.showProtectionGuide = $0 }
        )) {
            FocusProtectionGuideView()
                .environmentObject(model)
                .presentationDetents([.large])
        }
        .onAppear {
            model.refreshProtectionStatus()
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            model.refreshProtectionStatus()
        }
    }

}

private struct SystemProtectionCard: View {
    @EnvironmentObject private var model: FocusClockAppModel
    let guidedAccessEnabled: Bool
    let systemFocusEnabled: Bool
    let onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            HStack(spacing: 14) {
                Image(systemName: guidedAccessEnabled ? "checkmark.shield.fill" : "shield.lefthalf.filled")
                    .font(.title2)
                    .foregroundStyle(guidedAccessEnabled ? FocusClockTheme.mint : FocusClockTheme.accent)
                    .frame(width: 30)
                VStack(alignment: .leading, spacing: 4) {
                    Text(model.text.systemProtection)
                        .font(.body.weight(.semibold))
                    Text(statusText)
                        .font(.caption)
                        .foregroundStyle(FocusClockTheme.secondaryText)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .foregroundStyle(FocusClockTheme.secondaryText)
            }
            .padding(18)
        }
        .focusGlassButton()
        .accessibilityIdentifier("system-protection")
    }

    private var statusText: String {
        if guidedAccessEnabled && systemFocusEnabled {
            return model.settings.language == .chinese ? "引导式访问和系统 Focus 均已开启" : "Guided Access and system Focus are on"
        }
        if guidedAccessEnabled {
            return model.settings.language == .chinese ? "引导式访问已开启，通知静默仍需系统 Focus" : "Guided Access is on; system Focus still controls notifications"
        }
        if systemFocusEnabled {
            return model.settings.language == .chinese ? "系统 Focus 已开启，建议再开启引导式访问" : "System Focus is on; Guided Access is recommended"
        }
        return model.settings.language == .chinese ? "点按查看如何防止退出 App 并静默通知" : "Learn how to prevent leaving the app and silence notifications"
    }
}

struct FocusProtectionGuideView: View {
    @EnvironmentObject private var model: FocusClockAppModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    GuideStatusRow(
                        title: model.text.guidedAccess,
                        detail: model.guidedAccessEnabled ? model.text.enabled : model.text.notEnabled,
                        tint: model.guidedAccessEnabled ? FocusClockTheme.mint : FocusClockTheme.coral,
                        symbol: model.guidedAccessEnabled ? "checkmark.circle.fill" : "exclamationmark.triangle.fill"
                    )
                    GuideStatusRow(
                        title: model.text.systemFocus,
                        detail: model.systemFocusEnabled ? model.text.enabled : model.text.notEnabled,
                        tint: model.systemFocusEnabled ? FocusClockTheme.mint : FocusClockTheme.coral,
                        symbol: model.systemFocusEnabled ? "checkmark.circle.fill" : "exclamationmark.triangle.fill"
                    )

                    GuideStep(number: "1", title: model.text.openIPadSettings, detail: model.text.guidedAccessStep)
                    GuideStep(number: "2", title: model.text.turnOnGuidedAccess, detail: model.text.guidedAccessPasscode)
                    GuideStep(number: "3", title: model.text.startGuidedAccess, detail: model.text.guidedAccessShortcut)

                    VStack(alignment: .leading, spacing: 8) {
                        Label(model.text.systemFocus, systemImage: "moon.fill")
                            .font(.headline)
                        Text(model.text.systemFocusGuide)
                            .font(.subheadline)
                            .foregroundStyle(FocusClockTheme.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(20)
                    .focusGlassCard(radius: 22)

                    Button {
#if os(iOS)
                        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
                        UIApplication.shared.open(url)
#endif
                    } label: {
                        Label(model.text.openIPadSettings, systemImage: "gearshape")
                            .frame(maxWidth: .infinity, minHeight: 52)
                    }
                    .focusGlassButton()
                    .accessibilityIdentifier("open-ipad-settings")
                }
                .padding(28)
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("protection-guide")
            }
            .background(FocusClockTheme.pageGradient)
            .navigationTitle(model.text.systemProtection)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(model.text.systemProtectionDone) { dismiss() }
                        .focusGlassButton()
                }
            }
            .onAppear { model.refreshProtectionStatus() }
            .onChange(of: scenePhase) { _, phase in
                guard phase == .active else { return }
                model.refreshProtectionStatus()
            }
        }
    }
}

private struct GuideStatusRow: View {
    let title: String
    let detail: String
    let tint: Color
    let symbol: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbol).foregroundStyle(tint)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.headline)
                Text(detail).font(.subheadline).foregroundStyle(FocusClockTheme.secondaryText)
            }
            Spacer()
        }
        .padding(20)
        .focusGlassCard(radius: 22)
    }
}

private struct GuideStep: View {
    let number: String
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Text(number)
                .font(.headline)
                .frame(width: 32, height: 32)
                .focusGlass(in: Circle(), tint: FocusClockTheme.accent.opacity(0.22))
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.body.weight(.semibold))
                Text(detail).font(.subheadline).foregroundStyle(FocusClockTheme.secondaryText)
            }
        }
        .padding(18)
        .focusGlassCard(radius: 20)
    }
}

private struct SettingsGroup<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(FocusClockTheme.secondaryText)
                .padding(.leading, 10)
            VStack(spacing: 0) {
                content
            }
            .padding(.horizontal, 14)
            .focusGlassCard(radius: 22)
        }
    }
}

private struct SettingsValueRow<Control: View>: View {
    let symbol: String
    let title: String
    let detail: String
    @ViewBuilder let control: Control

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.title3)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body.weight(.medium))
                Text(detail).font(.caption).foregroundStyle(FocusClockTheme.secondaryText)
            }
            Spacer()
            control
        }
        .frame(minHeight: 66)
    }
}

private struct SettingsToggleRow: View {
    let symbol: String
    let title: String
    @Binding var isOn: Bool

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.title3)
                .frame(width: 28)
            Text(title).font(.body.weight(.medium))
            Spacer()
            Toggle("", isOn: $isOn)
                .labelsHidden()
                .tint(FocusClockTheme.accent)
        }
        .frame(minHeight: 66)
    }
}

private struct SettingsRowLabel: View {
    let symbol: String
    let title: String

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.title3)
                .frame(width: 28)
            Text(title).font(.body.weight(.medium))
        }
        .foregroundStyle(.white)
    }
}

private struct SettingsValueLabel: View {
    let value: String

    var body: some View {
        HStack(spacing: 8) {
            Text(value)
                .font(.subheadline)
                .foregroundStyle(FocusClockTheme.secondaryText)
            Image(systemName: "chevron.right")
                .font(.caption.weight(.bold))
                .foregroundStyle(FocusClockTheme.secondaryText)
        }
    }
}
