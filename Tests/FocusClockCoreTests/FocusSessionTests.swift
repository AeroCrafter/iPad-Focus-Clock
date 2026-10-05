import Foundation
import Testing
@testable import FocusClockCore

@Test("dashboard adapts when a window cannot fit the landscape layout")
func dashboardLayoutAdaptsToWindowWidth() {
    #expect(DashboardLayoutPolicy.presentation(forWidth: 834) == .compact)
    #expect(DashboardLayoutPolicy.presentation(forWidth: 1_024) == .compact)
    #expect(DashboardLayoutPolicy.presentation(forWidth: 1_180) == .regular)
}

@Test("completed sessions contribute planned focus time")
func completedSessionContributesToStats() {
    let session = FocusSession(
        startedAt: Date(timeIntervalSince1970: 100),
        endedAt: Date(timeIntervalSince1970: 3_100),
        plannedDuration: 3_000,
        elapsedDuration: 3_000,
        mode: .fullLock,
        status: .completed,
        quote: "The quiet mind sees the next step."
    )

    let stats = FocusAnalytics(sessions: [session]).summary(for: .all)

    #expect(stats.completedCount == 1)
    #expect(stats.interruptedCount == 0)
    #expect(stats.focusedSeconds == 3_000)
}

@Test("interrupted sessions are counted without inflating completed focus")
func interruptedSessionDoesNotBecomeCompleted() {
    let session = FocusSession(
        startedAt: Date(timeIntervalSince1970: 100),
        endedAt: Date(timeIntervalSince1970: 1_100),
        plannedDuration: 3_000,
        elapsedDuration: 1_000,
        mode: .quietMode,
        status: .interrupted,
        quote: nil
    )

    let stats = FocusAnalytics(sessions: [session]).summary(for: .all)

    #expect(stats.completedCount == 0)
    #expect(stats.interruptedCount == 1)
    #expect(stats.focusedSeconds == 1_000)
}

@Test("mode summary compares counts and focus time by lock mode")
func modeSummaryComparesLockModes() {
    let sessions = [
        FocusSession(
            startedAt: Date(timeIntervalSince1970: 100),
            endedAt: Date(timeIntervalSince1970: 1_600),
            plannedDuration: 1_500,
            elapsedDuration: 1_500,
            mode: .fullLock,
            status: .completed,
            quote: nil
        ),
        FocusSession(
            startedAt: Date(timeIntervalSince1970: 2_000),
            endedAt: Date(timeIntervalSince1970: 2_600),
            plannedDuration: 1_500,
            elapsedDuration: 600,
            mode: .quietMode,
            status: .interrupted,
            quote: nil
        )
    ]

    let summary = FocusAnalytics(sessions: sessions).modeSummary(for: .all)

    #expect(summary.first(where: { $0.mode == .fullLock })?.sessionCount == 1)
    #expect(summary.first(where: { $0.mode == .fullLock })?.focusedSeconds == 1_500)
    #expect(summary.first(where: { $0.mode == .quietMode })?.interruptedCount == 1)
    #expect(summary.first(where: { $0.mode == .quietMode })?.focusedSeconds == 600)
}

@Test("mode stats expose completion rate for comparison")
func modeStatsExposeCompletionRate() {
    let fullLock = FocusModeStats(
        mode: .fullLock,
        completedCount: 3,
        interruptedCount: 1,
        focusedSeconds: 3_600
    )

    #expect(fullLock.completionRate == 0.75)
}

@Test("period comparison measures the previous calendar week")
func periodComparisonMeasuresPreviousWeek() {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    let today = calendar.startOfDay(for: now)

    func session(daysAgo: Int, elapsed: TimeInterval, status: FocusSessionStatus) -> FocusSession {
        let startedAt = calendar.date(byAdding: .day, value: -daysAgo, to: today)!.addingTimeInterval(3_600)
        return FocusSession(
            startedAt: startedAt,
            endedAt: startedAt.addingTimeInterval(elapsed),
            plannedDuration: 1_500,
            elapsedDuration: elapsed,
            mode: .fullLock,
            status: status,
            quote: nil
        )
    }

    let comparison = FocusAnalytics(sessions: [
        session(daysAgo: 1, elapsed: 1_500, status: .completed),
        session(daysAgo: 8, elapsed: 600, status: .interrupted)
    ]).comparison(for: .week, now: now, calendar: calendar)

    #expect(comparison.current.completedCount == 1)
    #expect(comparison.previous.interruptedCount == 1)
    #expect(comparison.focusedSecondsDelta == 900)
    #expect(comparison.completedCountDelta == 1)
    #expect(comparison.interruptedCountDelta == -1)
    #expect(comparison.completionRateDelta == 1)
}

