import SwiftUI
import FocusClockCore

struct SettingsView: View {
    @EnvironmentObject private var model: FocusClockAppModel
    @State private var showQuoteStudio = false
    @State private var showBackgroundPicker = false

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 22) {
                PageHeader(
                    eyebrow: "PREFERENCES",
                    title: model.text.settings,
                    subtitle: model.settings.language == .chinese ? "让专注变成适合你的样子。" : "Make focus feel like yours."
                )

                SettingsGroup(title: model.settings.language == .chinese ? "偏好" : "Preferences") {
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
                    }
                    SettingsValueRow(symbol: "clock", title: model.settings.language == .chinese ? "默认专注" : "Default focus", detail: "\(model.settings.defaultDurationMinutes) min") {
                        Menu {
                            ForEach([25, 50, 90], id: \.self) { minutes in
                                Button("\(minutes) min") {
                                    model.updateSettings { $0.defaultDurationMinutes = minutes }
                                }
                            }
                        } label: {
                            SettingsValueLabel(value: "\(model.settings.defaultDurationMinutes) min")
                        }
                    }
                }

                SettingsGroup(title: model.settings.language == .chinese ? "专注行为" : "Focus behavior") {
                    SettingsValueRow(symbol: "lock", title: model.settings.language == .chinese ? "锁定模式" : "Lock mode", detail: model.selectedMode.title) {
                        Menu {
                            ForEach(FocusMode.allCases) { mode in
                                Button(mode.title) {
                                    model.updateSettings { $0.defaultMode = mode }
                                }
                            }
                        } label: {
                            SettingsValueLabel(value: model.settings.defaultMode.title)
                        }
                    }
                    SettingsValueRow(symbol: "photo", title: model.settings.language == .chinese ? "背景" : "Background", detail: model.settings.background.title) {
                        Button {
                            showBackgroundPicker = true
                        } label: {
                            SettingsValueLabel(value: model.settings.background.title)
                        }
                        .focusGlassButton()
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

                SettingsGroup(title: model.settings.language == .chinese ? "智能能力" : "Intelligence") {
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
