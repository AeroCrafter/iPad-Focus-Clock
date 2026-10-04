import SwiftUI
import FocusClockCore

struct AnalysisView: View {
    @EnvironmentObject private var model: FocusClockAppModel

    private var stats: FocusStats { model.summary(for: model.analysisRange) }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 20) {
                HStack(alignment: .bottom) {
                    PageHeader(
                        eyebrow: model.text.patterns,
                        title: model.text.analysis,
                        subtitle: model.text.analysisSubtitle
                    )
                    Spacer()
                    Menu {
                        ForEach([HistoryRange.week, .month, .year]) { range in
                            Button(model.text.rangeTitle(range)) { model.analysisRange = range }
                        }
                    } label: {
                            Label(model.text.rangeTitle(model.analysisRange), systemImage: "calendar")
                            .font(.subheadline.weight(.medium))
                            .padding(.horizontal, 16)
                            .frame(height: 46)
                    }
                    .focusGlassButton()
                }

                HStack(alignment: .top, spacing: 18) {
                    FocusBarChart(sessions: model.sessions, range: model.analysisRange, now: model.now)
                    CompletionDonut(stats: stats)
                        .frame(width: 330)
                }

                HStack(spacing: 14) {
                    AnalysisMetric(value: formatDuration(stats.focusedSeconds), label: model.text.focusTime, symbol: "clock", tint: FocusClockTheme.accent)
                    AnalysisMetric(value: "\(stats.completedCount)", label: model.text.completed, symbol: "checkmark", tint: FocusClockTheme.mint)
                    AnalysisMetric(value: "\(stats.interruptedCount)", label: model.text.interrupted, symbol: "xmark", tint: FocusClockTheme.coral)
                }

                ModeComparisonCard(
                    stats: FocusAnalytics(sessions: model.sessions)
                        .modeSummary(for: model.analysisRange, now: model.now)
                )

                HStack(alignment: .top, spacing: 18) {
                    ActivityHeatmap(sessions: model.sessions, now: model.now)
                    AIInsightCard(stats: stats)
                        .frame(width: 330)
                }
            }
            .frame(maxWidth: 1120, alignment: .leading)
            .padding(.horizontal, 32)
            .padding(.vertical, 10)
        }
        .onAppear {
            guard model.settings.aiSuggestions else { return }
            Task { await model.generateAISuggestion() }
        }
        .onChange(of: model.analysisRange) { _, _ in
            guard model.settings.aiSuggestions else { return }
            Task { await model.generateAISuggestion() }
        }
    }

    private func formatDuration(_ seconds: Int) -> String {
        model.text.durationValue(seconds)
    }
}

private struct ChartBucket {
    let start: Date
    let end: Date
    let label: String
}

private struct FocusBarChart: View {
    @EnvironmentObject private var model: FocusClockAppModel
    let sessions: [FocusSession]
    let range: HistoryRange
    let now: Date

    private var buckets: [ChartBucket] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: today) ?? now

        switch range {
        case .month:
            return (0..<4).map { index in
                let end = calendar.date(byAdding: .day, value: -7 * (3 - index), to: tomorrow) ?? tomorrow
                let start = calendar.date(byAdding: .day, value: -7, to: end) ?? end
                return ChartBucket(start: start, end: end, label: "W\(index + 1)")
            }
        case .year:
            let monthStart = calendar.date(from: calendar.dateComponents([.year, .month], from: today)) ?? today
            return (0..<12).map { index in
                let start = calendar.date(byAdding: .month, value: index - 11, to: monthStart) ?? monthStart
                let end = calendar.date(byAdding: .month, value: 1, to: start) ?? start
                return ChartBucket(start: start, end: end, label: monthLabel(start))
            }
        default:
            return (0..<7).map { index in
                let start = calendar.date(byAdding: .day, value: index - 6, to: today) ?? today
                let end = calendar.date(byAdding: .day, value: 1, to: start) ?? tomorrow
                return ChartBucket(start: start, end: end, label: model.text.weekdays[index])
            }
        }
    }

    private var values: [Int] {
        buckets.map { bucket in
            sessions.filter { $0.startedAt >= bucket.start && $0.startedAt < bucket.end }
                .reduce(0) { $0 + Int($1.elapsedDuration) / 60 }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text(model.text.focusTime)
                    .font(.headline)
                Spacer()
                Text(model.text.minuteShort)
                    .font(.caption)
                    .foregroundStyle(FocusClockTheme.secondaryText)
            }

            GeometryReader { proxy in
                let maxValue = max(values.max() ?? 0, 1)
                HStack(alignment: .bottom, spacing: 12) {
                    ForEach(Array(values.enumerated()), id: \.offset) { index, value in
                        VStack(spacing: 8) {
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(FocusClockTheme.accent.opacity(value == 0 ? 0.18 : 0.88))
                                .frame(height: max(8, proxy.size.height * CGFloat(value) / CGFloat(maxValue)))
                            Text(buckets[index].label)
                                .font(.caption)
                                .foregroundStyle(FocusClockTheme.secondaryText)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                    }
                }
            }
            .frame(height: 180)
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .focusGlassCard(radius: 26)
    }

    private func monthLabel(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.setLocalizedDateFormatFromTemplate("MMM")
        formatter.locale = Locale(identifier: model.settings.language == .chinese ? "zh_CN" : "en_US")
        return formatter.string(from: date)
    }
}