@Test("duration policy supports bounded five-minute custom steps")
func durationPolicySupportsCustomSteps() {
    #expect(FocusDurationPolicy.options.first == 5)
    #expect(FocusDurationPolicy.options.last == 180)
    #expect(FocusDurationPolicy.options.contains(35))
    #expect(FocusDurationPolicy.normalized(37) == 35)
    #expect(FocusDurationPolicy.normalized(2) == 5)
    #expect(FocusDurationPolicy.normalized(183) == 180)
}

@Test("background policy recognizes either custom photo source")
func backgroundPolicyRecognizesCustomSources() {
    #expect(FocusBackgroundPolicy.usesCustomBackground(
        imageDataAvailable: true,
        livePhotoAvailable: false
    ))
    #expect(FocusBackgroundPolicy.usesCustomBackground(
        imageDataAvailable: false,
        livePhotoAvailable: true
    ))
    #expect(!FocusBackgroundPolicy.usesCustomBackground(
        imageDataAvailable: false,
        livePhotoAvailable: false
    ))
}

@Test("live photo persistence requires library access and an asset identifier")
func livePhotoPersistenceRequiresRestorableAsset() {
    #expect(LivePhotoPersistencePolicy.canSave(
        assetIdentifier: "asset-id",
        libraryReadAccessGranted: true
    ))
    #expect(!LivePhotoPersistencePolicy.canSave(
        assetIdentifier: nil,
        libraryReadAccessGranted: true
    ))
    #expect(!LivePhotoPersistencePolicy.canSave(
        assetIdentifier: "asset-id",
        libraryReadAccessGranted: false
    ))
}

@Test("live photo playback reacts only to meaningful state changes")
func livePhotoPlaybackPolicyAvoidsTimerRestarts() {
    #expect(LivePhotoPlaybackPolicy.action(
        livePhotoChanged: true,
        motionEnabled: true,
        wasMotionEnabled: false
    ) == .start)
    #expect(LivePhotoPlaybackPolicy.action(
        livePhotoChanged: false,
        motionEnabled: true,
        wasMotionEnabled: true
    ) == .none)
    #expect(LivePhotoPlaybackPolicy.action(
        livePhotoChanged: false,
        motionEnabled: false,
        wasMotionEnabled: true
    ) == .stop)
    #expect(LivePhotoPlaybackPolicy.action(
        livePhotoChanged: false,
        motionEnabled: true,
        wasMotionEnabled: false
    ) == .start)
}

@Test("timer reaches completion exactly once")
func timerCompletesAtZero() {
    var timer = FocusTimerEngine(duration: 120)
    timer.start()

    #expect(timer.advance(by: 119) == false)
    #expect(timer.remainingSeconds == 1)
    #expect(timer.advance(by: 1) == true)
    #expect(timer.remainingSeconds == 0)
    #expect(timer.isRunning == false)
    #expect(timer.advance(by: 1) == false)
}

@Test("quote library keeps only verified concise English quotes")
func quoteLibraryFiltersCandidates() {
    let quotes = QuoteLibrary.candidates.filter {
        $0.language == .english
    }

    let filtered = QuoteLibrary.filtered(quotes, language: .english)

    #expect(filtered.isEmpty == false)
    #expect(filtered.allSatisfy { $0.isVerified && $0.isSafe && $0.text.count <= 120 })
    #expect(filtered.allSatisfy { $0.source?.isEmpty == false })
}

@Test("quote filtering rejects candidates mislabeled as another language")
func quoteFilteringRejectsMislabeledLanguage() {
    let candidates = [
        QuoteCandidate(
            text: "This is not Chinese.",
            source: "Reviewed source",
            language: .chinese,
            isVerified: true,
            isSafe: true
        ),
        QuoteCandidate(
            text: "让注意力回到当下。",
            source: "Reviewed source",
            language: .chinese,
            isVerified: true,
            isSafe: true
        )
    ]

    let filtered = QuoteLibrary.filtered(candidates, language: .chinese)

    #expect(filtered.map(\.text) == ["让注意力回到当下。"])
    #expect(QuoteLibrary.matchesLanguage("Stay present.", language: .english))
    #expect(!QuoteLibrary.matchesLanguage("保持当下。", language: .english))
}

