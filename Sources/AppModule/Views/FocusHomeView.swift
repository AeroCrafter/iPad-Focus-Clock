import SwiftUI
import FocusClockCore

struct FocusHomeView: View {
    @EnvironmentObject private var model: FocusClockAppModel

    var body: some View {
        GeometryReader { proxy in
            let compact = proxy.size.width < 820

            ScrollView(showsIndicators: false) {
                VStack(spacing: compact ? 24 : 30) {
                    MinimalHomeHeader()

                    VStack(spacing: 0) {
                        MinimalFlipClock(
                            totalSeconds: model.selectedDurationTotalSeconds,
                            labels: model.settings.language == .chinese
                                ? ["小时", "分钟", "秒"]
                                : ["HOUR", "MIN", "SEC"],
                            spacing: compact ? 9 : 18,
                            onAdjust: { index, delta in
                                let components: [FocusClockAppModel.DurationComponent] = [.hour, .minute, .second]
                                model.adjustSelectedDuration(components[index], by: delta)
                            }
                        )
                    }
                    .frame(maxWidth: compact ? 760 : 1040)
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("minimal-clock-display")

                    FocusSetupControls()
                        .frame(maxWidth: compact ? 760 : 920)

                    MinimalAISuggestion()
                        .frame(maxWidth: 760)
                }
                .frame(maxWidth: .infinity)
                .frame(minHeight: max(proxy.size.height - 20, compact ? 760 : 650), alignment: .center)
                .padding(.horizontal, compact ? 16 : 34)
                .padding(.vertical, compact ? 20 : 24)
            }
            .scrollDisabled(!compact)
        }
        .sheet(isPresented: Binding(
            get: { model.showProtectionPreflight },
            set: { model.showProtectionPreflight = $0 }
        )) {
            ProtectionPreflightView()
                .environmentObject(model)
                .presentationDetents([.height(440)])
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
}

private struct MinimalHomeHeader: View {
    @EnvironmentObject private var model: FocusClockAppModel

    var body: some View {
        ZStack {
            Text(model.now, format: .dateTime.year().month(.wide).day().weekday(.wide))
                .environment(\.locale, Locale(identifier: model.settings.language == .chinese ? "zh_CN" : "en_US"))
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundStyle(FocusClockTheme.secondaryText)

            HStack {
                HStack(spacing: 8) {
                    Circle()
                        .fill(Color.white.opacity(0.82))
                        .frame(width: 5, height: 5)
                    Text(model.text.focus.uppercased())
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .tracking(2.1)
                }
                .foregroundStyle(Color.white.opacity(0.82))

                Spacer()

                Text(model.selectedBackgroundTitle.uppercased())
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .tracking(1.4)
                    .foregroundStyle(FocusClockTheme.faintText)
            }
        }
        .frame(maxWidth: 1040)
    }
}

private struct FocusSetupControls: View {
    @EnvironmentObject private var model: FocusClockAppModel

    var body: some View {
        VStack(spacing: 16) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 22) {
                    DurationPicker()
                    Divider()
                        .frame(height: 38)
                        .overlay(FocusClockTheme.hairline)
                    LockModePicker()
                }

                VStack(spacing: 12) {
                    DurationPicker()
                    LockModePicker()
                }
            }

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 18) {
                    sessionSummary
                    Spacer(minLength: 12)
                    startButton
                }

