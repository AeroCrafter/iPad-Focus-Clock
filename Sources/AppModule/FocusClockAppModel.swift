import Combine
import Foundation
import FocusClockCore
@preconcurrency import Photos

@MainActor
final class FocusClockAppModel: ObservableObject {
    enum Page: String, CaseIterable, Identifiable {
        case focus
        case history
        case analysis
        case settings

        var id: String { rawValue }

        var title: String {
            switch self {
            case .focus: "Focus"
            case .history: "History"
            case .analysis: "Analysis"
            case .settings: "Settings"
            }
        }

        var symbol: String {
            switch self {
            case .focus: "house"
            case .history: "chart.bar"
            case .analysis: "chart.pie"
            case .settings: "gearshape"
            }
        }
    }

    struct ActiveSession {
        let startedAt: Date
        let plannedDuration: TimeInterval
        let mode: FocusMode
        let background: FocusBackground
        let backgroundData: Data?
        let livePhoto: PHLivePhoto?
        let quote: String?
    }

    @Published var page: Page = .focus
    @Published var selectedDurationMinutes: Int
    @Published var selectedMode: FocusMode
    @Published var settings: FocusSettings
    @Published private(set) var sessions: [FocusSession]
    @Published private(set) var now = Date()
    @Published private(set) var customBackgroundData: Data?
    @Published private(set) var customLivePhoto: PHLivePhoto?
    @Published private(set) var activeSession: ActiveSession?
    @Published var showEndConfirmation = false
    @Published var historyRange: HistoryRange = .today
    @Published var analysisRange: HistoryRange = .week
    @Published var quoteText: String
    @Published private(set) var aiSuggestionText: String
    @Published private(set) var aiIsGenerating = false
    @Published private(set) var aiAvailability: FocusIntelligenceAvailability
    @Published private(set) var quoteDraftIsGenerating = false

    private let sessionStore: FocusSessionStore
    private let settingsStore: FocusSettingsStore
    private var tickTask: Task<Void, Never>?

    init(
        sessionStore: FocusSessionStore = .init(fileURL: FocusClockAppModel.defaultURL("sessions.json")),
        settingsStore: FocusSettingsStore = .init(fileURL: FocusClockAppModel.defaultURL("settings.json"))
    ) {
        self.sessionStore = sessionStore
        self.settingsStore = settingsStore

        let loadedSettings = (try? settingsStore.load()) ?? FocusSettings()
        settings = loadedSettings
        selectedDurationMinutes = loadedSettings.defaultDurationMinutes
        selectedMode = loadedSettings.defaultMode
        let loadedSessions = (try? sessionStore.load()) ?? []
        sessions = loadedSessions
        customBackgroundData = try? Data(contentsOf: FocusClockAppModel.defaultURL("background.jpg"))
        customLivePhoto = nil
        quoteText = loadedSettings.customQuote
            ?? QuoteLibrary.suggestion(for: loadedSettings.language)?.text
            ?? "The quiet mind sees the next step."
        aiSuggestionText = FocusClockIntelligence.fallbackSuggestion(
            stats: FocusAnalytics(sessions: loadedSessions).summary(for: .week),
            language: loadedSettings.language
        )
        aiAvailability = FocusClockIntelligence.availability
    }

    deinit {
        tickTask?.cancel()
    }

    var text: AppText { AppText(language: settings.language) }

    var isFocusing: Bool { activeSession != nil }

    var remainingSeconds: Int {
        guard let activeSession else { return 0 }
        return max(0, Int(ceil(activeSession.plannedDuration - elapsedSeconds)))
    }

    var elapsedSeconds: TimeInterval {
        guard let activeSession else { return 0 }
        return min(activeSession.plannedDuration, max(0, now.timeIntervalSince(activeSession.startedAt)))
    }

    var focusProgress: Double {
        guard let activeSession, activeSession.plannedDuration > 0 else { return 0 }
        return min(1, max(0, elapsedSeconds / activeSession.plannedDuration))
    }

    var activeBackground: FocusBackground {
        activeSession?.background ?? settings.background
    }

    var activeBackgroundData: Data? {
        activeSession?.backgroundData ?? customBackgroundData
    }

    var activeLivePhoto: PHLivePhoto? {
        activeSession?.livePhoto ?? customLivePhoto
    }

    var activeMode: FocusMode {
        activeSession?.mode ?? selectedMode
    }

