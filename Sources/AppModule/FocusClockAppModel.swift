import AVFoundation
import Combine
import Foundation
import FocusClockCore
import Intents
import UIKit
@preconcurrency import AutomaticAssessmentConfiguration
@preconcurrency import Photos

enum AssessmentLockStatus: Equatable {
    case idle
    case requesting
    case active
    case unavailable
}

@MainActor
final class FocusClockAppModel: ObservableObject {
    enum DurationComponent {
        case hour
        case minute
        case second

        var stepSeconds: Int {
            switch self {
            case .hour: 3_600
            case .minute: 60
            case .second: 1
            }
        }
    }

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

    struct CompletionNotice: Identifiable, Equatable {
        let id = UUID()
        let plannedDuration: TimeInterval
        let endedAt: Date
    }

    @Published var page: Page = .focus
    @Published var selectedDurationMinutes: Int
    @Published private(set) var selectedDurationRemainderSeconds = 0
    @Published var selectedMode: FocusMode
    @Published var settings: FocusSettings
    @Published private(set) var sessions: [FocusSession]
    @Published private(set) var now = Date()
    @Published private(set) var customBackgroundData: Data?
    @Published private(set) var customLivePhoto: PHLivePhoto?
    @Published private(set) var activeSession: ActiveSession?
    @Published private(set) var completionNotice: CompletionNotice?
    @Published var showEndConfirmation = false
    @Published var showProtectionPreflight = false
    @Published var showProtectionGuide = false
    @Published var historyRange: HistoryRange = .today
    @Published var analysisRange: HistoryRange = .week
    @Published var quoteText: String
    @Published private(set) var aiSuggestionText: String
    @Published private(set) var aiIsGenerating = false
    @Published private(set) var aiAvailability: FocusIntelligenceAvailability
    @Published private(set) var quoteDraftIsGenerating = false
    @Published private(set) var assessmentLockStatus: AssessmentLockStatus = .idle
    @Published private(set) var systemFocusAuthorizationStatus: INFocusStatusAuthorizationStatus = .notDetermined
    @Published private(set) var focusStatusAuthorizationRequestPending = false
    @Published private(set) var systemFocusEnabled = false

    private let sessionStore: FocusSessionStore
    private let settingsStore: FocusSettingsStore
    private let activeStore: ActiveFocusStore
    private var lifecycle = FocusSessionLifecycle()
    private var tickTask: Task<Void, Never>?
    private let completionFeedbackPlayer = CompletionFeedbackPlayer()
    private let assessmentController = AssessmentSessionController()
    private var useInAppOnlyForCurrentSession = false

    init(
        sessionStore: FocusSessionStore = .init(fileURL: FocusClockAppModel.defaultURL("sessions.json")),
        settingsStore: FocusSettingsStore = .init(fileURL: FocusClockAppModel.defaultURL("settings.json")),
        activeStore: ActiveFocusStore = .init(fileURL: FocusClockAppModel.defaultURL("active.json"))
    ) {
        self.sessionStore = sessionStore
        self.settingsStore = settingsStore
        self.activeStore = activeStore

        let isUITestReset = ProcessInfo.processInfo.arguments.contains("--ui-test-reset")
        if isUITestReset {
            try? activeStore.clear()
            try? sessionStore.save([])
            try? settingsStore.save(FocusSettings())
            try? FileManager.default.removeItem(at: FocusClockAppModel.defaultURL("background.jpg"))
        }
        if ProcessInfo.processInfo.arguments.contains("--ui-test-fixture") {
            try? sessionStore.save(Self.uiTestFixtureSessions(now: Date()))
        }

        let loadedSettings = (try? settingsStore.loadAndMigrate()) ?? FocusSettings()
        settings = loadedSettings
        selectedDurationMinutes = loadedSettings.defaultDurationMinutes
        selectedDurationRemainderSeconds = loadedSettings.defaultDurationSeconds % 60
        selectedMode = loadedSettings.defaultMode
        if ProcessInfo.processInfo.arguments.contains("--ui-test-short-session") {
            selectedDurationMinutes = 0
            selectedDurationRemainderSeconds = 2
        }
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
        assessmentController.onEvent = { [weak self] event in
            self?.handleAssessmentEvent(event)
        }
        refreshProtectionStatus()
        if let identifier = loadedSettings.customLivePhotoAssetIdentifier {
            restoreLivePhoto(identifier: identifier)
        }
        restoreActiveSession()
    }

    deinit {
        tickTask?.cancel()
    }

    var text: AppText { AppText(language: settings.language) }

    var isFocusing: Bool { activeSession != nil }

    var selectedDurationTotalSeconds: Int {
        selectedDurationMinutes * 60 + selectedDurationRemainderSeconds
    }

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

    var activeProtectionState: FocusProtectionState {
        FocusProtectionPolicy.state(
            for: activeMode,
            assessmentSessionActive: assessmentLockStatus == .active,
            systemFocusEnabled: systemFocusEnabled
        )
    }

