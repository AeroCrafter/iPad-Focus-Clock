import SwiftUI
import FocusClockCore

struct FocusSessionView: View {
    @EnvironmentObject private var model: FocusClockAppModel

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                FocusBackgroundView(
                    background: model.activeBackground,
                    imageData: model.activeBackgroundData,
                    motionEnabled: model.settings.motionEnabled,
                    livePhoto: model.activeLivePhoto,
                    dimmed: model.showEndConfirmation
                )

                Color.black
                    .opacity(model.activeBackgroundData == nil && model.activeLivePhoto == nil ? 0.58 : 0.30)
                    .ignoresSafeArea()

                VStack(spacing: 0) {
                    sessionHeader

                    if FocusProtectionPolicy.needsUserAction(
                        for: model.activeMode,
                        state: model.activeProtectionState
                    ) {
                        protectionWarning
                    }

                    Spacer(minLength: 20)

                    sessionTiming
                        .padding(.bottom, 20)

                    VStack(spacing: proxy.size.width < 900 ? 18 : 26) {
                        MinimalFlipClock(
                            totalSeconds: model.remainingSeconds,
                            labels: model.settings.language == .chinese
                                ? ["小时", "分钟", "秒"]
                                : ["HOUR", "MIN", "SEC"],
                            spacing: proxy.size.width < 900 ? 9 : 20
                        )
                        .frame(maxWidth: min(proxy.size.width - 80, 1120))

                        if let quote = model.activeQuote, quote.isEmpty == false {
                            Text(quote)
                                .font(.system(size: 16, weight: .medium, design: .rounded))
                                .foregroundStyle(Color.white.opacity(0.62))
                                .multilineTextAlignment(.center)
                                .lineLimit(2)
                                .frame(maxWidth: 760)
                        }

                        Text(model.text.stayPresent.uppercased())
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                            .tracking(2.8)
                            .foregroundStyle(FocusClockTheme.faintText)
                    }

                    Spacer(minLength: 18)

                    Text(model.settings.language == .chinese ? "点击 × 结束专注" : "TAP × TO END FOCUS")
                        .font(.system(size: 9, weight: .medium, design: .rounded))
                        .tracking(1.8)
                        .foregroundStyle(FocusClockTheme.faintText)
                }
                .padding(.horizontal, 34)
                .padding(.vertical, 24)
                .disabled(model.showEndConfirmation)

                if model.showEndConfirmation {
                    Rectangle()
                        .fill(Color.black.opacity(0.44))
                        .ignoresSafeArea()
                        .contentShape(Rectangle())
                        .accessibilityHidden(true)
                        .transition(.opacity)

                    EndFocusDialog()
                        .transition(.opacity.combined(with: .scale(scale: 0.96)))
                }
            }
        }
        .animation(.easeInOut(duration: 0.2), value: model.showEndConfirmation)
    }

    private var sessionHeader: some View {
        HStack {
            Button {
                model.requestEndFocus()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .semibold))
                    .frame(width: 44, height: 44)
                    .foregroundStyle(Color.white.opacity(0.78))
                    .background(Color.black.opacity(0.24), in: Circle())
                    .overlay {
                        Circle().stroke(FocusClockTheme.hairline, lineWidth: 0.8)
                    }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(model.text.endFocus)
            .accessibilityIdentifier("end-focus")

            Spacer()

            HStack(spacing: 9) {
                Image(systemName: model.activeMode == .fullLock ? "lock.fill" : "moon.fill")
                Text(model.activeMode == .fullLock ? model.text.fullLock : model.text.quietMode)
                Circle()
                    .fill(Color.white.opacity(0.24))
                    .frame(width: 3, height: 3)
                Text(model.text.protectionStateTitle(model.activeProtectionState))
                    .accessibilityIdentifier("protection-state")
            }
            .font(.system(size: 11, weight: .medium, design: .rounded))
            .foregroundStyle(Color.white.opacity(0.62))
            .padding(.horizontal, 14)
            .frame(height: 40)
            .background(Color.black.opacity(0.24), in: Capsule())
            .overlay {
                Capsule().stroke(FocusClockTheme.hairline, lineWidth: 0.8)
            }
        }
    }

    @ViewBuilder
    private var sessionTiming: some View {
        if let activeSession = model.activeSession {
            Text(model.text.sessionTiming(
                startedAt: activeSession.startedAt,
                endingAt: activeSession.startedAt.addingTimeInterval(activeSession.plannedDuration)
            ))
            .font(.system(size: 12, weight: .medium, design: .rounded))
            .foregroundStyle(Color.white.opacity(0.56))
            .accessibilityIdentifier("focus-session-info")
        }
    }

    private var protectionWarning: some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: "exclamationmark.shield")
            Text(model.text.protectionWarning(model.activeProtectionState))
                .multilineTextAlignment(.leading)
        }
        .font(.caption)
        .foregroundStyle(Color.white.opacity(0.72))
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .frame(maxWidth: 640, alignment: .leading)
        .background(Color.black.opacity(0.30), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(FocusClockTheme.coral.opacity(0.30), lineWidth: 0.8)
        }
        .accessibilityIdentifier("protection-warning")
    }
}

private struct EndFocusDialog: View {
    @EnvironmentObject private var model: FocusClockAppModel

    var body: some View {
        VStack(spacing: 22) {
            HStack {
                Spacer()
                Button {
                    model.continueFocus()
                } label: {
                    Image(systemName: "xmark")
                        .font(.subheadline.weight(.bold))
                        .frame(width: 38, height: 38)
                }
                .focusGlassButton()
            }

            Text(model.text.endFocus)
                .font(.system(size: 30, weight: .semibold, design: .rounded))

            Text(model.text.interruptedNotice)
                .font(.body)
                .foregroundStyle(FocusClockTheme.secondaryText)
                .multilineTextAlignment(.center)

            HStack(spacing: 12) {
                Button {
                    model.continueFocus()
                } label: {
                    Text(model.text.continueFocus)
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 56)
                }
                .focusGlassButton()
                .accessibilityIdentifier("continue-focus")

                Button {
                    model.endFocus()
                } label: {
                    Text(model.text.endSession)
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 56)
                }
                .focusGlassButton()
                .tint(FocusClockTheme.coral.opacity(0.82))
                .accessibilityIdentifier("end-session")
            }
        }
        .padding(28)
        .frame(maxWidth: 620)
        .focusGlassCard(radius: 28)
        .padding(.horizontal, 28)
    }
}
