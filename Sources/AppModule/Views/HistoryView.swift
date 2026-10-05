import SwiftUI
import FocusClockCore

struct HistoryView: View {
    @EnvironmentObject private var model: FocusClockAppModel
    @State private var selectedSession: FocusSession?

    private var filteredSessions: [FocusSession] {
        FocusAnalytics(sessions: model.sessions).sessions(for: model.historyRange, now: model.now)
    }

    private var stats: FocusStats {
        model.summary(for: model.historyRange)
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 24) {
                PageHeader(
                    eyebrow: model.text.record,
                    title: model.text.history,
                    subtitle: model.text.historySubtitle
                )

                HistoryRangePicker()

                if filteredSessions.isEmpty {
                    EmptyHistoryCard()
                } else {
                    VStack(alignment: .leading, spacing: 14) {
                        Text(model.text.rangeTitle(model.historyRange))
                            .font(.title3.weight(.semibold))

                        ForEach(filteredSessions) { session in
                            FocusSessionRow(session: session) {
                                selectedSession = session
                            }
                        }
                    }
                    .padding(24)
                    .focusGlassCard(radius: 28)
                }

                HistorySummary(stats: stats)
            }
            .frame(maxWidth: 1120, alignment: .leading)
            .padding(.horizontal, 32)
            .padding(.vertical, 10)
        }
        .sheet(item: $selectedSession) { session in
            HistorySessionDetailView(session: session)
                .environmentObject(model)
                .presentationDetents([.large])
        }
    }
}

private struct HistoryRangePicker: View {
    @EnvironmentObject private var model: FocusClockAppModel

    var body: some View {
        HStack(spacing: 5) {
            ForEach(HistoryRange.allCases.filter { $0 != .all }) { range in
                Button {
                    model.historyRange = range
                } label: {
                    Text(model.text.rangeTitle(range))
                        .font(.subheadline.weight(.medium))
                        .frame(maxWidth: .infinity, minHeight: 42)
                        .foregroundStyle(
                            model.historyRange == range
                                ? .black
                                : FocusClockTheme.secondaryText
                        )
                        .background(
                            model.historyRange == range
                                ? Color.white.opacity(0.92)
                                : Color.clear,
                            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                        )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("history-range-\(range.rawValue)")
            }
        }
        .padding(5)
        .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: 19, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 19, style: .continuous)
                .stroke(FocusClockTheme.hairline, lineWidth: 0.8)
        }
    }
}

private struct FocusSessionRow: View {
    @EnvironmentObject private var model: FocusClockAppModel
    let session: FocusSession
    let onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: 18) {
                Text(timeString(session.startedAt))
                    .font(.system(size: 22, weight: .medium, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(Color.white.opacity(0.88))
                    .frame(width: 82, alignment: .leading)
                    .accessibilityIdentifier("history-session-time")

                Divider().frame(height: 28)

                Text(durationString(session.elapsedDuration))
                    .font(.body.weight(.medium))
                    .foregroundStyle(Color.white.opacity(0.82))
                    .frame(width: 78, alignment: .leading)
                    .accessibilityIdentifier("history-session-duration")

                Label(model.text.modeTitle(session.mode), systemImage: session.mode == .fullLock ? "lock.fill" : "moon.fill")
                    .foregroundStyle(FocusClockTheme.secondaryText)
                    .frame(maxWidth: .infinity, alignment: .leading)

                HStack(spacing: 8) {
                    Circle()
                        .fill(session.status == .completed ? FocusClockTheme.mint : FocusClockTheme.coral)
                        .frame(width: 10, height: 10)
                    Text(session.status == .completed ? model.text.completed : model.text.interrupted)
                        .foregroundStyle(session.status == .completed ? FocusClockTheme.mint : FocusClockTheme.coral)
                }
                .font(.subheadline.weight(.medium))

                Image(systemName: "chevron.right")
                    .foregroundStyle(FocusClockTheme.secondaryText)
            }
            .padding(.horizontal, 18)
            .frame(minHeight: 66)
        }
        .focusGlassButton()
        .tint(.clear)
        .accessibilityIdentifier("history-session")
    }

    private func timeString(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }

    private func durationString(_ seconds: TimeInterval) -> String {
        model.text.durationValue(Int(seconds.rounded()))
    }
}