    var activeQuote: String? {
        activeSession?.quote ?? quoteText
    }

    var hasCustomBackground: Bool {
        FocusBackgroundPolicy.usesCustomBackground(
            imageDataAvailable: customBackgroundData != nil,
            livePhotoAvailable: customLivePhoto != nil
        )
    }

    var selectedBackgroundTitle: String {
        hasCustomBackground ? text.customBackground : text.backgroundTitle(settings.background)
    }

    var savedQuoteCandidate: QuoteCandidate? {
        guard settings.customQuoteIsVerified,
              let quote = settings.customQuote,
              let source = settings.customQuoteSource else {
            return nil
        }
        return QuoteCandidate(
            text: quote,
            source: source,
            language: settings.language,
            isVerified: true,
            isSafe: true
        )
    }

    func startFocus() {
        guard activeSession == nil, completionNotice == nil else { return }
        if FocusProtectionPolicy.needsUserAction(
            for: selectedMode,
            state: FocusProtectionPolicy.state(
                for: selectedMode,
                assessmentSessionActive: assessmentLockStatus == .active,
                systemFocusEnabled: systemFocusEnabled
            )
        ) {
            showProtectionPreflight = true
            return
        }
        useInAppOnlyForCurrentSession = false
        beginFocus()
    }

    func continueInAppFocus() {
        showProtectionPreflight = false
        useInAppOnlyForCurrentSession = true
        beginFocus(mode: .quietMode)
    }

    func startProtectedFocus() {
        showProtectionPreflight = false
        useInAppOnlyForCurrentSession = false

        if assessmentLockStatus == .active {
            completeProtectedFocusStart(assessmentSessionBegan: true)
            return
        }

        guard FocusProtectionPolicy.shouldRequestAssessmentSession(
            for: selectedMode,
            currentlyActive: false
        ) else {
            showProtectionGuide = true
            return
        }

        assessmentLockStatus = .requesting
        showProtectionGuide = true
        assessmentController.begin()
    }

    func openProtectionGuide() {
        showProtectionPreflight = false
        showProtectionGuide = true
    }

    private func beginFocus(mode: FocusMode? = nil) {
        guard activeSession == nil else { return }
        let sessionID = UUID()
        let startedAt = Date()
        let duration = TimeInterval(selectedDurationTotalSeconds)
        let sessionMode = mode ?? selectedMode
        guard lifecycle.start(
            id: sessionID,
            at: startedAt,
            plannedDuration: duration,
            mode: sessionMode,
            quote: quoteText.isEmpty ? nil : quoteText
        ) else { return }
        activeSession = ActiveSession(
            startedAt: startedAt,
            plannedDuration: duration,
            mode: sessionMode,
            background: settings.background,
            backgroundData: customBackgroundData,
            livePhoto: customLivePhoto,
            quote: quoteText.isEmpty ? nil : quoteText
        )
        try? activeStore.save(ActiveFocusSnapshot(
            id: sessionID,
            startedAt: startedAt,
            plannedDuration: duration,
            mode: sessionMode,
            background: settings.background,
            quote: quoteText.isEmpty ? nil : quoteText,
            customLivePhotoAssetIdentifier: settings.customLivePhotoAssetIdentifier,
            userChoseInAppOnly: useInAppOnlyForCurrentSession
        ))
        now = startedAt
        page = .focus
        showEndConfirmation = false
        startTicking()
    }

    private func completeProtectedFocusStart(assessmentSessionBegan: Bool) {
        guard FocusProtectionPolicy.canBeginProtectedFocus(
            for: selectedMode,
            assessmentSessionBegan: assessmentSessionBegan
        ) else {
            showProtectionGuide = true
            return
        }
        showProtectionGuide = false
        beginFocus()
    }

    func requestEndFocus() {
        guard activeSession != nil else { return }
        showEndConfirmation = true
    }

    func continueFocus() {
        showEndConfirmation = false
    }

    func endFocus() {
        finish(status: .interrupted, interruptionReason: .endedEarly)
    }

    func handleAppEnteredBackground() {
        guard let reason = FocusInterruptionPolicy.reasonWhenEnteringBackground(
            isFocusing: isFocusing
        ) else { return }
        finish(status: .interrupted, interruptionReason: reason)
    }

    func dismissCompletionNotice() {
        completionNotice = nil
    }

    func updateSettings(_ update: (inout FocusSettings) -> Void) {
        let previousLanguage = settings.language
        let previousDuration = settings.defaultDurationSeconds
        update(&settings)
        if settings.defaultDurationSeconds != previousDuration {
            selectedDurationMinutes = settings.defaultDurationMinutes
            selectedDurationRemainderSeconds = settings.defaultDurationSeconds % 60
        }
        selectedMode = settings.defaultMode
        quoteText = settings.customQuote
            ?? QuoteLibrary.suggestion(for: settings.language)?.text
            ?? quoteText
        if settings.language != previousLanguage {
            aiSuggestionText = FocusClockIntelligence.fallbackSuggestion(
                stats: summary(for: analysisRange),
                language: settings.language
            )
        }
        try? settingsStore.save(settings)
    }

