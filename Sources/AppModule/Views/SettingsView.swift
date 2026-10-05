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
                            SettingsValueLabel(value: model.selectedBackgroundTitle)
                        }
                        .focusGlassButton()
                        .accessibilityIdentifier("background-picker")
                    }
                    SettingsToggleRow(symbol: "sun.max", title: model.settings.language == .chinese ? "保持屏幕常亮" : "Keep screen awake", isOn: Binding(
                        get: { model.settings.keepScreenAwake },
                        set: { value in model.updateSettings { $0.keepScreenAwake = value } }
                    ))
                    SettingsToggleRow(
                        symbol: "bell.and.waves.left.and.right",
                        title: model.settings.language == .chinese ? "结束提示音" : "Completion sound",
                        identifier: "completion-sound-toggle",
                        isOn: Binding(
                            get: { model.settings.completionSoundEnabled },
                            set: { value in model.updateSettings { $0.completionSoundEnabled = value } }
                        )
                    )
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
            VStack(alignment: .leading, spacing: 15) {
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
                            .multilineTextAlignment(.leading)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .foregroundStyle(FocusClockTheme.secondaryText)
                }

                HStack(spacing: 10) {
                    ProtectionStatusPill(
                        title: model.text.guidedAccess,
                        enabled: guidedAccessEnabled
                    )
                    ProtectionStatusPill(
                        title: model.text.systemFocus,
                        enabled: systemFocusEnabled
                    )
                }
            }
            .padding(18)
        }
        .buttonStyle(.plain)
        .focusGlassCard(radius: 22, interactive: true)
        .accessibilityIdentifier("system-protection")
    }

    private var statusText: String {
        if guidedAccessEnabled && systemFocusEnabled {
            return model.settings.language == .chinese ? "退出限制和通知静默均已生效" : "Exit protection and notification silence are active"
        }
        if guidedAccessEnabled {
            return model.settings.language == .chinese ? "退出限制已生效；通知由系统 Focus 控制" : "Exit protection is active; System Focus controls notifications"
        }
        if systemFocusEnabled {
            return model.settings.language == .chinese ? "通知已静默；启动 Full Lock 时将请求退出限制" : "Notifications are silenced; Full Lock will request exit protection"
        }
        return model.settings.language == .chinese ? "启动 Full Lock 时将请求系统保护" : "Full Lock will request system protection when it starts"
    }
}

private struct ProtectionStatusPill: View {
    @EnvironmentObject private var model: FocusClockAppModel
    let title: String
    let enabled: Bool

    var body: some View {
        HStack(spacing: 7) {
            Circle()
                .fill(enabled ? FocusClockTheme.mint : Color.white.opacity(0.28))
                .frame(width: 6, height: 6)
            Text(title)
                .lineLimit(1)
            Text(enabled ? enabledText : inactiveText)
                .foregroundStyle(enabled ? FocusClockTheme.mint : FocusClockTheme.secondaryText)
                .lineLimit(1)
        }
        .font(.caption.weight(.medium))
        .padding(.horizontal, 11)
        .frame(minHeight: 32)
        .background(Color.white.opacity(0.035), in: Capsule())
        .overlay {
            Capsule().stroke(Color.white.opacity(enabled ? 0.13 : 0.07), lineWidth: 0.8)
        }
    }

    private var enabledText: String {
        model.settings.language == .chinese ? "已开启" : "On"
    }

    private var inactiveText: String {
        model.settings.language == .chinese ? "未检测" : "Not detected"
    }
}

struct FocusProtectionGuideView: View {
    @EnvironmentObject private var model: FocusClockAppModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @State private var copiedPath = false