                VStack(spacing: 13) {
                    sessionSummary
                        .frame(maxWidth: .infinity, alignment: .leading)
                    startButton
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .background(Color.white.opacity(0.025), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(FocusClockTheme.hairline, lineWidth: 0.8)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("minimal-control-strip")
    }

    private var sessionSummary: some View {
        HStack(spacing: 8) {
            Image(systemName: "circle.lefthalf.filled")
            Text("\(durationText) · \(model.selectedBackgroundTitle)")
                .accessibilityIdentifier("selected-duration")
        }
        .font(.footnote.weight(.medium))
        .foregroundStyle(FocusClockTheme.secondaryText)
        .accessibilityElement(children: .combine)
    }

    private var durationText: String {
        let seconds = model.selectedDurationTotalSeconds
        if seconds.isMultiple(of: 60), seconds < 3_600 {
            return model.text.minuteValue(seconds / 60)
        }
        return String(
            format: "%02d:%02d:%02d",
            seconds / 3_600,
            (seconds % 3_600) / 60,
            seconds % 60
        )
    }

    private var startButton: some View {
        Button {
            model.startFocus()
        } label: {
            HStack(spacing: 28) {
                Text(model.text.startFocus)
                Image(systemName: "arrow.right")
            }
            .font(.headline)
            .foregroundStyle(.black)
            .padding(.horizontal, 24)
            .frame(minWidth: 210, minHeight: 52)
            .background(Color.white.opacity(0.94), in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("start-focus")
    }
}

private struct DurationPicker: View {
    @EnvironmentObject private var model: FocusClockAppModel

    private let presets = [25, 50, 90]

    var body: some View {
        HStack(spacing: 3) {
            ForEach(presets, id: \.self) { duration in
                durationButton(duration)
            }

            Menu {
                ForEach(FocusDurationPolicy.options, id: \.self) { duration in
                    Button(model.text.minuteValue(duration)) {
                        model.selectDuration(minutes: duration)
                    }
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "slider.horizontal.3")
                    if presets.contains(model.selectedDurationMinutes) == false {
                        Text("\(model.selectedDurationMinutes)")
                            .monospacedDigit()
                    }
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(presets.contains(model.selectedDurationMinutes) ? FocusClockTheme.secondaryText : .white)
                .padding(.horizontal, 13)
                .frame(minHeight: 38)
                .background(
                    presets.contains(model.selectedDurationMinutes) ? Color.clear : Color.white.opacity(0.10),
                    in: Capsule()
                )
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("custom-duration")
        }
        .padding(4)
        .background(Color.white.opacity(0.035), in: Capsule())
        .overlay {
            Capsule().stroke(FocusClockTheme.hairline, lineWidth: 0.8)
        }
    }

    private func durationButton(_ duration: Int) -> some View {
        Button {
            model.selectDuration(minutes: duration)
        } label: {
            Text("\(duration)")
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(model.selectedDurationMinutes == duration ? .black : FocusClockTheme.secondaryText)
                .padding(.horizontal, 14)
                .frame(minHeight: 38)
                .background(
                    model.selectedDurationMinutes == duration ? Color.white.opacity(0.92) : Color.clear,
                    in: Capsule()
                )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("duration-\(duration)")
        .accessibilityLabel(model.text.minuteValue(duration))
    }
}

private struct LockModePicker: View {
    @EnvironmentObject private var model: FocusClockAppModel

    var body: some View {
        HStack(spacing: 3) {
            LockModeButton(mode: .fullLock)
            LockModeButton(mode: .quietMode)
        }
        .padding(4)
        .background(Color.white.opacity(0.035), in: Capsule())
        .overlay {
            Capsule().stroke(FocusClockTheme.hairline, lineWidth: 0.8)
        }
    }
}

private struct LockModeButton: View {
    @EnvironmentObject private var model: FocusClockAppModel
    let mode: FocusMode

    private var isSelected: Bool { model.selectedMode == mode }

    var body: some View {
        Button {
            model.updateSettings { $0.defaultMode = mode }
        } label: {
            HStack(spacing: 7) {
                Image(systemName: mode == .fullLock ? "lock.fill" : "moon.fill")
                Text(mode == .fullLock ? model.text.fullLock : model.text.quietMode)
                    .lineLimit(1)
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(isSelected ? .black : FocusClockTheme.secondaryText)
            .padding(.horizontal, 13)
            .frame(minHeight: 38)
            .background(isSelected ? Color.white.opacity(0.92) : Color.clear, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("mode-\(mode.rawValue)")
        .accessibilityValue(isSelected ? "selected" : "not selected")
    }
}

private struct MinimalAISuggestion: View {
    @EnvironmentObject private var model: FocusClockAppModel

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "sparkles")
                .font(.caption.weight(.semibold))

            Text(model.settings.aiSuggestions ? model.aiSuggestionText : model.text.aiDisabled)
                .font(.footnote)
                .lineLimit(2)
                .accessibilityIdentifier("ai-suggestion-text")

            if model.settings.aiSuggestions {
                Button {
                    Task { await model.generateAISuggestion() }
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .frame(width: 34, height: 34)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(model.text.aiRefresh)
            }
        }
        .foregroundStyle(FocusClockTheme.faintText)
        .padding(.horizontal, 4)
    }
}

private struct ProtectionPreflightView: View {
    @EnvironmentObject private var model: FocusClockAppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top) {
                Label(model.text.protectionPreflightTitle, systemImage: "shield.lefthalf.filled")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(.white)
                Spacer()
                Button {
                    model.showProtectionPreflight = false
                } label: {
                    Image(systemName: "xmark")
                        .font(.subheadline.weight(.bold))
                        .frame(width: 36, height: 36)
                }
                .buttonStyle(.plain)
                .focusGlass(in: Circle(), interactive: true)
                .accessibilityLabel(model.text.cancel)
            }

            Text(model.text.protectionPreflightDetail)
                .font(.body)
                .foregroundStyle(FocusClockTheme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)

            Button {
                model.startProtectedFocus()
            } label: {
                HStack {
                    Image(systemName: "lock.shield.fill")
                    Text(model.settings.language == .chinese ? "开始并请求完全锁定" : "Start & request Full Lock")
                    Spacer()
                    Image(systemName: "arrow.right")
                }
                .font(.headline)
                .foregroundStyle(.black)
                .padding(.horizontal, 20)
                .frame(maxWidth: .infinity, minHeight: 54)
                .background(Color.white.opacity(0.94), in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("start-protected-focus")

            Button {
                model.openProtectionGuide()
            } label: {
                Label(model.text.openProtectionGuide, systemImage: "gearshape")
                    .frame(maxWidth: .infinity, minHeight: 48)
            }
            .focusGlassButton()
            .accessibilityIdentifier("open-protection-guide")

            Button {
                model.continueInAppFocus()
            } label: {
                Text(model.text.continueInApp)
                    .frame(maxWidth: .infinity, minHeight: 46)
            }
            .focusGlassButton()
            .accessibilityIdentifier("continue-in-app")
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(FocusClockTheme.pageGradient)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("protection-preflight")
    }
}

struct PageHeader: View {
    let eyebrow: String
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(eyebrow)
                .font(.caption2.weight(.semibold))
                .tracking(2.4)
                .foregroundStyle(FocusClockTheme.faintText)
            Text(title)
                .font(.system(size: 40, weight: .semibold, design: .rounded))
            Text(subtitle)
                .font(.body)
                .foregroundStyle(FocusClockTheme.secondaryText)
        }
    }
}