    func saveSettings() {
        try? settingsStore.save(settings)
    }

    func resetSettings() {
        let resetPlan = FocusSettingsResetPlan()
        settings = resetPlan.settings
        selectedDurationMinutes = settings.defaultDurationMinutes
        selectedDurationRemainderSeconds = 0
        selectedMode = settings.defaultMode
        quoteText = QuoteLibrary.suggestion(for: settings.language)?.text ?? "The quiet mind sees the next step."
        aiSuggestionText = FocusClockIntelligence.fallbackSuggestion(
            stats: summary(for: analysisRange),
            language: settings.language
        )
        if resetPlan.removesCustomAssets {
            customBackgroundData = nil
            customLivePhoto = nil
            try? FileManager.default.removeItem(at: FocusClockAppModel.defaultURL("background.jpg"))
        }
        saveSettings()
    }

    func selectDuration(minutes: Int) {
        let normalized = FocusDurationPolicy.normalized(minutes)
        settings.defaultDurationMinutes = normalized
        selectedDurationMinutes = settings.defaultDurationMinutes
        selectedDurationRemainderSeconds = settings.defaultDurationSeconds % 60
        saveSettings()
    }

    func adjustSelectedDuration(_ component: DurationComponent, by delta: Int) {
        let adjusted = selectedDurationTotalSeconds + component.stepSeconds * delta
        let clamped = FocusDurationSecondsPolicy.normalized(adjusted)
        selectedDurationMinutes = clamped / 60
        selectedDurationRemainderSeconds = clamped % 60
        settings.defaultDurationSeconds = clamped
        saveSettings()
    }

    func navigatePage(by delta: Int) {
        let pages = Page.allCases
        guard let index = pages.firstIndex(of: page) else { return }
        let destination = min(max(index + delta, pages.startIndex), pages.index(before: pages.endIndex))
        page = pages[destination]
    }

    func refreshQuote() {
        let candidates = QuoteLibrary.filtered(QuoteLibrary.candidates, language: settings.language)
        guard candidates.isEmpty == false else { return }
        let next = candidates.first { $0.text != quoteText } ?? candidates[0]
        quoteText = next.text
        settings.customQuote = next.text
        settings.customQuoteSource = next.source
        settings.customQuoteIsVerified = true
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

    func generateAIQuoteDraft(query: String? = nil) async -> String? {
        guard !quoteDraftIsGenerating else { return nil }
        quoteDraftIsGenerating = true
        defer { quoteDraftIsGenerating = false }
        return await FocusClockIntelligence.generateQuoteDraft(language: settings.language, query: query)
    }

    func replaceQuote(_ value: String, candidate: QuoteCandidate? = nil) {
        let normalized = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard QuoteLibrary.acceptsCustom(normalized) else { return }
        quoteText = normalized
        settings.customQuote = quoteText
        if let candidate,
           let approved = QuoteLibrary.approvedCandidate(
               matching: normalized,
               among: [candidate],
               language: settings.language
           ) {
            settings.customQuoteSource = approved.source
            settings.customQuoteIsVerified = true
        } else {
            settings.customQuoteSource = nil
            settings.customQuoteIsVerified = false
        }
        saveSettings()
    }

    func saveCustomBackground(_ data: Data) {
        customBackgroundData = data
        customLivePhoto = nil
        settings.customLivePhotoAssetIdentifier = nil
        let url = FocusClockAppModel.defaultURL("background.jpg")
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: url, options: .atomic)
        saveSettings()
    }

    func selectBackground(_ background: FocusBackground) {
        settings.background = background
        clearCustomBackground()
    }

    @discardableResult
    func saveCustomLivePhoto(_ livePhoto: PHLivePhoto, assetIdentifier: String) -> Bool {
        let authorization = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        let hasLibraryAccess = authorization == .authorized || authorization == .limited
        guard LivePhotoPersistencePolicy.canSave(
            assetIdentifier: assetIdentifier,
            libraryReadAccessGranted: hasLibraryAccess
        ), PHAsset.fetchAssets(withLocalIdentifiers: [assetIdentifier], options: nil).firstObject != nil else {
            return false
        }
        customBackgroundData = nil
        customLivePhoto = livePhoto
        settings.customLivePhotoAssetIdentifier = assetIdentifier
        try? FileManager.default.removeItem(at: FocusClockAppModel.defaultURL("background.jpg"))
        saveSettings()
        return true
    }

    func clearCustomBackground() {
        customBackgroundData = nil
        customLivePhoto = nil
        settings.customLivePhotoAssetIdentifier = nil
        saveSettings()
        try? FileManager.default.removeItem(at: FocusClockAppModel.defaultURL("background.jpg"))
    }

    func summary(for range: HistoryRange) -> FocusStats {
        FocusAnalytics(sessions: sessions).summary(for: range, now: now)
    }