@Test("session store round trips sessions")
func sessionStoreRoundTripsSessions() throws {
    let url = FileManager.default.temporaryDirectory
        .appendingPathComponent("focus-clock-\(UUID().uuidString).json")
    defer { try? FileManager.default.removeItem(at: url) }

    let session = FocusSession(
        startedAt: Date(timeIntervalSince1970: 100),
        endedAt: Date(timeIntervalSince1970: 200),
        plannedDuration: 120,
        elapsedDuration: 100,
        mode: .fullLock,
        status: .interrupted,
        quote: "Keep going."
    )

    let store = FocusSessionStore(fileURL: url)
    try store.save([session])

    #expect(try store.load() == [session])
}

@Test("session store recovers history from its atomic backup")
func sessionStoreRecoversFromBackup() throws {
    let url = FileManager.default.temporaryDirectory
        .appendingPathComponent("focus-clock-recovery-\(UUID().uuidString).json")
    let backupURL = url.appendingPathExtension("backup")
    defer {
        try? FileManager.default.removeItem(at: url)
        try? FileManager.default.removeItem(at: backupURL)
    }

    let session = FocusSession(
        startedAt: Date(timeIntervalSince1970: 1_000),
        endedAt: Date(timeIntervalSince1970: 1_060),
        plannedDuration: 60,
        elapsedDuration: 60,
        mode: .quietMode,
        status: .completed,
        quote: nil
    )
    let store = FocusSessionStore(fileURL: url)
    try store.save([session])
    try FileManager.default.removeItem(at: backupURL)

    #expect(try store.load() == [session])
    #expect(FileManager.default.fileExists(atPath: backupURL.path))

    try Data("not-json".utf8).write(to: url, options: .atomic)

    #expect(try store.load() == [session])
}

@Test("session store appends each focus identifier only once")
func sessionStoreDeduplicatesAppend() throws {
    let url = FileManager.default.temporaryDirectory
        .appendingPathComponent("focus-clock-deduplicate-\(UUID().uuidString).json")
    let backupURL = url.appendingPathExtension("backup")
    defer {
        try? FileManager.default.removeItem(at: url)
        try? FileManager.default.removeItem(at: backupURL)
    }

    let id = UUID()
    let session = FocusSession(
        id: id,
        startedAt: Date(timeIntervalSince1970: 2_000),
        endedAt: Date(timeIntervalSince1970: 2_060),
        plannedDuration: 60,
        elapsedDuration: 60,
        mode: .quietMode,
        status: .completed,
        quote: nil
    )
    let store = FocusSessionStore(fileURL: url)

    try store.append(session)
    try store.append(session)

    #expect(try store.load().map(\.id) == [id])
}

@Test("settings store round trips language and focus defaults")
func settingsStoreRoundTripsPreferences() throws {
    let url = FileManager.default.temporaryDirectory
        .appendingPathComponent("focus-clock-settings-\(UUID().uuidString).json")
    defer { try? FileManager.default.removeItem(at: url) }

    let settings = FocusSettings(
        language: .chinese,
        defaultDurationMinutes: 90,
        defaultDurationSeconds: 5_461,
        defaultMode: .quietMode,
        background: .sunrise,
        keepScreenAwake: false,
        completionSoundEnabled: false,
        aiSuggestions: false,
        motionEnabled: false,
        customQuote: "专注来自一次安静的选择。",
        customLivePhotoAssetIdentifier: "asset-id",
        customQuoteSource: "Focus Clock editorial",
        customQuoteIsVerified: true
    )
    let store = FocusSettingsStore(fileURL: url)
    try store.save(settings)

    let loaded = try store.load()
    #expect(loaded == settings)
    #expect(loaded.defaultDurationSeconds == 5_461)
    #expect(loaded.completionSoundEnabled == false)
    #expect(loaded.customQuoteSource == "Focus Clock editorial")
    #expect(loaded.customQuoteIsVerified)
}