    var activeQuote: String? {
        activeSession?.quote ?? quoteText
    }

    func startFocus() {
        guard activeSession == nil else { return }
        let startedAt = Date()
        let duration = TimeInterval(selectedDurationMinutes * 60)
        activeSession = ActiveSession(
            startedAt: startedAt,
            plannedDuration: duration,
            mode: selectedMode,
            background: settings.background,
            backgroundData: customBackgroundData,
            livePhoto: customLivePhoto,
            quote: quoteText.isEmpty ? nil : quoteText
        )
        now = startedAt
        page = .focus
        showEndConfirmation = false
        startTicking()
    }

    func requestEndFocus() {
        guard activeSession != nil else { return }
        showEndConfirmation = true
    }

    func continueFocus() {
        showEndConfirmation = false
    }

    func endFocus() {
        finish(status: .interrupted)
    }

    func updateSettings(_ update: (inout FocusSettings) -> Void) {
        update(&settings)
        selectedDurationMinutes = settings.defaultDurationMinutes
        selectedMode = settings.defaultMode
        quoteText = settings.customQuote
            ?? QuoteLibrary.suggestion(for: settings.language)?.text
            ?? quoteText
        try? settingsStore.save(settings)
    }

    func saveSettings() {
        try? settingsStore.save(settings)
    }

    func resetSettings() {
        settings = FocusSettings()
        selectedDurationMinutes = settings.defaultDurationMinutes
        selectedMode = settings.defaultMode
        quoteText = QuoteLibrary.suggestion(for: settings.language)?.text ?? quoteText
        saveSettings()
    }

    func refreshQuote() {
        let candidates = QuoteLibrary.filtered(QuoteLibrary.candidates, language: settings.language)
        guard candidates.isEmpty == false else { return }
        let next = candidates.first { $0.text != quoteText } ?? candidates[0]
        quoteText = next.text
        settings.customQuote = next.text
        saveSettings()
    }

    func generateAISuggestion() async {
        guard !aiIsGenerating else { return }
        aiIsGenerating = true
        defer { aiIsGenerating = false }

        let stats = summary(for: analysisRange)
        if let generated = await FocusClockIntelligence.generateSuggestion(
            stats: stats,
            language: settings.language
        ) {
            aiSuggestionText = generated
        } else {
            aiSuggestionText = FocusClockIntelligence.fallbackSuggestion(
                stats: stats,
                language: settings.language
            )
        }
    }

    func generateAIQuoteDraft() async -> String? {
        guard !quoteDraftIsGenerating else { return nil }
        quoteDraftIsGenerating = true
        defer { quoteDraftIsGenerating = false }
        return await FocusClockIntelligence.generateQuoteDraft(language: settings.language)
    }

    func replaceQuote(_ value: String) {
        guard QuoteLibrary.acceptsCustom(value) else { return }
        quoteText = value.trimmingCharacters(in: .whitespacesAndNewlines)
        settings.customQuote = quoteText
        saveSettings()
    }

    func saveCustomBackground(_ data: Data) {
        customBackgroundData = data
        customLivePhoto = nil
        let url = FocusClockAppModel.defaultURL("background.jpg")
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: url, options: .atomic)
    }

    func saveCustomLivePhoto(_ livePhoto: PHLivePhoto) {
        customBackgroundData = nil
        customLivePhoto = livePhoto
    }

    func clearCustomBackground() {
        customBackgroundData = nil
        customLivePhoto = nil
        try? FileManager.default.removeItem(at: FocusClockAppModel.defaultURL("background.jpg"))
    }

    func summary(for range: HistoryRange) -> FocusStats {
        FocusAnalytics(sessions: sessions).summary(for: range, now: now)
    }

    private func startTicking() {
        tickTask?.cancel()
        tickTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 500_000_000)
                guard let self else { return }
                self.now = Date()
                if self.remainingSeconds == 0 {
                    self.finish(status: .completed)
                }
            }
        }
    }

    private func finish(status: FocusSessionStatus) {
        guard let activeSession else { return }
        let endedAt = Date()
        let elapsed = status == .completed
            ? activeSession.plannedDuration
            : min(activeSession.plannedDuration, max(0, endedAt.timeIntervalSince(activeSession.startedAt)))
        let session = FocusSession(
            startedAt: activeSession.startedAt,
            endedAt: endedAt,
            plannedDuration: activeSession.plannedDuration,
            elapsedDuration: elapsed,
            mode: activeSession.mode,
            status: status,
            quote: activeSession.quote
        )
        sessions.append(session)
        try? sessionStore.save(sessions)
        self.activeSession = nil
        showEndConfirmation = false
        tickTask?.cancel()
        tickTask = nil
        now = endedAt
    }

    private static func defaultURL(_ filename: String) -> URL {
        let directory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("FocusClock", isDirectory: true)
        return directory.appendingPathComponent(filename)
    }
}