    func refreshProtectionStatus() {
        let center = INFocusStatusCenter.default
        systemFocusAuthorizationStatus = center.authorizationStatus
        systemFocusEnabled = center.authorizationStatus == .authorized &&
            (center.focusStatus.isFocused ?? false)
    }

    func requestFocusStatusAuthorization() {
        guard focusStatusAuthorizationRequestPending == false else { return }
        focusStatusAuthorizationRequestPending = true
        INFocusStatusCenter.default.requestAuthorization { [weak self] status in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.focusStatusAuthorizationRequestPending = false
                self.systemFocusAuthorizationStatus = status
                self.refreshProtectionStatus()
            }
        }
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

    private func handleAssessmentEvent(_ event: AssessmentSessionController.Event) {
        switch event {
        case .began:
            assessmentLockStatus = .active
            if activeSession == nil {
                completeProtectedFocusStart(assessmentSessionBegan: true)
            }
        case .failed:
            assessmentLockStatus = .unavailable
            showProtectionGuide = true
            if activeMode == .fullLock, activeSession != nil {
                finish(status: .interrupted, interruptionReason: .protectionInterrupted)
            }
        case .interrupted:
            assessmentLockStatus = .unavailable
            if activeMode == .fullLock, activeSession != nil {
                finish(status: .interrupted, interruptionReason: .protectionInterrupted)
            }
        case .ended:
            assessmentLockStatus = .idle
            if activeMode == .fullLock, activeSession != nil {
                finish(status: .interrupted, interruptionReason: .protectionInterrupted)
            }
        }
    }

    private func finish(
        status: FocusSessionStatus,
        interruptionReason: FocusInterruptionReason? = nil
    ) {
        guard let activeSession else { return }
        let endedAt = Date()
        guard let session = lifecycle.finish(
            at: endedAt,
            status: status,
            interruptionReason: interruptionReason
        ) else { return }
        do {
            try sessionStore.append(session)
        } catch {
            _ = lifecycle.start(
                id: session.id,
                at: activeSession.startedAt,
                plannedDuration: activeSession.plannedDuration,
                mode: activeSession.mode,
                quote: activeSession.quote
            )
            return
        }
        if sessions.contains(where: { $0.id == session.id }) == false {
            sessions.append(session)
        }
        try? activeStore.clear()
        self.activeSession = nil
        showEndConfirmation = false
        tickTask?.cancel()
        tickTask = nil
        now = endedAt
        if session.mode == .fullLock, assessmentLockStatus == .active {
            assessmentLockStatus = .idle
            assessmentController.end()
        }
        useInAppOnlyForCurrentSession = false
        if status == .completed {
            completionNotice = CompletionNotice(
                plannedDuration: session.plannedDuration,
                endedAt: session.endedAt
            )
            if settings.completionSoundEnabled {
                completionFeedbackPlayer.play()
            }
        }
    }

    private static func defaultURL(_ filename: String) -> URL {
        let directory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("FocusClock", isDirectory: true)
        return directory.appendingPathComponent(filename)
    }

