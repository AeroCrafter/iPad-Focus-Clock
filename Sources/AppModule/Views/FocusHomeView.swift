import SwiftUI
import FocusClockCore

struct FocusHomeView: View {
    @EnvironmentObject private var model: FocusClockAppModel

    var body: some View {
        GeometryReader { proxy in
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 28) {
                    PageHeader(
                        eyebrow: model.text.focus.uppercased(),
                        title: model.text.focus,
                        subtitle: model.settings.language == .chinese ? "给真正重要的事留出空间。" : "Time for what matters."
                    )

                    FocusHeroCard()
                    setupCards(compact: proxy.size.width < 900)
                }
                .frame(maxWidth: 1120, alignment: .leading)
                .padding(.horizontal, proxy.size.width < 900 ? 16 : 32)
                .padding(.vertical, 14)
            }
        }
        .sheet(isPresented: Binding(
            get: { model.showProtectionPreflight },
            set: { model.showProtectionPreflight = $0 }
        )) {
            ProtectionPreflightView()
                .environmentObject(model)
                .presentationDetents([.height(360)])
        }
        .sheet(isPresented: Binding(
            get: { model.showProtectionGuide },
            set: { model.showProtectionGuide = $0 }
        )) {
            FocusProtectionGuideView()
                .environmentObject(model)
                .presentationDetents([.large])
        }
    }

    @ViewBuilder
    private func setupCards(compact: Bool) -> some View {
        if compact {
            VStack(alignment: .leading, spacing: 18) {
                FocusSetupCard()
                AISuggestionCard()
            }
        } else {
            HStack(alignment: .top, spacing: 22) {
                FocusSetupCard()
                    .frame(maxWidth: 680)
                AISuggestionCard()
                    .frame(maxWidth: 330)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

private struct FocusHeroCard: View {
    @EnvironmentObject private var model: FocusClockAppModel

    private var headline: String {
        model.settings.language == .chinese ? "先从一件事开始。" : "Make room for one clear thing."
    }

    private var detail: String {
        model.settings.language == .chinese
            ? "把接下来的时间交给你正在做的事。"
            : "Give the next block to the thing in front of you."
    }

    var body: some View {
        HStack(alignment: .center, spacing: 24) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Circle()
                        .fill(FocusClockTheme.warm)
                        .frame(width: 7, height: 7)
                    Text(model.settings.language == .chinese ? "今日意图" : "TODAY'S INTENTION")
                        .font(.caption.weight(.bold))
                        .tracking(2.1)
                        .foregroundStyle(FocusClockTheme.warm)
                }

                Text(headline)
                    .font(.system(size: 29, weight: .semibold, design: .rounded))
                    .fixedSize(horizontal: false, vertical: true)

                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(FocusClockTheme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 18)

            VStack(alignment: .trailing, spacing: 7) {
                Text(model.text.minuteValue(model.selectedDurationMinutes))
                    .font(.system(size: 42, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.white)
                Text(model.settings.language == .chinese ? "准备开始" : "READY WHEN YOU ARE")
                    .font(.caption.weight(.semibold))
                    .tracking(1.2)
                    .foregroundStyle(FocusClockTheme.secondaryText)
            }
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 26)
        .frame(maxWidth: .infinity, minHeight: 206, alignment: .leading)
        .background {
            ZStack {
                RoundedRectangle(cornerRadius: 31, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                FocusClockTheme.accentSoft.opacity(0.42),
                                FocusClockTheme.surface.opacity(0.88),
                                FocusClockTheme.background.opacity(0.96)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )

                Circle()
                    .stroke(Color.white.opacity(0.16), lineWidth: 1)
                    .frame(width: 255, height: 255)
                    .offset(x: 235, y: -82)

                Circle()
                    .stroke(FocusClockTheme.accent.opacity(0.26), lineWidth: 1)
                    .frame(width: 165, height: 165)
                    .offset(x: 276, y: -36)

                LinearGradient(
                    colors: [.clear, FocusClockTheme.accent.opacity(0.14)],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .blendMode(.screen)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 31, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 31, style: .continuous)
                .stroke(Color.white.opacity(0.14), lineWidth: 0.8)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("focus-hero")
    }
}

private struct ProtectionPreflightView: View {
    @EnvironmentObject private var model: FocusClockAppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Label(model.text.protectionPreflightTitle, systemImage: "shield.lefthalf.filled")
                .font(.title2.weight(.semibold))
                .foregroundStyle(FocusClockTheme.accent)

            Text(model.text.protectionPreflightDetail)
                .font(.body)
                .foregroundStyle(FocusClockTheme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)

            Button {
                model.openProtectionGuide()
            } label: {
                Label(model.text.openProtectionGuide, systemImage: "gearshape")
                    .frame(maxWidth: .infinity, minHeight: 50)
            }
            .focusGlassButton(prominent: true)
            .tint(FocusClockTheme.accent)
            .accessibilityIdentifier("open-protection-guide")

            Button {
                model.continueInAppFocus()
            } label: {
                Text(model.text.continueInApp)
                    .frame(maxWidth: .infinity, minHeight: 46)
            }
            .focusGlassButton()
            .accessibilityIdentifier("continue-in-app")

            Button(model.text.cancel) {
                model.showProtectionPreflight = false
            }
            .frame(maxWidth: .infinity, minHeight: 36)
            .focusGlassButton()
            .foregroundStyle(FocusClockTheme.secondaryText)
            .accessibilityIdentifier("cancel-protection-preflight")
        }
        .padding(26)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(FocusClockTheme.pageGradient)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("protection-preflight")
    }
}

private struct FocusSetupCard: View {
    @EnvironmentObject private var model: FocusClockAppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            Text(model.text.chooseTime)
                .font(.title3.weight(.semibold))

            DurationPicker()

            VStack(alignment: .leading, spacing: 12) {
                Text(model.settings.language == .chinese ? "锁定模式" : "Lock mode")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(FocusClockTheme.secondaryText)

                HStack(spacing: 12) {
                    LockModeButton(mode: .fullLock)
                    LockModeButton(mode: .quietMode)
                }
            }

            Button {
                model.startFocus()
            } label: {
                HStack {
                    Text(model.text.startFocus)
                    Spacer()
                    Image(systemName: "arrow.right")
                }
                .font(.title3.weight(.semibold))
                .padding(.horizontal, 22)
                .frame(height: 62)
            }
            .focusGlassButton(prominent: true)
            .tint(FocusClockTheme.accent)
            .accessibilityIdentifier("start-focus")

            HStack(spacing: 8) {
                Image(systemName: "photo.on.rectangle.angled")
                Text("\(model.text.minuteValue(model.selectedDurationMinutes)) · \(model.selectedBackgroundTitle)")
            }
            .font(.footnote)
            .foregroundStyle(FocusClockTheme.faintText)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("selected-duration")
        }
        .padding(28)
        .focusGlassCard(radius: 30)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("focus-setup-surface")
    }
}