    var body: some View {
        ZStack {
            FocusPageBackground()

            VStack(spacing: 0) {
                guideHeader

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 14) {
                        Text(guideSummary)
                            .font(.subheadline)
                            .foregroundStyle(FocusClockTheme.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)

                        VStack(alignment: .leading, spacing: 0) {
                            sectionLabel(statusSectionTitle, symbol: "waveform.path.ecg")

                            Divider()
                                .overlay(FocusClockTheme.hairline)

                            CompactProtectionStatusRow(
                                title: model.text.guidedAccess,
                                detail: guidedAccessPurpose,
                                status: model.guidedAccessEnabled ? activeText : setupRequiredText,
                                tint: model.guidedAccessEnabled ? FocusClockTheme.mint : FocusClockTheme.coral,
                                symbol: model.guidedAccessEnabled ? "checkmark.shield.fill" : "shield"
                            )
                            .accessibilityIdentifier("protection-status-guided-access")

                            Divider()
                                .padding(.leading, 54)
                                .overlay(FocusClockTheme.hairline)

                            CompactProtectionStatusRow(
                                title: model.text.systemFocus,
                                detail: systemFocusPurpose,
                                status: model.systemFocusEnabled ? activeText : notDetectedText,
                                tint: model.systemFocusEnabled ? FocusClockTheme.mint : FocusClockTheme.accent,
                                symbol: model.systemFocusEnabled ? "moon.fill" : "moon"
                            )
                            .accessibilityIdentifier("protection-status-system-focus")
                        }
                        .focusGlassCard(radius: 22)
                        .accessibilityElement(children: .contain)
                        .accessibilityIdentifier("protection-status-summary")

                        VStack(alignment: .leading, spacing: 0) {
                            sectionLabel(setupSectionTitle, symbol: "slider.horizontal.3")

                            Divider()
                                .overlay(FocusClockTheme.hairline)

                            CompactGuideStep(number: "1", title: openSettingsTitle, detail: model.text.guidedAccessStep)
                            CompactGuideStep(number: "2", title: enableProtectionTitle, detail: enableProtectionDetail)
                            CompactGuideStep(number: "3", title: startFullLockTitle, detail: startFullLockDetail)
                        }
                        .focusGlassCard(radius: 22)
                        .accessibilityElement(children: .contain)
                        .accessibilityIdentifier("protection-setup-steps")

                        HStack(spacing: 12) {
                            Button {
#if os(iOS)
                                UIPasteboard.general.string = settingsPath
#endif
                                copiedPath = true
                            } label: {
                                Label(
                                    copiedPath ? copiedText : copyPathText,
                                    systemImage: copiedPath ? "checkmark" : "doc.on.doc"
                                )
                                .font(.headline)
                                .frame(maxWidth: .infinity, minHeight: 54)
                            }
                            .buttonStyle(.plain)
                            .focusGlass(in: Capsule(), interactive: true, tint: FocusClockTheme.accent.opacity(0.16))
                            .accessibilityIdentifier("copy-guided-access-path")

                            Button {
                                model.refreshProtectionStatus()
                            } label: {
                                Image(systemName: "arrow.clockwise")
                                    .font(.headline)
                                    .frame(width: 54, height: 54)
                            }
                            .buttonStyle(.plain)
                            .focusGlass(in: Circle(), interactive: true)
                            .accessibilityLabel(refreshText)
                            .accessibilityIdentifier("refresh-protection-status")
                        }

                        HStack(alignment: .top, spacing: 9) {
                            Image(systemName: "hand.raised.fill")
                                .foregroundStyle(FocusClockTheme.accent)
                            Text(systemControlDetail)
                                .accessibilityIdentifier("protection-system-note")
                        }
                        .font(.caption)
                        .foregroundStyle(FocusClockTheme.secondaryText)
                        .padding(.horizontal, 4)
                        .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.horizontal, 24)
                    .padding(.bottom, 24)
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("protection-guide")
                }
            }
            .frame(maxWidth: 760)
        }
        .onAppear { model.refreshProtectionStatus() }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            model.refreshProtectionStatus()
        }
    }

    private var guideHeader: some View {
        ZStack {
            Text(model.text.systemProtection)
                .font(.system(size: 26, weight: .semibold, design: .rounded))

            HStack {
                FocusDismissButton(title: model.text.systemProtectionDone) {
                    dismiss()
                }
                Spacer()
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 20)
        .padding(.bottom, 16)
    }

    private func sectionLabel(_ title: String, symbol: String) -> some View {
        Label(title.uppercased(), systemImage: symbol)
            .font(.caption2.weight(.semibold))
            .tracking(1.6)
            .foregroundStyle(FocusClockTheme.secondaryText)
            .padding(.horizontal, 18)
            .frame(height: 42)
    }

    private var settingsPath: String {
        model.settings.language == .chinese
            ? "设置 > 辅助功能 > 引导式访问"
            : "Settings > Accessibility > Guided Access"
    }

    private var guideSummary: String {
        model.settings.language == .chinese
            ? "Full Lock 使用引导式访问防止误退出；系统 Focus 负责静默通知。"
            : "Full Lock uses Guided Access to prevent accidental exits. System Focus handles notification silence."
    }

    private var activeText: String { model.settings.language == .chinese ? "已生效" : "Active" }
    private var notDetectedText: String { model.settings.language == .chinese ? "当前未检测到" : "Not detected" }
    private var setupRequiredText: String { model.settings.language == .chinese ? "需要设置" : "Setup required" }
    private var copyPathText: String { model.settings.language == .chinese ? "复制设置路径" : "Copy Settings path" }
    private var copiedText: String { model.settings.language == .chinese ? "已复制" : "Copied" }
    private var refreshText: String { model.settings.language == .chinese ? "刷新状态" : "Refresh status" }
    private var statusSectionTitle: String { model.settings.language == .chinese ? "当前状态" : "Current status" }
    private var setupSectionTitle: String { model.settings.language == .chinese ? "一次设置" : "One-time setup" }
    private var guidedAccessPurpose: String { model.settings.language == .chinese ? "防止离开 FocusClock" : "Prevents leaving FocusClock" }
    private var systemFocusPurpose: String { model.settings.language == .chinese ? "静默来电与通知" : "Silences calls and notifications" }
    private var openSettingsTitle: String { model.settings.language == .chinese ? "前往辅助功能" : "Open Accessibility" }
    private var enableProtectionTitle: String { model.settings.language == .chinese ? "开启引导式访问" : "Enable Guided Access" }
    private var enableProtectionDetail: String {
        model.settings.language == .chinese
            ? "开启功能，并设置 Face ID 或密码。"
            : "Turn it on and configure Face ID or a passcode."
    }
    private var startFullLockTitle: String { model.settings.language == .chinese ? "开始 Full Lock" : "Start Full Lock" }
    private var startFullLockDetail: String {
        model.settings.language == .chinese
            ? "返回 App；开始专注时会自动请求保护。"
            : "Return to the app; protection is requested when focus starts."
    }
    private var systemControlDetail: String {
        model.settings.language == .chinese
            ? "引导式访问由 App 请求；系统 Focus 仍需你手动开启。返回后可点刷新检查状态。"
            : "The app requests Guided Access; System Focus stays under your control. Refresh after returning to check the status."
    }
}