    private static func uiTestFixtureSessions(now: Date) -> [FocusSession] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)

        func date(daysAgo: Int, hour: Int, minute: Int) -> Date {
            let day = calendar.date(byAdding: .day, value: -daysAgo, to: today) ?? today
            return day.addingTimeInterval(TimeInterval(hour * 3600 + minute * 60))
        }

        func session(
            startedAt: Date,
            duration: TimeInterval,
            elapsed: TimeInterval,
            mode: FocusMode,
            status: FocusSessionStatus,
            interruptionReason: FocusInterruptionReason? = nil
        ) -> FocusSession {
            return FocusSession(
                startedAt: startedAt,
                endedAt: startedAt.addingTimeInterval(elapsed),
                plannedDuration: duration,
                elapsedDuration: elapsed,
                mode: mode,
                status: status,
                interruptionReason: interruptionReason,
                quote: QuoteLibrary.suggestion(for: .english)?.text
            )
        }

        return [
            session(startedAt: date(daysAgo: 0, hour: 9, minute: 15), duration: 25 * 60, elapsed: 25 * 60, mode: .fullLock, status: .completed),
            session(startedAt: date(daysAgo: 0, hour: 11, minute: 10), duration: 50 * 60, elapsed: 11 * 60, mode: .quietMode, status: .interrupted, interruptionReason: .leftApp),
            session(startedAt: date(daysAgo: 2, hour: 10, minute: 0), duration: 50 * 60, elapsed: 50 * 60, mode: .quietMode, status: .completed),
            session(startedAt: date(daysAgo: 5, hour: 15, minute: 30), duration: 90 * 60, elapsed: 90 * 60, mode: .fullLock, status: .completed)
        ]
    }

    private func restoreLivePhoto(identifier: String) {
        let assets = PHAsset.fetchAssets(withLocalIdentifiers: [identifier], options: nil)
        guard let asset = assets.firstObject else {
            if settings.customLivePhotoAssetIdentifier == identifier {
                settings.customLivePhotoAssetIdentifier = nil
                saveSettings()
            }
            return
        }

        let options = PHLivePhotoRequestOptions()
        options.deliveryMode = .highQualityFormat
        options.isNetworkAccessAllowed = true

        PHImageManager.default().requestLivePhoto(
            for: asset,
            targetSize: CGSize(width: 2048, height: 2048),
            contentMode: .aspectFill,
            options: options
        ) { [weak self] livePhoto, _ in
            guard let livePhoto else { return }
            let box = ModelLivePhotoBox(livePhoto)
            Task { @MainActor [weak self] in
                self?.customLivePhoto = box.value
            }
        }
    }

    private func restoreActiveSession() {
        guard let snapshot = try? activeStore.load() else { return }
        try? activeStore.save(snapshot)

        if let identifier = snapshot.customLivePhotoAssetIdentifier,
           identifier != settings.customLivePhotoAssetIdentifier {
            restoreLivePhoto(identifier: identifier)
        }

        let restoredAt = Date()
        let elapsed = restoredAt.timeIntervalSince(snapshot.startedAt)
        let restoredMode: FocusMode = snapshot.userChoseInAppOnly ? .quietMode : snapshot.mode
        guard snapshot.plannedDuration > 0 else {
            try? activeStore.clear()
            return
        }

        guard lifecycle.start(
            id: snapshot.id,
            at: snapshot.startedAt,
            plannedDuration: snapshot.plannedDuration,
            mode: restoredMode,
            quote: snapshot.quote
        ) else { return }

        if elapsed >= snapshot.plannedDuration {
            if let session = lifecycle.finish(at: restoredAt, status: .completed) {
                do {
                    try sessionStore.append(session)
                } catch {
                    return
                }
                if sessions.contains(where: { $0.id == session.id }) == false {
                    sessions.append(session)
                }
                completionNotice = CompletionNotice(
                    plannedDuration: session.plannedDuration,
                    endedAt: session.endedAt
                )
            }
            try? activeStore.clear()
            now = restoredAt
            return
        }

        activeSession = ActiveSession(
            startedAt: snapshot.startedAt,
            plannedDuration: snapshot.plannedDuration,
            mode: restoredMode,
            background: snapshot.background,
            backgroundData: customBackgroundData,
            livePhoto: customLivePhoto,
            quote: snapshot.quote
        )
        now = restoredAt
        page = .focus
        useInAppOnlyForCurrentSession = snapshot.userChoseInAppOnly
        startTicking()
        if restoredMode == .fullLock {
            assessmentLockStatus = .requesting
            assessmentController.begin()
        }
    }
}

@MainActor
private final class AssessmentSessionController: NSObject, AEAssessmentSessionDelegate {
    enum Event: Sendable {
        case began
        case failed
        case interrupted
        case ended
    }

    var onEvent: ((Event) -> Void)?
    private var session: AEAssessmentSession?

    func begin() {
        guard session == nil else { return }
        let session = AEAssessmentSession(configuration: AEAssessmentConfiguration())
        session.delegate = self
        self.session = session
        session.begin()
    }

    func end() {
        session?.end()
    }

    nonisolated func assessmentSessionDidBegin(_ session: AEAssessmentSession) {
        send(.began)
    }

    nonisolated func assessmentSession(
        _ session: AEAssessmentSession,
        failedToBeginWithError error: any Error
    ) {
        send(.failed, clearSession: true)
    }

    nonisolated func assessmentSession(
        _ session: AEAssessmentSession,
        wasInterruptedWithError error: any Error
    ) {
        send(.interrupted, clearSession: true)
    }

    nonisolated func assessmentSessionDidEnd(_ session: AEAssessmentSession) {
        send(.ended, clearSession: true)
    }

    nonisolated private func send(_ event: Event, clearSession: Bool = false) {
        Task { @MainActor [weak self] in
            guard let self else { return }
            if clearSession {
                self.session = nil
            }
            self.onEvent?(event)
        }
    }
}

@MainActor
private final class CompletionFeedbackPlayer {
    private var player: AVAudioPlayer?