struct AppText {
    let language: AppLanguage

    var focus: String { language == .chinese ? "专注" : "Focus" }
    var history: String { language == .chinese ? "记录" : "History" }
    var analysis: String { language == .chinese ? "分析" : "Analysis" }
    var settings: String { language == .chinese ? "设置" : "Settings" }
    var record: String { language == .chinese ? "记录" : "RECORD" }
    var patterns: String { language == .chinese ? "专注规律" : "PATTERNS" }
    var preferences: String { language == .chinese ? "偏好" : "Preferences" }
    var focusBehavior: String { language == .chinese ? "专注行为" : "Focus behavior" }
    var intelligence: String { language == .chinese ? "智能能力" : "Intelligence" }
    var historySubtitle: String { language == .chinese ? "每一次专注，都清晰留下记录。" : "Every session, clearly recorded." }
    var analysisSubtitle: String { language == .chinese ? "看见节奏，建立更稳定的专注。" : "See your focus patterns. Build a calmer, more productive you." }
    var completed: String { language == .chinese ? "已完成" : "Completed" }
    var interrupted: String { language == .chinese ? "已中断" : "Interrupted" }
    var focused: String { language == .chinese ? "专注时长" : "focused" }
    var focusTime: String { language == .chinese ? "专注时间" : "Focus time" }
    var noSessions: String { language == .chinese ? "还没有专注记录" : "No focus sessions yet" }
    var noSessionsHint: String { language == .chinese ? "完成一次专注后，这里会自动保存。" : "Complete a focus session and it will appear here." }
    var completedVsInterrupted: String { language == .chinese ? "完成与中断" : "Completed vs Interrupted" }
    var aiReady: String { language == .chinese ? "AI 建议" : "AI insight" }

    func rangeTitle(_ range: HistoryRange) -> String {
        switch range {
        case .today: language == .chinese ? "今天" : "Today"
        case .yesterday: language == .chinese ? "昨天" : "Yesterday"
        case .week: language == .chinese ? "近一周" : "7 days"
        case .month: language == .chinese ? "近一月" : "1 month"
        case .year: language == .chinese ? "近一年" : "1 year"
        case .older: language == .chinese ? "更早" : "Older"
        case .all: language == .chinese ? "全部" : "All"
        }
    }
    var chooseTime: String { language == .chinese ? "选择专注时长" : "Choose your time" }
    var fullLock: String { language == .chinese ? "完全锁定" : "Full Lock" }
    var quietMode: String { language == .chinese ? "安静模式" : "Quiet Mode" }
    var startFocus: String { language == .chinese ? "开始专注" : "Start Focus" }
    var endFocus: String { language == .chinese ? "结束专注？" : "End focus?" }
    var continueFocus: String { language == .chinese ? "继续专注" : "Continue focus" }
    var endSession: String { language == .chinese ? "结束本次专注" : "End session" }
    var interruptedNotice: String {
        language == .chinese ? "本次专注将被记录为中断。" : "This session will be saved as interrupted."
    }
    var stayPresent: String { language == .chinese ? "保持当下。" : "Stay present." }
    var notificationsHidden: String { language == .chinese ? "通知已隐藏" : "Notifications hidden" }
    var inAppLock: String { language == .chinese ? "应用内锁定" : "In-app lock" }
    var systemCapabilityTitle: String { language == .chinese ? "系统通知控制" : "System notification control" }
    var systemCapabilityDetail: String {
        language == .chinese
            ? "普通 App 不能直接锁定 iPad 或全局关闭通知；请在系统设置中配合专注模式使用。"
            : "A regular app cannot lock the iPad or silence every notification. Pair this mode with a system Focus mode."
    }
    var focusActivity: String { language == .chinese ? "专注活跃度" : "Focus activity" }
    var aiInsight: String { language == .chinese ? "AI 洞察" : "AI insight" }
}