@Test("settings store restores preferences from backup")
func settingsStoreRestoresFromBackup() throws {
    let url = FileManager.default.temporaryDirectory
        .appendingPathComponent("focus-clock-settings-recovery-\(UUID().uuidString).json")
    let backupURL = url.appendingPathExtension("backup")
    defer {
        try? FileManager.default.removeItem(at: url)
        try? FileManager.default.removeItem(at: backupURL)
    }

    let settings = FocusSettings(
        language: .chinese,
        defaultDurationMinutes: 90,
        defaultMode: .quietMode,
        customQuote: "让注意力回到当下。",
        customLivePhotoAssetIdentifier: "live-asset"
    )
    let store = FocusSettingsStore(fileURL: url)
    try store.save(settings)
    try FileManager.default.removeItem(at: backupURL)

    #expect(try store.load() == settings)
    #expect(FileManager.default.fileExists(atPath: backupURL.path))

    try Data("invalid-settings".utf8).write(to: url, options: .atomic)
    #expect(try store.load() == settings)
}

@Test("settings decoding normalizes out-of-range custom durations")
func settingsDecodingNormalizesDuration() throws {
    let data = Data(#"{"language":"english","defaultDurationMinutes":183,"defaultMode":"fullLock","background":"coast","keepScreenAwake":true,"aiSuggestions":true,"motionEnabled":true,"customQuote":null,"customLivePhotoAssetIdentifier":null}"#.utf8)

    let settings = try JSONDecoder().decode(FocusSettings.self, from: data)

    #expect(settings.defaultDurationMinutes == 180)
    #expect(settings.defaultDurationSeconds == 180 * 60)
    #expect(settings.completionSoundEnabled)
}

@Test("settings store writes migrated duration seconds back to disk")
func settingsStorePersistsSchemaMigration() throws {
    let url = FileManager.default.temporaryDirectory
        .appendingPathComponent("focus-clock-legacy-settings-\(UUID().uuidString).json")
    defer { try? FileManager.default.removeItem(at: url) }

    let legacy = Data(#"{"language":"english","defaultDurationMinutes":40,"defaultMode":"fullLock","background":"charcoal","keepScreenAwake":true,"aiSuggestions":true,"motionEnabled":true}"#.utf8)
    try legacy.write(to: url, options: .atomic)

    let store = FocusSettingsStore(fileURL: url)
    let settings = try store.loadAndMigrate()
    let migrated = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any]

    #expect(settings.defaultDurationSeconds == 2_400)
    #expect(migrated?["defaultDurationSeconds"] as? Int == 2_400)
}

@Test("reset plan clears custom quote and background assets")
func resetPlanClearsUserPreferences() {
    let plan = FocusSettingsResetPlan()

    #expect(plan.settings.customQuote == nil)
    #expect(plan.settings.customLivePhotoAssetIdentifier == nil)
    #expect(plan.removesCustomAssets)
}

@Test("custom quote validation rejects empty, multiline, and linked text")
func customQuoteValidationIsStrict() {
    #expect(QuoteLibrary.acceptsCustom("A quiet next step.") == true)
    #expect(QuoteLibrary.acceptsCustom("") == false)
    #expect(QuoteLibrary.acceptsCustom("Line one\nLine two") == false)
    #expect(QuoteLibrary.acceptsCustom("Line one\rLine two") == false)
    #expect(QuoteLibrary.acceptsCustom("Line one\u{2028}Line two") == false)
    #expect(QuoteLibrary.acceptsCustom("Read https://example.com") == false)
    #expect(QuoteLibrary.acceptsCustom("Read www.example.com") == false)
}

@Test("quote filtering rejects unsafe text formats even with approved metadata")
func quoteFilteringRejectsUnsafeTextFormats() {
    let candidates = [
        QuoteCandidate(
            text: "Line one\nLine two",
            source: nil,
            language: .english,
            isVerified: true,
            isSafe: true
        ),
        QuoteCandidate(
            text: "Read https://example.com",
            source: nil,
            language: .english,
            isVerified: true,
            isSafe: true
        )
    ]

    #expect(QuoteLibrary.filtered(candidates, language: .english).isEmpty)
}

@Test("quote filtering requires provenance for verified candidates")
func quoteFilteringRequiresProvenance() {
    let candidate = QuoteCandidate(
        text: "Verified but without provenance.",
        source: nil,
        language: .english,
        isVerified: true,
        isSafe: true
    )

    #expect(QuoteLibrary.filtered([candidate], language: .english).isEmpty)
}

@Test("quote search only returns approved matches in the selected language")
func quoteSearchFiltersByLanguageAndText() {
    let englishResults = QuoteLibrary.search("quiet", language: .english)
    let chineseResults = QuoteLibrary.search("安静", language: .chinese)
    let missingResults = QuoteLibrary.search("does not exist", language: .english)

    #expect(englishResults.allSatisfy { $0.language == .english && $0.isVerified && $0.isSafe })
    #expect(chineseResults.allSatisfy { $0.language == .chinese && $0.isVerified && $0.isSafe })
    #expect(missingResults.isEmpty)
}

@Test("remote quote payload is filtered again before display")
func remoteQuotePayloadFiltersCandidates() throws {
    let approved = QuoteCandidate(
        text: "Return to the next step.",
        source: "Verified source",
        language: .english,
        isVerified: true,
        isSafe: true
    )
    let unsafe = QuoteCandidate(
        text: "Read https://example.com",
        source: "Untrusted source",
        language: .english,
        isVerified: true,
        isSafe: true
    )
    let data = try JSONEncoder().encode(QuoteSearchResponse(quotes: [approved, unsafe]))
    let response = try JSONDecoder().decode(QuoteSearchResponse.self, from: data)

    #expect(response.approved(for: .english) == [approved])
}

@Test("approved quote selection preserves verified provenance")
func approvedQuoteSelectionPreservesProvenance() {
    let approved = QuoteCandidate(
        text: "Return to the next step.",
        source: "Verified source",
        language: .english,
        isVerified: true,
        isSafe: true
    )
    let unsafe = QuoteCandidate(
        text: "Read https://example.com",
        source: "Verified source",
        language: .english,
        isVerified: true,
        isSafe: true
    )

    #expect(
        QuoteLibrary.approvedCandidate(
            matching: approved.text,
            among: [approved, unsafe],
            language: .english
        ) == approved
    )
    #expect(
        QuoteLibrary.approvedCandidate(
            matching: unsafe.text,
            among: [approved, unsafe],
            language: .english
        ) == nil
    )
}