private struct HistorySessionDetailView: View {
    @EnvironmentObject private var model: FocusClockAppModel
    @Environment(\.dismiss) private var dismiss
    let session: FocusSession

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text(model.text.sessionDetail)
                        .font(.system(size: 32, weight: .semibold, design: .rounded))
                        .accessibilityIdentifier("session-detail")

                    HStack(spacing: 10) {
                        Circle()
                            .fill(session.status == .completed ? FocusClockTheme.mint : FocusClockTheme.coral)
                            .frame(width: 10, height: 10)
                        Text(session.status == .completed ? model.text.completed : model.text.interrupted)
                            .font(.headline)
                            .foregroundStyle(session.status == .completed ? FocusClockTheme.mint : FocusClockTheme.coral)
                    }

                    VStack(spacing: 0) {
                        DetailRow(title: model.text.startedAt, value: dateString(session.startedAt))
                        DetailRow(title: model.text.endedAt, value: dateString(session.endedAt))
                        DetailRow(title: model.text.plannedDuration, value: durationString(session.plannedDuration))
                        DetailRow(title: model.text.actualDuration, value: durationString(session.elapsedDuration))
                        DetailRow(title: model.text.mode, value: model.text.modeTitle(session.mode))
                        if let reason = session.interruptionReason {
                            DetailRow(
                                title: model.text.interruptionReasons,
                                value: model.text.interruptionReasonTitle(reason)
                            )
                        } else if session.status == .interrupted {
                            DetailRow(
                                title: model.text.interruptionReasons,
                                value: model.text.earlierInterruption
                            )
                        }
                    }
                    .padding(.horizontal, 18)
                    .focusGlassCard(radius: 22)

                    if let quote = session.quote, quote.isEmpty == false {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(model.text.quoteSource)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(FocusClockTheme.faintText)
                            Text(quote)
                                .font(.title3.weight(.medium))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(22)
                        .focusGlassCard(radius: 22)
                    }
                }
                .padding(28)
            }
            .background(FocusClockTheme.pageGradient)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    FocusDismissButton(title: model.text.done) { dismiss() }
                }
            }
        }
    }

    private func dateString(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd  HH:mm"
        return formatter.string(from: date)
    }

    private func durationString(_ seconds: TimeInterval) -> String {
        model.text.durationValue(Int(seconds.rounded()))
    }
}

private struct DetailRow: View {
    let title: String
    let value: String

    var body: some View {
        HStack {
            Text(title)
                .foregroundStyle(FocusClockTheme.secondaryText)
            Spacer()
            Text(value)
                .font(.body.weight(.medium))
        }
        .frame(minHeight: 54)
    }
}

private struct HistorySummary: View {
    @EnvironmentObject private var model: FocusClockAppModel
    let stats: FocusStats

    var body: some View {
        HStack(spacing: 0) {
            SummaryMetric(value: "\(stats.completedCount)", label: model.text.completed, tint: FocusClockTheme.mint, symbol: "checkmark")
            Divider().frame(height: 52)
            SummaryMetric(value: "\(stats.interruptedCount)", label: model.text.interrupted, tint: FocusClockTheme.coral, symbol: "xmark")
            Divider().frame(height: 52)
            SummaryMetric(value: formattedMinutes, label: model.text.focused, tint: FocusClockTheme.accent, symbol: "clock")
        }
        .padding(.vertical, 18)
        .focusGlassCard(radius: 26)
    }

    private var formattedMinutes: String {
        model.text.durationValue(stats.focusedSeconds)
    }
}

private struct SummaryMetric: View {
    let value: String
    let label: String
    let tint: Color
    let symbol: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .foregroundStyle(tint)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(value)
                    .font(.title2.weight(.semibold))
                Text(label)
                    .font(.subheadline)
                    .foregroundStyle(FocusClockTheme.secondaryText)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

private struct EmptyHistoryCard: View {
    @EnvironmentObject private var model: FocusClockAppModel

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "clock.badge.questionmark")
                .font(.system(size: 30))
                .foregroundStyle(FocusClockTheme.accent)
            Text(model.text.noSessions)
                .font(.title3.weight(.semibold))
            Text(model.text.noSessionsHint)
                .font(.subheadline)
                .foregroundStyle(FocusClockTheme.secondaryText)
        }
        .frame(maxWidth: .infinity, minHeight: 180)
        .focusGlassCard(radius: 28)
    }
}