private struct CompletionDonut: View {
    @EnvironmentObject private var model: FocusClockAppModel
    let stats: FocusStats

    private var total: Double { Double(max(stats.totalCount, 1)) }
    private var completedRatio: Double { Double(stats.completedCount) / total }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(model.text.completedVsInterrupted)
                .font(.headline)
            HStack(spacing: 18) {
                ZStack {
                    Circle()
                        .stroke(FocusClockTheme.coral.opacity(0.72), lineWidth: 24)
                    Circle()
                        .trim(from: 0, to: max(completedRatio, stats.completedCount > 0 ? 0.02 : 0))
                        .stroke(FocusClockTheme.mint, style: StrokeStyle(lineWidth: 24, lineCap: .butt))
                        .rotationEffect(.degrees(-90))
                    VStack(spacing: 1) {
                        Text("\(Int(completedRatio * 100))%")
                            .font(.title2.weight(.semibold))
                        Text(model.text.completedWord)
                            .font(.caption)
                            .foregroundStyle(FocusClockTheme.secondaryText)
                    }
                }
                .frame(width: 132, height: 132)

                VStack(alignment: .leading, spacing: 12) {
                    LegendRow(color: FocusClockTheme.mint, title: model.text.completed, value: stats.completedCount)
                    LegendRow(color: FocusClockTheme.coral, title: model.text.interrupted, value: stats.interruptedCount)
                }
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .focusGlassCard(radius: 26)
    }
}

private struct LegendRow: View {
    let color: Color
    let title: String
    let value: Int

    var body: some View {
        HStack {
            Circle().fill(color).frame(width: 10, height: 10)
            Text(title)
                .font(.subheadline)
                .foregroundStyle(FocusClockTheme.secondaryText)
            Spacer()
            Text("\(value)").font(.subheadline.weight(.semibold))
        }
    }
}

private struct AnalysisMetric: View {
    let value: String
    let label: String
    let symbol: String
    let tint: Color

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.title3)
                .foregroundStyle(tint)
                .frame(width: 38, height: 38)
                .focusGlass(in: Circle(), tint: tint.opacity(0.2))
            VStack(alignment: .leading, spacing: 2) {
                Text(value).font(.title3.weight(.semibold))
                Text(label).font(.caption).foregroundStyle(FocusClockTheme.secondaryText)
            }
            Spacer()
        }
        .padding(16)
        .frame(maxWidth: .infinity)
        .focusGlassCard(radius: 22)
    }
}

private struct ModeComparisonCard: View {
    @EnvironmentObject private var model: FocusClockAppModel
    let stats: [FocusModeStats]