@Test("quote search endpoint requires HTTPS")
func quoteSearchEndpointRequiresHTTPS() {
    #expect(QuoteSearchEndpointPolicy.allows(URL(string: "https://quotes.example/search")!))
    #expect(!QuoteSearchEndpointPolicy.allows(URL(string: "http://quotes.example/search")!))
    #expect(!QuoteSearchEndpointPolicy.allows(URL(string: "file:///tmp/quotes.json")!))
}

@Test("quote search queries are trimmed and bounded")
func quoteSearchQueriesAreNormalized() {
    let query = "  " + String(repeating: "calm ", count: 30)

    #expect(QuoteSearchPolicy.normalized(query).count == QuoteSearchPolicy.maximumQueryLength)
    #expect(QuoteSearchPolicy.shouldSearch(query))
    #expect(!QuoteSearchPolicy.shouldSearch(" \n\t"))
}

@Test("quote filtering rejects placeholder provenance")
func quoteFilteringRejectsPlaceholderProvenance() {
    let candidate = QuoteCandidate(
        text: "A calm next step.",
        source: "Unknown",
        language: .english,
        isVerified: true,
        isSafe: true
    )

    #expect(QuoteLibrary.filtered([candidate], language: .english).isEmpty)
}

@Test("history range returns newest matching sessions first")
func historyRangeFiltersAndSorts() {
    let calendar = Calendar(identifier: .gregorian)
    let now = Date(timeIntervalSince1970: 86_400 * 20 + 3_600)
    let yesterday = FocusSession(
        startedAt: Date(timeIntervalSince1970: 86_400 * 19 + 2_000),
        endedAt: Date(timeIntervalSince1970: 86_400 * 19 + 3_000),
        plannedDuration: 1_000,
        elapsedDuration: 1_000,
        mode: .fullLock,
        status: .completed,
        quote: nil
    )
    let today = FocusSession(
        startedAt: Date(timeIntervalSince1970: 86_400 * 20 + 1_000),
        endedAt: Date(timeIntervalSince1970: 86_400 * 20 + 2_000),
        plannedDuration: 1_000,
        elapsedDuration: 1_000,
        mode: .fullLock,
        status: .completed,
        quote: nil
    )

    let sessions = FocusAnalytics(sessions: [yesterday, today])
        .sessions(for: .week, now: now, calendar: calendar)

    #expect(sessions.map(\.id) == [today.id, yesterday.id])
}