private struct CompactProtectionStatusRow: View {
    let title: String
    let detail: String
    let status: String
    let tint: Color
    let symbol: String

    var body: some View {
        HStack(spacing: 13) {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 32, height: 32)
                .background(tint.opacity(0.10), in: Circle())
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.body.weight(.semibold))
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(FocusClockTheme.secondaryText)
            }
            Spacer()
            Text(status)
                .font(.caption.weight(.semibold))
                .foregroundStyle(tint)
                .padding(.horizontal, 10)
                .frame(minHeight: 28)
                .background(tint.opacity(0.10), in: Capsule())
        }
        .padding(.horizontal, 18)
        .frame(minHeight: 66)
    }
}

private struct CompactGuideStep: View {
    let number: String
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .center, spacing: 13) {
            Text(number)
                .font(.caption.weight(.bold))
                .foregroundStyle(Color.white.opacity(0.78))
                .frame(width: 28, height: 28)
                .background(Color.white.opacity(0.08), in: Circle())
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(FocusClockTheme.secondaryText)
                    .lineLimit(2)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 18)
        .frame(minHeight: 58)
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
    let identifier: String?
    @Binding var isOn: Bool

    init(symbol: String, title: String, identifier: String? = nil, isOn: Binding<Bool>) {
        self.symbol = symbol
        self.title = title
        self.identifier = identifier
        _isOn = isOn
    }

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
                .accessibilityIdentifier(identifier ?? "settings-toggle-\(symbol)")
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