private struct DurationPicker: View {
    @EnvironmentObject private var model: FocusClockAppModel

    var body: some View {
        HStack(spacing: 8) {
            ForEach([25, 50, 90], id: \.self) { duration in
                Button {
                    model.updateSettings { $0.defaultDurationMinutes = duration }
                } label: {
                    VStack(spacing: 3) {
                        Text("\(duration)")
                            .font(.system(size: 24, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(
                                model.selectedDurationMinutes == duration
                                    ? FocusClockTheme.accent
                                    : Color.white.opacity(0.82)
                            )
                        Text(model.text.minuteShort)
                            .font(.caption)
                            .foregroundStyle(FocusClockTheme.secondaryText)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 68)
                }
                .focusGlassButton()
                .tint(model.selectedDurationMinutes == duration ? FocusClockTheme.accent : .clear)
                .accessibilityIdentifier("duration-\(duration)")
                .accessibilityLabel(model.text.minuteValue(duration))
            }
        }
        .padding(6)
        .focusGlassCard(radius: 20)

        Menu {
            ForEach(FocusDurationPolicy.options, id: \.self) { duration in
                Button(model.text.minuteValue(duration)) {
                    model.updateSettings { $0.defaultDurationMinutes = duration }
                }
            }
        } label: {
            Label(model.text.customDuration, systemImage: "slider.horizontal.3")
                .frame(maxWidth: .infinity, minHeight: 42)
        }
        .focusGlassButton()
        .accessibilityIdentifier("custom-duration")
    }
}

private struct LockModeButton: View {
    @EnvironmentObject private var model: FocusClockAppModel
    let mode: FocusMode

    var isSelected: Bool { model.selectedMode == mode }

    var body: some View {
        Button {
            model.updateSettings { $0.defaultMode = mode }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: mode == .fullLock ? "lock.fill" : "moon.fill")
                    .font(.title3)
                VStack(alignment: .leading, spacing: 3) {
                    Text(mode == .fullLock ? model.text.fullLock : model.text.quietMode)
                        .font(.subheadline.weight(.semibold))
                    Text(mode == .fullLock
                         ? model.text.inAppLock
                         : (model.settings.language == .chinese ? "保持安静" : "Keep it quiet"))
                        .font(.caption)
                        .foregroundStyle(FocusClockTheme.secondaryText)
                }
                Spacer(minLength: 0)
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(isSelected ? FocusClockTheme.accent : FocusClockTheme.secondaryText)
            }
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: 68)
            .multilineTextAlignment(.leading)
        }
        .focusGlassButton()
        .tint(isSelected ? FocusClockTheme.accent.opacity(0.72) : .clear)
        .accessibilityIdentifier("mode-\(mode.rawValue)")
        .accessibilityValue(isSelected ? "selected" : "not selected")
    }
}