    func play() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)

        do {
            let audioSession = AVAudioSession.sharedInstance()
            try audioSession.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
            try audioSession.setActive(true)

            let player = try AVAudioPlayer(data: Self.chimeData)
            player.volume = 0.72
            player.prepareToPlay()
            player.play()
            self.player = player
        } catch {
            player = nil
        }
    }

    private static let chimeData: Data = {
        let sampleRate: UInt32 = 44_100
        let duration = 0.9
        let frameCount = Int(Double(sampleRate) * duration)
        let bytesPerSample: UInt16 = 2
        let dataSize = UInt32(frameCount) * UInt32(bytesPerSample)

        var data = Data()
        data.append(contentsOf: "RIFF".utf8)
        append(UInt32(36) + dataSize, to: &data)
        data.append(contentsOf: "WAVE".utf8)
        data.append(contentsOf: "fmt ".utf8)
        append(UInt32(16), to: &data)
        append(UInt16(1), to: &data)
        append(UInt16(1), to: &data)
        append(sampleRate, to: &data)
        append(sampleRate * UInt32(bytesPerSample), to: &data)
        append(bytesPerSample, to: &data)
        append(UInt16(16), to: &data)
        data.append(contentsOf: "data".utf8)
        append(dataSize, to: &data)

        for frame in 0..<frameCount {
            let time = Double(frame) / Double(sampleRate)
            let first = tone(time: time, start: 0, duration: 0.44, frequency: 659.25)
            let second = tone(time: time, start: 0.25, duration: 0.62, frequency: 987.77)
            let sample = max(-1, min(1, first + second))
            append(Int16(sample * Double(Int16.max)), to: &data)
        }
        return data
    }()

    private static func tone(
        time: Double,
        start: Double,
        duration: Double,
        frequency: Double
    ) -> Double {
        let localTime = time - start
        guard localTime >= 0, localTime <= duration else { return 0 }
        let attack = min(1, localTime / 0.025)
        let release = pow(max(0, 1 - localTime / duration), 2.2)
        return sin(2 * .pi * frequency * localTime) * attack * release * 0.16
    }

    private static func append<T: FixedWidthInteger>(_ value: T, to data: inout Data) {
        var littleEndian = value.littleEndian
        withUnsafeBytes(of: &littleEndian) { bytes in
            data.append(contentsOf: bytes)
        }
    }
}

private final class ModelLivePhotoBox: @unchecked Sendable {
    let value: PHLivePhoto