@Test("history ranges partition sessions by the requested calendar window")
func historyRangesCoverRequestedWindows() {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    let today = calendar.startOfDay(for: now)

    func session(dayOffset: Int) -> FocusSession {
        let startedAt = calendar.date(byAdding: .hour, value: 1, to: calendar.date(byAdding: .day, value: dayOffset, to: today)!)!
        return FocusSession(
            startedAt: startedAt,
            endedAt: startedAt.addingTimeInterval(1_500),
            plannedDuration: 1_500,
            elapsedDuration: 1_500,
            mode: .fullLock,
            status: .completed,
            quote: nil
        )
    }

    let sessions = [
        session(dayOffset: 0),
        session(dayOffset: -1),
        session(dayOffset: -6),
        session(dayOffset: -20),
        session(dayOffset: -200),
        session(dayOffset: -400)
    ]
    let analytics = FocusAnalytics(sessions: sessions)

    #expect(analytics.sessions(for: .today, now: now, calendar: calendar).count == 1)
    #expect(analytics.sessions(for: .yesterday, now: now, calendar: calendar).count == 1)
    #expect(analytics.sessions(for: .week, now: now, calendar: calendar).count == 3)
    #expect(analytics.sessions(for: .month, now: now, calendar: calendar).count == 4)
    #expect(analytics.sessions(for: .year, now: now, calendar: calendar).count == 5)
    #expect(analytics.sessions(for: .older, now: now, calendar: calendar).count == 1)
}

@Test("analysis month buckets cover the complete selected range")
func analysisMonthBucketsCoverSelectedRange() {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    let today = calendar.startOfDay(for: now)
    let monthStart = calendar.date(byAdding: .month, value: -1, to: today)!

    func session(startedAt: Date, duration: TimeInterval) -> FocusSession {
        FocusSession(
            startedAt: startedAt,
            endedAt: startedAt.addingTimeInterval(duration),
            plannedDuration: duration,
            elapsedDuration: duration,
            mode: .fullLock,
            status: .completed,
            quote: nil
        )
    }

    let sessions = [
        session(startedAt: monthStart.addingTimeInterval(3_600), duration: 1_500),
        session(startedAt: today.addingTimeInterval(3_600), duration: 2_100)
    ]
    let buckets = FocusAnalytics(sessions: sessions)
        .focusTimeBuckets(for: .month, now: now, calendar: calendar)

    #expect(buckets.count == 4)
    #expect(buckets.reduce(0) { $0 + $1.focusedSeconds } == 3_600)
    #expect(buckets.allSatisfy { $0.start < $0.end })
}

@Test("session lifecycle records completed and interrupted durations")
func sessionLifecycleRecordsOutcomes() {
    let start = Date(timeIntervalSince1970: 10_000)
    var lifecycle = FocusSessionLifecycle()

    #expect(lifecycle.start(
        at: start,
        plannedDuration: 3_000,
        mode: .fullLock,
        quote: "Stay present."
    ) == true)

    let completed = lifecycle.finish(
        at: start.addingTimeInterval(3_000),
        status: .completed
    )

    #expect(completed?.status == .completed)
    #expect(completed?.elapsedDuration == 3_000)
    #expect(lifecycle.finish(at: start.addingTimeInterval(3_001), status: .completed) == nil)

    #expect(lifecycle.start(
        at: start,
        plannedDuration: 3_000,
        mode: .quietMode,
        quote: nil
    ) == true)
    let interrupted = lifecycle.finish(
        at: start.addingTimeInterval(600),
        status: .interrupted
    )

    #expect(interrupted?.status == .interrupted)
    #expect(interrupted?.elapsedDuration == 600)
}

@Test("session lifecycle refuses early completed status")
func lifecycleRefusesEarlyCompletion() {
    let start = Date(timeIntervalSince1970: 20_000)
    var lifecycle = FocusSessionLifecycle()

    let started = lifecycle.start(
        at: start,
        plannedDuration: 3_000,
        mode: .fullLock,
        quote: nil
    )
    #expect(started)

    let earlyCompletion = lifecycle.finish(
        at: start.addingTimeInterval(600),
        status: .completed
    )
    #expect(earlyCompletion == nil)
    #expect(lifecycle.isActive)
}

@Test("completed sessions use the planned end instead of a delayed callback time")
func completedSessionUsesPlannedEnd() {
    let start = Date(timeIntervalSince1970: 25_000)
    var lifecycle = FocusSessionLifecycle()

    let started = lifecycle.start(
        at: start,
        plannedDuration: 60,
        mode: .quietMode,
        quote: nil
    )
    #expect(started)

    let completed = lifecycle.finish(
        at: start.addingTimeInterval(125),
        status: .completed
    )

    #expect(completed?.endedAt == start.addingTimeInterval(60))
    #expect(completed?.elapsedDuration == 60)
}