    private var maximumSeconds: Int {
        max(stats.map(\.focusedSeconds).max() ?? 0, 1)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(model.text.modeComparison)
                .font(.headline)

            HStack(spacing: 14) {
                ForEach(stats, id: \.mode) { stat in
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 8) {
                            Image(systemName: stat.mode == .fullLock ? "lock.fill" : "moon.fill")
                                .foregroundStyle(stat.mode == .fullLock ? FocusClockTheme.accent : FocusClockTheme.mint)
                            Text(model.text.modeTitle(stat.mode))
                                .font(.subheadline.weight(.semibold))
                            Spacer(minLength: 0)
                            Text("\(stat.sessionCount)")
                                .font(.title3.weight(.semibold))
                        }

                        GeometryReader { proxy in
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(stat.mode == .fullLock ? FocusClockTheme.accent : FocusClockTheme.mint)
                                .frame(
                                    width: max(10, proxy.size.width * CGFloat(stat.focusedSeconds) / CGFloat(maximumSeconds)),
                                    height: 8
                                )
                        }
                        .frame(height: 8)

                        HStack {
                            Text(model.text.durationValue(stat.focusedSeconds))
                            Spacer()
                            Text(model.text.completionRateValue(stat.completionRate))
                        }
                        .font(.caption)
                        .foregroundStyle(FocusClockTheme.secondaryText)

                        HStack {
                            Text("\(stat.completedCount) \(model.text.completed)")
                            Spacer()
                            Text("\(stat.interruptedCount) \(model.text.interrupted)")
                        }
                        .font(.caption2)
                        .foregroundStyle(FocusClockTheme.faintText)
                    }
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .focusGlassCard(radius: 20)
                }
            }
        }
        .padding(22)
        .focusGlassCard(radius: 26)
    }
}

private struct ActivityHeatmap: View {
    @EnvironmentObject private var model: FocusClockAppModel
    let sessions: [FocusSession]
    let now: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(model.text.focusActivity).font(.headline)
                Spacer()
                Text("\(model.text.activityLess)  ▪︎ ▪︎ ▪︎ ▪︎  \(model.text.activityMore)")
                    .font(.caption)
                    .foregroundStyle(FocusClockTheme.secondaryText)
            }

            HStack(alignment: .top, spacing: 9) {
                VStack(spacing: 10) {
                    ForEach(model.text.activitySlots, id: \.self) { slot in
                        Text(slot)
                    }
                }
                .font(.caption2)
                .foregroundStyle(FocusClockTheme.secondaryText)
                .frame(width: 40, alignment: .leading)

                ForEach(0..<7, id: \.self) { day in
                    VStack(spacing: 6) {
                        Text(model.text.weekdays[day])
                            .font(.caption2)
                            .foregroundStyle(FocusClockTheme.secondaryText)
                        ForEach(0..<4, id: \.self) { slot in
                            RoundedRectangle(cornerRadius: 3, style: .continuous)
                                .fill(cellColor(day: day, slot: slot))
                                .frame(width: 18, height: 18)
                        }
                    }
                }
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .focusGlassCard(radius: 26)
    }

    private func cellColor(day: Int, slot: Int) -> Color {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        guard let date = calendar.date(byAdding: .day, value: day - 6, to: today) else { return .white.opacity(0.08) }
        let count = sessions.filter {
            calendar.isDate($0.startedAt, inSameDayAs: date) &&
            Calendar.current.component(.hour, from: $0.startedAt) / 6 == slot
        }.count
        switch count {
        case 0: return Color.white.opacity(0.08)
        case 1: return FocusClockTheme.accent.opacity(0.42)
        default: return FocusClockTheme.accent
        }
    }
}

private struct AIInsightCard: View {
    @EnvironmentObject private var model: FocusClockAppModel
    let stats: FocusStats

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label(model.text.aiReady, systemImage: "sparkles")
                .font(.headline)
                .foregroundStyle(FocusClockTheme.accent)
            if model.settings.aiSuggestions {
                Text(stats.totalCount == 0 ? model.text.firstSessionInsight : model.aiSuggestionText)
                    .font(.title3.weight(.medium))
                    .fixedSize(horizontal: false, vertical: true)
                if stats.totalCount > 0 {
                    Text(model.text.aiAvailability(model.aiAvailability))
                        .font(.caption)
                        .foregroundStyle(FocusClockTheme.faintText)
                } else {
                    Text(model.text.firstSessionDetail)
                        .font(.subheadline)
                        .foregroundStyle(FocusClockTheme.secondaryText)
                }
                Button {
                    Task { await model.generateAISuggestion() }
                } label: {
                    Label(model.aiIsGenerating ? model.text.aiGenerating : model.text.aiRefresh,
                          systemImage: model.aiIsGenerating ? "progress.indicator" : "arrow.clockwise")
                        .frame(maxWidth: .infinity, minHeight: 42)
                }
                .focusGlassButton()
            } else {
                Text(model.text.aiDisabled)
                    .font(.subheadline)
                    .foregroundStyle(FocusClockTheme.secondaryText)
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, minHeight: 190, alignment: .topLeading)
        .focusGlassCard(radius: 26)
    }
}
