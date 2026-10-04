import SwiftUI
import FocusClockCore

struct FocusSessionView: View {
    @EnvironmentObject private var model: FocusClockAppModel

    var body: some View {
        ZStack {
            FocusBackgroundView(
                background: model.activeBackground,
                imageData: model.activeBackgroundData,
                motionEnabled: model.settings.motionEnabled,
                livePhoto: model.activeLivePhoto,
                dimmed: model.showEndConfirmation
            )

            VStack(spacing: 0) {
                HStack {
                    Button {
                        model.requestEndFocus()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.title3.weight(.semibold))
                            .frame(width: 54, height: 54)
                    }
                    .focusGlassButton()
                    .accessibilityLabel(model.text.endFocus)
                    .accessibilityIdentifier("end-focus")

                    Spacer()

                    HStack(spacing: 10) {
                        Image(systemName: model.activeMode == .fullLock ? "lock.fill" : "moon.fill")
                        Text(model.activeMode == .fullLock ? model.text.fullLock : model.text.quietMode)
                        Text("•")
                            .foregroundStyle(FocusClockTheme.secondaryText)
                        Text(model.text.protectionStateTitle(model.activeProtectionState))
                            .accessibilityIdentifier("protection-state")
                    }
                    .font(.subheadline.weight(.medium))
                    .padding(.horizontal, 18)
                    .frame(height: 48)
                    .focusGlassCard(radius: 24)
                }

                if let activeSession = model.activeSession {
                    HStack(spacing: 10) {
                        Image(systemName: "clock")
                        Text(model.text.sessionTiming(
                            startedAt: activeSession.startedAt,
                            endingAt: activeSession.startedAt.addingTimeInterval(activeSession.plannedDuration)
                        ))
                    }
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(Color.white.opacity(0.78))
                    .padding(.horizontal, 16)
                    .frame(height: 40)
                    .focusGlassCard(radius: 20)
                    .accessibilityIdentifier("focus-session-info")
                }

                if FocusProtectionPolicy.needsUserAction(
                    for: model.activeMode,
                    state: model.activeProtectionState
                ) {
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "exclamationmark.shield")
                        Text(model.text.protectionWarning(model.activeProtectionState))
                            .multilineTextAlignment(.leading)
                    }
                    .font(.caption)
                    .foregroundStyle(Color.white.opacity(0.82))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .frame(maxWidth: 640, alignment: .leading)
                    .focusGlassCard(radius: 16, tint: FocusClockTheme.coral.opacity(0.16))
                    .accessibilityIdentifier("protection-warning")
                }

                Spacer(minLength: 36)

                VStack(spacing: 22) {
                    if let quote = model.activeQuote, quote.isEmpty == false {
                        Text(quote)
                            .font(.title2.weight(.medium))
                            .foregroundStyle(Color.white.opacity(0.82))
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: 700)
                    }

                    TimerRing(
                        remainingSeconds: model.remainingSeconds,
                        progress: model.focusProgress,
                        mode: model.activeMode,
                        title: model.activeMode == .fullLock ? model.text.fullLock : model.text.quietMode
                    )

                    Text(model.text.stayPresent)
                        .font(.title3)
                        .foregroundStyle(Color.white.opacity(0.72))
                }

                Spacer(minLength: 36)

                Text(model.settings.language == .chinese ? "点击 × 结束专注" : "Tap × to end focus")
                    .font(.footnote)
                    .foregroundStyle(FocusClockTheme.faintText)
                    .padding(.bottom, 24)
            }
            .padding(.horizontal, 38)
            .padding(.vertical, 28)
            .disabled(model.showEndConfirmation)

            if model.showEndConfirmation {
                Rectangle()
                    .fill(Color.black.opacity(0.16))
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .accessibilityHidden(true)
                    .transition(.opacity)

                EndFocusDialog()
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
            }
        }
        .animation(.easeInOut(duration: 0.2), value: model.showEndConfirmation)
    }
}

private struct TimerRing: View {
    let remainingSeconds: Int
    let progress: Double
    let mode: FocusMode
    let title: String

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.white.opacity(0.12), lineWidth: 2)
            Circle()
                .trim(from: 0, to: max(0.02, progress))
                .stroke(
                    FocusClockTheme.accent,
                    style: StrokeStyle(lineWidth: 5, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .shadow(color: FocusClockTheme.accent.opacity(0.55), radius: 12)

            VStack(spacing: 10) {
                Text(timeString(remainingSeconds))
                    .font(.system(size: 74, weight: .light, design: .rounded))
                    .monospacedDigit()
                Text(title)
                    .font(.title3)
                    .foregroundStyle(FocusClockTheme.secondaryText)
            }
        }
        .frame(width: 330, height: 330)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(timeString(remainingSeconds)), \(title)")
    }

    private func timeString(_ seconds: Int) -> String {
        String(format: "%02d:%02d", seconds / 60, seconds % 60)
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