@Test("session persistence preserves an app departure interruption")
func sessionPersistencePreservesAppDepartureInterruption() throws {
    let json = """
    {
      "id": "00000000-0000-0000-0000-000000000001",
      "startedAt": 0,
      "endedAt": 60,
      "plannedDuration": 1500,
      "elapsedDuration": 60,
      "mode": "quietMode",
      "status": "interrupted",
      "interruptionReason": "leftApp"
    }
    """.data(using: .utf8)!

    let session = try JSONDecoder().decode(FocusSession.self, from: json)
    let encoded = try JSONEncoder().encode(session)
    let object = try #require(JSONSerialization.jsonObject(with: encoded) as? [String: Any])

    #expect(object["interruptionReason"] as? String == "leftApp")
}

@Test("session lifecycle records why focus was interrupted")
func sessionLifecycleRecordsInterruptionReason() {
    let start = Date(timeIntervalSince1970: 30_000)
    var lifecycle = FocusSessionLifecycle()

    let started = lifecycle.start(
        at: start,
        plannedDuration: 1_500,
        mode: .quietMode,
        quote: nil
    )
    #expect(started)

    let session = lifecycle.finish(
        at: start.addingTimeInterval(90),
        status: .interrupted,
        interruptionReason: .leftApp
    )

    #expect(session?.interruptionReason == .leftApp)
}

@Test("session lifecycle preserves the active snapshot identifier")
func sessionLifecyclePreservesIdentifier() {
    let id = UUID()
    let start = Date(timeIntervalSince1970: 35_000)
    var lifecycle = FocusSessionLifecycle()

    let started = lifecycle.start(
        id: id,
        at: start,
        plannedDuration: 60,
        mode: .quietMode,
        quote: nil
    )
    #expect(started)

    let session = lifecycle.finish(
        at: start.addingTimeInterval(60),
        status: .completed
    )
    #expect(session?.id == id)
}

@Test("backgrounding interrupts only an active focus session")
func backgroundingInterruptionPolicy() {
    #expect(FocusInterruptionPolicy.reasonWhenEnteringBackground(isFocusing: true) == .leftApp)
    #expect(FocusInterruptionPolicy.reasonWhenEnteringBackground(isFocusing: false) == nil)
}

@Test("analysis separates interruption reasons")
func analysisSeparatesInterruptionReasons() {
    let start = Date(timeIntervalSince1970: 40_000)
    let sessions = [
        FocusSession(
            startedAt: start,
            endedAt: start.addingTimeInterval(60),
            plannedDuration: 1_500,
            elapsedDuration: 60,
            mode: .quietMode,
            status: .interrupted,
            interruptionReason: .leftApp,
            quote: nil
        ),
        FocusSession(
            startedAt: start,
            endedAt: start.addingTimeInterval(120),
            plannedDuration: 1_500,
            elapsedDuration: 120,
            mode: .quietMode,
            status: .interrupted,
            interruptionReason: .endedEarly,
            quote: nil
        ),
        FocusSession(
            startedAt: start,
            endedAt: start.addingTimeInterval(180),
            plannedDuration: 1_500,
            elapsedDuration: 180,
            mode: .fullLock,
            status: .interrupted,
            interruptionReason: .restrictedAppAttempt,
            quote: nil
        ),
        FocusSession(
            startedAt: start,
            endedAt: start.addingTimeInterval(240),
            plannedDuration: 1_500,
            elapsedDuration: 240,
            mode: .fullLock,
            status: .interrupted,
            interruptionReason: .protectionInterrupted,
            quote: nil
        ),
        FocusSession(
            startedAt: start,
            endedAt: start.addingTimeInterval(300),
            plannedDuration: 1_500,
            elapsedDuration: 300,
            mode: .quietMode,
            status: .interrupted,
            quote: nil
        )
    ]

    let reasons = FocusAnalytics(sessions: sessions).interruptionSummary(for: .all)

    #expect(reasons.leftAppCount == 1)
    #expect(reasons.endedEarlyCount == 1)
    #expect(reasons.restrictedAppAttemptCount == 1)
    #expect(reasons.protectionInterruptedCount == 1)
    #expect(reasons.unclassifiedCount == 1)
}