    init(_ value: PHLivePhoto) {
        self.value = value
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
    var interruptionReasons: String { language == .chinese ? "中断原因" : "Interruption reasons" }
    var leftApp: String { language == .chinese ? "离开 App" : "Left app" }
    var endedEarly: String { language == .chinese ? "主动结束" : "Ended early" }
    var restrictedAppAttempt: String {
        language == .chinese ? "受限应用尝试" : "Restricted app attempts"
    }
    var protectionInterrupted: String {
        language == .chinese ? "系统保护中断" : "System protection ended"
    }
    var earlierInterruption: String {
        language == .chinese ? "较早记录（未分类）" : "Earlier record (unclassified)"
    }
    var focused: String { language == .chinese ? "专注时长" : "focused" }
    var focusTime: String { language == .chinese ? "专注时间" : "Focus time" }
    var noSessions: String { language == .chinese ? "还没有专注记录" : "No focus sessions yet" }
    var noSessionsHint: String { language == .chinese ? "完成一次专注后，这里会自动保存。" : "Complete a focus session and it will appear here." }
    var completedVsInterrupted: String { language == .chinese ? "完成与中断" : "Completed vs Interrupted" }
    var modeComparison: String { language == .chinese ? "锁定模式比较" : "Lock mode comparison" }
    var periodComparison: String { language == .chinese ? "与上一周期相比" : "Compared with previous period" }
    var sessionDetail: String { language == .chinese ? "专注详情" : "Session details" }
    var startedAt: String { language == .chinese ? "开始时间" : "Started" }
    var endedAt: String { language == .chinese ? "结束时间" : "Ended" }
    var plannedDuration: String { language == .chinese ? "计划时长" : "Planned" }
    var actualDuration: String { language == .chinese ? "实际时长" : "Actual" }
    var mode: String { language == .chinese ? "模式" : "Mode" }
    var aiReady: String { language == .chinese ? "AI 建议" : "AI insight" }
    var aiRefresh: String { language == .chinese ? "刷新 AI 建议" : "Refresh AI suggestion" }
    var aiGenerating: String { language == .chinese ? "正在生成…" : "Generating…" }
    var whySuggestion: String { language == .chinese ? "为什么这样建议？" : "Why this suggestion?" }
    var completedWord: String { language == .chinese ? "完成" : "completed" }
    var activityLess: String { language == .chinese ? "少" : "Less" }
    var activityMore: String { language == .chinese ? "多" : "More" }
    var focusGuidance: String {
        language == .chinese ? "今天适合一次完整的深度专注。" : "Today is a good day for a deep block."
    }
    var aiUnavailable: String {
        language == .chinese ? "Apple Intelligence 当前不可用，显示本地建议。" : "Apple Intelligence is unavailable; showing local guidance."
    }
    var aiDisabled: String { language == .chinese ? "AI 建议已关闭。" : "AI suggestions are off." }
    var firstSessionInsight: String {
        language == .chinese ? "完成一次专注后，这里会显示你的节奏。" : "Complete a session to reveal your focus pattern."
    }
    var firstSessionDetail: String {
        language == .chinese ? "你的专属建议会出现在这里。" : "Your personal suggestion will appear here."
    }
    var minuteShort: String { language == .chinese ? "分钟" : "min" }
    var quoteValidationError: String {
        language == .chinese ? "请保持单行、少于 120 个字符，并移除链接。" : "Use one line, keep it under 120 characters, and remove links."
    }
    var aiDraftReview: String {
        language == .chinese ? "AI 草稿——保存前请自行确认。" : "AI draft — review it before saving."
    }
    var customLivePhotoSelected: String {
        language == .chinese ? "已选择自定义 Live Photo" : "Custom Live Photo selected"
    }
    var customBackground: String { language == .chinese ? "自定义背景" : "Custom background" }
    var assessmentLock: String { language == .chinese ? "Assessment 锁定" : "Assessment Lock" }
    var systemFocus: String { language == .chinese ? "系统 Focus" : "System Focus" }
    var requestFocusStatusAccess: String {
        language == .chinese ? "允许读取系统 Focus 状态" : "Allow System Focus status access"
    }
    var enabled: String { language == .chinese ? "已开启" : "Enabled" }
    var notEnabled: String { language == .chinese ? "未开启" : "Not enabled" }
    var systemProtection: String { language == .chinese ? "系统保护" : "System protection" }
    var systemProtectionDone: String { language == .chinese ? "完成" : "Done" }
    var weekdays: [String] {
        language == .chinese ? ["一", "二", "三", "四", "五", "六", "日"] : ["M", "T", "W", "T", "F", "S", "S"]
    }
    var activitySlots: [String] {
        language == .chinese ? ["06 点", "12 点", "18 点", "24 点"] : ["6 AM", "12 PM", "6 PM", "12 AM"]
    }

    func minuteValue(_ value: Int) -> String {
        language == .chinese ? "\(value) 分钟" : "\(value) min"
    }

    func durationSuggestion(_ minutes: Int) -> String {
        if minutes >= 90 { return focusGuidance }
        return language == .chinese
            ? "用 \(minutes) 分钟建立专注惯性。"
            : "Focus for \(minutes) minutes to build momentum."
    }

    func durationValue(_ seconds: Int) -> String {
        if seconds < 60 {
            return language == .chinese ? "\(seconds) 秒" : "\(seconds) sec"
        }
        let minutes = seconds / 60
        if minutes >= 60 {
            return language == .chinese
                ? "\(minutes / 60) 小时 \(minutes % 60) 分钟"
                : "\(minutes / 60)h \(minutes % 60)m"
        }
        return minuteValue(minutes)
    }

    func completionRateValue(_ value: Double) -> String {
        let percentage = Int((value * 100).rounded())
        return language == .chinese ? "完成率 \(percentage)%" : "\(percentage)% complete"
    }

    func modeTitle(_ mode: FocusMode) -> String {
        switch mode {
        case .fullLock: fullLock
        case .quietMode: quietMode
        }
    }

    func interruptionReasonTitle(_ reason: FocusInterruptionReason) -> String {
        switch reason {
        case .leftApp: leftApp
        case .endedEarly: endedEarly
        case .restrictedAppAttempt: restrictedAppAttempt
        case .protectionInterrupted: protectionInterrupted
        }
    }

    func backgroundTitle(_ background: FocusBackground) -> String {
        switch background {
        case .coast: language == .chinese ? "海岸" : "Coast"
        case .forest: language == .chinese ? "森林" : "Forest"
        case .sunrise: language == .chinese ? "日出" : "Sunrise"
        case .charcoal: language == .chinese ? "炭黑" : "Charcoal"
        }
    }

    func aiAvailability(_ availability: FocusIntelligenceAvailability) -> String {
        switch availability {
        case .available:
            return language == .chinese ? "Apple Intelligence 可用" : "Apple Intelligence ready"
        case .unavailable:
            return aiUnavailable
        }
    }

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
    var customDuration: String { language == .chinese ? "选择其他时长" : "Choose another duration" }
    var fullLock: String { language == .chinese ? "完全锁定" : "Full Lock" }
    var quietMode: String { language == .chinese ? "安静模式" : "Quiet Mode" }
    var startFocus: String { language == .chinese ? "开始专注" : "Start Focus" }
    var protectionPreflightTitle: String { language == .chinese ? "先设置系统保护" : "Set up system protection" }
    var protectionPreflightDetail: String {
        language == .chinese
            ? "完全锁定会请求 Apple Assessment Session；系统确认成功后才开始倒计时。"
            : "Full Lock requests an Apple Assessment Session; the countdown starts only after system confirmation."
    }
    var openProtectionGuide: String { language == .chinese ? "打开保护设置" : "Open protection settings" }
    var continueInApp: String { language == .chinese ? "仅在 App 内继续" : "Continue in app only" }
    var cancel: String { language == .chinese ? "取消" : "Cancel" }
    var endFocus: String { language == .chinese ? "结束专注？" : "End focus?" }
    var continueFocus: String { language == .chinese ? "继续专注" : "Continue focus" }
    var endSession: String { language == .chinese ? "结束本次专注" : "End session" }
    var interruptedNotice: String {
        language == .chinese ? "本次专注将被记录为中断。" : "This session will be saved as interrupted."
    }
    var stayPresent: String { language == .chinese ? "保持当下。" : "Stay present." }
    func sessionTiming(startedAt: Date, endingAt: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        let start = formatter.string(from: startedAt)
        let end = formatter.string(from: endingAt)
        return language == .chinese ? "开始 \(start) · 结束 \(end)" : "Started \(start) · Ends \(end)"
    }
    var inAppLock: String { language == .chinese ? "应用内锁定" : "In-app lock" }
    var systemFocusActive: String { language == .chinese ? "系统 Focus 已开启" : "System Focus active" }
    func protectionStateTitle(_ state: FocusProtectionState) -> String {
        switch state {
        case .fullyProtected:
            assessmentLock
        case .systemFocus:
            systemFocusActive
        case .inApp:
            inAppLock
        }
    }
    func protectionWarning(_ state: FocusProtectionState) -> String {
        switch state {
        case .fullyProtected:
            ""
        case .systemFocus:
            language == .chinese ? "系统 Focus 已开启，但当前不是 Assessment Lock。" : "System Focus is active, but Assessment Lock is not."
        case .inApp:
            language == .chinese ? "当前仅为应用内专注，没有系统级锁定。" : "This is in-app focus only, without a system-level lock."
        }
    }
    var systemCapabilityTitle: String { language == .chinese ? "系统通知控制" : "System notification control" }
    var systemCapabilityDetail: String {
        language == .chinese
            ? "只有获得 Apple Assessment 授权的签名版本才能执行系统级锁定；安静模式的通知仍由系统 Focus 控制。"
            : "Only a build with Apple Assessment authorization can enforce a system-level lock; System Focus still controls Quiet Mode notifications."
    }
    var focusActivity: String { language == .chinese ? "专注活跃度" : "Focus activity" }
    var aiInsight: String { language == .chinese ? "AI 洞察" : "AI insight" }
    var quoteStudio: String { language == .chinese ? "名言工作室" : "Quote studio" }
    var quoteStudioSubtitle: String { language == .chinese ? "选择专注时显示的内容。" : "Choose what appears during focus." }
    var curatedQuotes: String { language == .chinese ? "已审核内容" : "Approved quotes" }
    var quoteSource: String { language == .chinese ? "来源" : "Source" }
    var searchQuotes: String { language == .chinese ? "搜索已审核内容" : "Search approved quotes" }
    var noQuoteResults: String { language == .chinese ? "没有匹配内容。" : "No matching quotes." }
    var aiCurated: String { language == .chinese ? "AI 筛选" : "AI curated" }
    var attributionChecked: String { language == .chinese ? "内容已审核" : "Approved for use" }
    var userEdited: String { language == .chinese ? "用户已编辑" : "User edited" }
    var verifiedQuoteDetail: String { language == .chinese ? "这条内容已通过安全与格式筛选。" : "This quote passed safety and format checks before use." }
    var userQuoteDetail: String { language == .chinese ? "保存后将按你的文字原样显示。" : "Custom text will be shown exactly as you save it." }
    var copyQuote: String { language == .chinese ? "复制名言" : "Copy quote" }
    var copied: String { language == .chinese ? "已复制" : "Copied" }
    var saveEdit: String { language == .chinese ? "保存修改" : "Save edit" }
    var refreshSuggestions: String { language == .chinese ? "刷新建议" : "Refresh suggestions" }
    var generateAIDraft: String { language == .chinese ? "生成 AI 草稿" : "Generate AI draft" }
    var generatingAIDraft: String { language == .chinese ? "正在生成 AI 草稿…" : "Generating AI draft…" }
    var generateAIThemeDraft: String { language == .chinese ? "用 Apple Intelligence 生成主题草稿" : "Generate an Apple Intelligence draft" }
    var curationRules: String { language == .chinese ? "筛选规则" : "Curation rules" }
    var preferVerified: String { language == .chinese ? "优先可信来源" : "Prefer verified sources" }
    var excludeHarmful: String { language == .chinese ? "排除有害内容" : "Exclude harmful content" }
    var keepConcise: String { language == .chinese ? "保持简短" : "Keep it concise" }
    var backgroundSubtitle: String { language == .chinese ? "选择环境，保持专注。" : "Choose a calm scene for your focus session." }
    var customPhotoSelected: String { language == .chinese ? "已选择自定义照片" : "Custom photo selected" }
    var remove: String { language == .chinese ? "移除" : "Remove" }
    var chooseFromPhotos: String { language == .chinese ? "从照片选择" : "Choose from Photos" }
    var chooseLivePhoto: String { language == .chinese ? "选择 Live Photo" : "Choose a Live Photo" }
    var livePhotoAccessTitle: String { language == .chinese ? "需要照片访问权限" : "Photos access required" }
    var livePhotoAccessDetail: String {
        language == .chinese
            ? "为了在 App 重启后继续恢复这张 Live Photo，请允许访问所选照片。"
            : "Allow access to the selected photo so FocusClock can restore this Live Photo after relaunch."
    }
    var openSettings: String { language == .chinese ? "打开设置" : "Open Settings" }
    var motionOn: String { language == .chinese ? "动态效果" : "Motion on" }
    var done: String { language == .chinese ? "完成" : "Done" }
}