private struct AISuggestionCard: View {
    @EnvironmentObject private var model: FocusClockAppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 11) {
                ZStack {
                    Circle()
                        .fill(FocusClockTheme.accent.opacity(0.16))
                    Image(systemName: "sparkles")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(FocusClockTheme.accent)
                }
                .frame(width: 34, height: 34)

                VStack(alignment: .leading, spacing: 2) {
                    Text(model.settings.language == .chinese ? "AI 建议" : "AI suggestion")
                        .font(.headline)
                    Text(model.settings.language == .chinese ? "为下一次专注做一点准备" : "A small nudge for your next block")
                        .font(.caption)
                        .foregroundStyle(FocusClockTheme.secondaryText)
                }
            }

            Text(model.text.durationSuggestion(model.selectedDurationMinutes))
                .font(.title3.weight(.medium))
                .fixedSize(horizontal: false, vertical: true)

            if model.settings.aiSuggestions {
                Text(model.aiSuggestionText)
                    .font(.subheadline)
                    .foregroundStyle(FocusClockTheme.secondaryText)
                    .accessibilityIdentifier("ai-suggestion-text")

                Button {
                    Task { await model.generateAISuggestion() }
                } label: {
                    HStack {
                        Image(systemName: model.aiIsGenerating ? "progress.indicator" : "sparkles")
                        Text(model.aiIsGenerating ? model.text.aiGenerating : model.text.aiRefresh)
                        Spacer()
                        Image(systemName: "arrow.clockwise")
                    }
                    .font(.subheadline.weight(.medium))
                    .padding(.horizontal, 16)
                    .frame(height: 44)
                }
                .focusGlassButton()

                Text(model.text.aiAvailability(model.aiAvailability))
                    .font(.caption)
                    .foregroundStyle(FocusClockTheme.faintText)
            } else {
                Text(model.text.aiDisabled)
                    .font(.subheadline)
                    .foregroundStyle(FocusClockTheme.secondaryText)
            }

            Divider().overlay(Color.white.opacity(0.12))

            Button {
                model.page = .settings
            } label: {
                HStack {
                    Text(model.text.whySuggestion)
                    Spacer()
                    Image(systemName: "chevron.right")
                }
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.white)
                .padding(.horizontal, 16)
                .frame(height: 48)
            }
            .focusGlassButton()
        }
        .padding(24)
        .frame(maxWidth: .infinity, minHeight: 252, alignment: .topLeading)
        .focusGlassCard(radius: 28)
        .accessibilityIdentifier("ai-suggestion-surface")
    }
}

struct PageHeader: View {
    let eyebrow: String
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(eyebrow)
                .font(.caption.weight(.bold))
                .tracking(2.8)
                .foregroundStyle(FocusClockTheme.accent)
            Text(title)
                .font(.system(size: 44, weight: .bold, design: .rounded))
            Text(subtitle)
                .font(.title3)
                .foregroundStyle(FocusClockTheme.secondaryText)
        }
    }
}