@Test("active focus store round trips an in-progress session")
func activeFocusStoreRoundTrips() throws {
    let url = FileManager.default.temporaryDirectory
        .appendingPathComponent("focus-clock-active-\(UUID().uuidString).json")
    let backupURL = url.appendingPathExtension("backup")
    defer {
        try? FileManager.default.removeItem(at: url)
        try? FileManager.default.removeItem(at: backupURL)
    }

    let id = UUID()
    let snapshot = ActiveFocusSnapshot(
        id: id,
        startedAt: Date(timeIntervalSince1970: 10_000),
        plannedDuration: 3_000,
        mode: .fullLock,
        background: .coast,
        quote: "Stay present.",
        customLivePhotoAssetIdentifier: "live-photo-asset",
        userChoseInAppOnly: true
    )
    let store = ActiveFocusStore(fileURL: url)

    try store.save(snapshot)

    #expect(try store.load() == snapshot)
    #expect(try store.load()?.id == id)
    #expect(try store.load()?.customLivePhotoAssetIdentifier == "live-photo-asset")
    #expect(try store.load()?.userChoseInAppOnly == true)
}

@Test("active focus store restores an in-progress session from backup")
func activeFocusStoreRecoversFromBackup() throws {
    let url = FileManager.default.temporaryDirectory
        .appendingPathComponent("focus-clock-active-recovery-\(UUID().uuidString).json")
    let backupURL = url.appendingPathExtension("backup")
    defer {
        try? FileManager.default.removeItem(at: url)
        try? FileManager.default.removeItem(at: backupURL)
    }

    let snapshot = ActiveFocusSnapshot(
        startedAt: Date(timeIntervalSince1970: 50_000),
        plannedDuration: 1_500,
        mode: .quietMode,
        background: .forest,
        quote: nil
    )
    let store = ActiveFocusStore(fileURL: url)
    try store.save(snapshot)
    try? FileManager.default.removeItem(at: backupURL)

    #expect(try store.load() == snapshot)
    #expect(FileManager.default.fileExists(atPath: backupURL.path))

    try Data("invalid-active-focus".utf8).write(to: url, options: .atomic)
    #expect(try store.load() == snapshot)

    try store.clear()
    #expect(!FileManager.default.fileExists(atPath: url.path))
    #expect(!FileManager.default.fileExists(atPath: backupURL.path))
}

@Test("full lock requests an assessment session only when needed")
func assessmentProtectionPolicyIsConservative() {
    #expect(FocusProtectionPolicy.shouldRequestAssessmentSession(
        for: .fullLock,
        currentlyActive: false
    ))
    #expect(!FocusProtectionPolicy.shouldRequestAssessmentSession(
        for: .fullLock,
        currentlyActive: true
    ))
    #expect(!FocusProtectionPolicy.shouldRequestAssessmentSession(
        for: .fullLock,
        currentlyActive: false,
        userChoseInAppOnly: true
    ))
    #expect(!FocusProtectionPolicy.shouldRequestAssessmentSession(
        for: .quietMode,
        currentlyActive: false
    ))
}

@Test("full lock starts only after assessment mode begins")
func protectedFocusStartRequiresConfirmedProtection() {
    #expect(FocusProtectionPolicy.canBeginProtectedFocus(
        for: .fullLock,
        assessmentSessionBegan: true
    ))
    #expect(!FocusProtectionPolicy.canBeginProtectedFocus(
        for: .fullLock,
        assessmentSessionBegan: false
    ))
    #expect(FocusProtectionPolicy.canBeginProtectedFocus(
        for: .quietMode,
        assessmentSessionBegan: false
    ))
}

@Test("protection state distinguishes combined system safeguards")
func protectionStateDistinguishesSafeguards() {
    #expect(
        FocusProtectionPolicy.state(
            for: .fullLock,
            assessmentSessionActive: true,
            systemFocusEnabled: true
        ) == .fullyProtected
    )
    #expect(
        FocusProtectionPolicy.state(
            for: .fullLock,
            assessmentSessionActive: false,
            systemFocusEnabled: false
        ) == .inApp
    )
    #expect(
        FocusProtectionPolicy.needsUserAction(
            for: .fullLock,
            state: .inApp
        )
    )
    #expect(
        !FocusProtectionPolicy.needsUserAction(
            for: .quietMode,
            state: .inApp
        )
    )
}
