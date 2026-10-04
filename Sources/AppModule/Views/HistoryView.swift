import SwiftUI
import FocusClockCore

struct HistoryView: View {
    @EnvironmentObject private var model: FocusClockAppModel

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
                            FocusSessionRow(session: session)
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
                }
                .focusGlassButton()
                .tint(model.historyRange == range ? FocusClockTheme.accent : .clear)
            }
        }
        .padding(6)
        .focusGlassCard(radius: 22)
    }
}

private struct FocusSessionRow: View {
    @EnvironmentObject private var model: FocusClockAppModel
    let session: FocusSession

    var body: some View {
        HStack(spacing: 18) {
            Text(timeString(session.startedAt))
                .font(.system(size: 22, weight: .medium, design: .rounded))
                .monospacedDigit()
                .frame(width: 82, alignment: .leading)

            Divider().frame(height: 28)

            Text(durationString(session.elapsedDuration))
                .font(.body.weight(.medium))
                .frame(width: 78, alignment: .leading)

            Label(session.mode.title, systemImage: session.mode == .fullLock ? "lock.fill" : "moon.fill")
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
        .focusGlassCard(radius: 18)
    }

    private func timeString(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }

    private func durationString(_ seconds: TimeInterval) -> String {
        let minutes = Int(seconds.rounded()) / 60
        return "\(minutes) min"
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
        let minutes = stats.focusedSeconds / 60
        return minutes >= 60 ? "\(minutes / 60)h \(minutes % 60)m" : "\(minutes) min"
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
