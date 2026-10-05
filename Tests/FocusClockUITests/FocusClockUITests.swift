import XCTest

@MainActor
final class FocusClockUITests: XCTestCase {
    func testFocusDashboardUsesMinimalClockComposition() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-reset"]
        app.launch()

        XCTAssertTrue(app.otherElements["minimal-clock-display"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.otherElements["minimal-control-strip"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["start-focus"].exists)
    }

    func testClockUnitsAdjustByOneWithVerticalSwipes() {
        XCUIDevice.shared.orientation = .landscapeLeft

        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-reset"]
        app.launch()

        let hour = app.descendants(matching: .any)["clock-unit-hour"]
        let minute = app.descendants(matching: .any)["clock-unit-minute"]
        let second = app.descendants(matching: .any)["clock-unit-second"]
        XCTAssertTrue(hour.waitForExistence(timeout: 5))
        XCTAssertTrue(minute.exists)
        XCTAssertTrue(second.exists)

        minute.swipeUp()
        XCTAssertTrue(waitForValue("51", element: minute))
        second.swipeUp()
        XCTAssertTrue(waitForValue("01", element: second))
        hour.swipeUp()
        XCTAssertTrue(waitForValue("01", element: hour))

        app.terminate()
        app.launchArguments = []
        app.launch()

        XCTAssertTrue(waitForValue("01", element: app.descendants(matching: .any)["clock-unit-hour"]))
        XCTAssertTrue(waitForValue("51", element: app.descendants(matching: .any)["clock-unit-minute"]))
        XCTAssertTrue(waitForValue("01", element: app.descendants(matching: .any)["clock-unit-second"]))
    }

    func testHorizontalSwipesNavigateDashboardPages() {
        XCUIDevice.shared.orientation = .landscapeLeft

        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-reset"]
        app.launch()

        app.swipeLeft()
        XCTAssertTrue(app.staticTexts["History"].waitForExistence(timeout: 5))
        app.swipeLeft()
        XCTAssertTrue(app.staticTexts["Analysis"].waitForExistence(timeout: 5))
        app.swipeRight()
        XCTAssertTrue(app.staticTexts["History"].waitForExistence(timeout: 5))
    }

    func testFullLockDoesNotStartWhenSystemProtectionRequestFails() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-reset"]
        app.launch()

        app.buttons["start-focus"].tap()

        let protectedStart = app.buttons["start-protected-focus"]
        XCTAssertTrue(protectedStart.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["open-protection-guide"].exists)
        XCTAssertTrue(app.buttons["continue-in-app"].exists)

        protectedStart.tap()
        XCTAssertTrue(app.otherElements["protection-guide"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Assessment Lock"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Not authorized"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["Guided Access"].exists)
        XCTAssertFalse(app.buttons["end-focus"].exists)
    }

    func testPortraitUsesCompactNavigation() {
        XCUIDevice.shared.orientation = .portrait
        defer { XCUIDevice.shared.orientation = .landscapeLeft }

        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-reset"]
        app.launch()

        XCTAssertTrue(app.otherElements["compact-navigation"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["start-focus"].exists)
    }

    func testFullLockShowsProtectionPreflightBeforeStarting() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-reset"]
        app.launch()

        app.buttons["start-focus"].tap()

        XCTAssertTrue(app.otherElements["protection-preflight"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["continue-in-app"].exists)
        app.buttons["open-protection-guide"].tap()
        XCTAssertTrue(app.otherElements["protection-guide"].waitForExistence(timeout: 5))
        app.buttons["Done"].tap()

        app.buttons["start-focus"].tap()
        app.buttons["continue-in-app"].tap()
        XCTAssertTrue(app.buttons["end-focus"].waitForExistence(timeout: 5))
    }

    func testStartAndConfirmEndFocus() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-reset"]
        app.launch()

        let startButton = app.buttons["start-focus"]
        XCTAssertTrue(startButton.waitForExistence(timeout: 5))
        startButton.tap()
        continueIfProtectionPreflight(for: app)

        let exitButton = app.buttons["end-focus"]
        XCTAssertTrue(exitButton.waitForExistence(timeout: 5))
        exitButton.tap()

        let endSessionButton = app.buttons["end-session"]
        XCTAssertTrue(endSessionButton.waitForExistence(timeout: 5))
        endSessionButton.tap()

        XCTAssertTrue(app.buttons["start-focus"].waitForExistence(timeout: 5))
    }

    func testLeavingFocusClockRecordsAnAppDeparture() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-reset"]
        app.launch()

        app.buttons["mode-quietMode"].tap()
        app.buttons["start-focus"].tap()
        XCTAssertTrue(app.buttons["end-focus"].waitForExistence(timeout: 5))

        XCUIDevice.shared.press(.home)
        app.activate()

        XCTAssertTrue(app.buttons["start-focus"].waitForExistence(timeout: 5))
        app.buttons["page-history"].tap()
        app.buttons["history-session"].tap()
        XCTAssertTrue(app.staticTexts["Left app"].waitForExistence(timeout: 5))
    }

    func testNaturalCompletionShowsCompletionDialog() {
        XCUIDevice.shared.orientation = .landscapeLeft

        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-reset", "--ui-test-short-session"]
        app.launch()

        app.buttons["mode-quietMode"].tap()
        app.buttons["start-focus"].tap()

        XCTAssertTrue(app.otherElements["focus-completion-dialog"].waitForExistence(timeout: 8))
        attachScreenshot(named: "11-focus-complete")
        let dismissButton = app.buttons["dismiss-completion"]
        XCTAssertTrue(dismissButton.exists)
        dismissButton.tap()

        XCTAssertTrue(app.buttons["start-focus"].waitForExistence(timeout: 5))
    }

    func testEndConfirmationDisablesUnderlyingExitButton() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-reset"]
        app.launch()

        startFocus(app)
        app.buttons["end-focus"].tap()

        XCTAssertTrue(app.buttons["end-session"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["end-focus"].isEnabled)
    }

    func testActiveFocusRecoversAfterRelaunch() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-reset"]
        app.launch()

        startFocus(app)
        XCTAssertTrue(app.buttons["end-focus"].waitForExistence(timeout: 5))
        app.terminate()

        let relaunchedApp = XCUIApplication()
        relaunchedApp.launch()

        XCTAssertTrue(relaunchedApp.buttons["end-focus"].waitForExistence(timeout: 5))
        relaunchedApp.buttons["end-focus"].tap()
        relaunchedApp.buttons["end-session"].tap()
    }

    func testDurationChoicesAreVisible() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-reset"]
        app.launch()

        for duration in [25, 50, 90] {
            XCTAssertTrue(app.buttons["duration-\(duration)"].waitForExistence(timeout: 5))
        }
    }

    func testCustomDurationControlIsReachable() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-reset"]
        app.launch()

        let customDuration = app.buttons["custom-duration"]
        XCTAssertTrue(customDuration.waitForExistence(timeout: 5))
        customDuration.tap()

        let option = app.buttons["35 min"]
        XCTAssertTrue(option.waitForExistence(timeout: 5))
        option.tap()

        let selectedDuration = app.descendants(matching: .any)
            .matching(identifier: "selected-duration")
            .firstMatch
        XCTAssertTrue(selectedDuration.waitForExistence(timeout: 5))
        XCTAssertTrue(selectedDuration.label.contains("35 min"))
    }

    func testHomeDurationChoicePersistsAcrossRelaunch() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-reset"]
        app.launch()

        app.buttons["custom-duration"].tap()
        app.buttons["35 min"].tap()
        app.terminate()

        let relaunchedApp = XCUIApplication()
        relaunchedApp.launch()

        let selectedDuration = relaunchedApp.descendants(matching: .any)
            .matching(identifier: "selected-duration")
            .firstMatch
        XCTAssertTrue(selectedDuration.waitForExistence(timeout: 5))
        XCTAssertTrue(selectedDuration.label.contains("35 min"))
    }

    func testHomeModeChoicePersistsAcrossRelaunch() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-reset"]
        app.launch()

        app.buttons["mode-quietMode"].tap()
        app.terminate()

        let relaunchedApp = XCUIApplication()
        relaunchedApp.launch()

        let quietMode = relaunchedApp.buttons["mode-quietMode"]
        XCTAssertTrue(quietMode.waitForExistence(timeout: 5))
        XCTAssertEqual(quietMode.value as? String, "selected")
    }

    func testFocusSessionShowsSessionTiming() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-reset"]
        app.launch()

        startFocus(app)

        XCTAssertTrue(app.staticTexts["focus-session-info"].waitForExistence(timeout: 5))
    }

    func testFocusSessionShowsResolvedSessionTiming() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-reset"]
        app.launch()

        startFocus(app)

        let timing = app.staticTexts.matching(
            NSPredicate(format: "label BEGINSWITH 'Started ' AND label CONTAINS 'Ends ' AND NOT label CONTAINS '(start)'")
        ).firstMatch
        XCTAssertTrue(timing.waitForExistence(timeout: 5))
    }

    func testFocusSessionShowsProtectionState() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-reset"]
        app.launch()

        startFocus(app)

        XCTAssertTrue(app.staticTexts["protection-state"].waitForExistence(timeout: 5))
    }

    func testHistoryRowOpensSessionDetail() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-reset"]
        app.launch()

        startFocus(app)
        app.buttons["end-focus"].tap()
        app.buttons["end-session"].tap()
        app.buttons["page-history"].tap()

        let row = app.buttons["history-session"].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.tap()

        XCTAssertTrue(app.staticTexts["session-detail"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Quiet Mode"].exists)
    }

    func testHistoryRowShowsTimeAndDuration() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-reset"]
        app.launch()

        startFocus(app)
        app.buttons["end-focus"].tap()
        app.buttons["end-session"].tap()
        app.buttons["page-history"].tap()

        XCTAssertTrue(app.staticTexts["history-session-time"].waitForExistence(timeout: 5))
        let duration = app.staticTexts.matching(identifier: "history-session-duration").firstMatch
        XCTAssertTrue(duration.waitForExistence(timeout: 5))
        XCTAssertTrue(duration.label.contains("sec"))
    }

    func testHistoryRangesAreReachable() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-reset"]
        app.launch()
        app.buttons["page-history"].tap()

        for range in ["today", "yesterday", "week", "month", "year", "older"] {
            let button = app.buttons["history-range-\(range)"]
            XCTAssertTrue(button.waitForExistence(timeout: 5))
            button.tap()
        }
    }

    func testUITestResetStartsWithEmptyHistory() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-reset"]
        app.launch()
        app.buttons["page-history"].tap()

        XCTAssertTrue(app.staticTexts["No focus sessions yet"].waitForExistence(timeout: 5))
    }

    func testUITestFixtureShowsHistoryAndAnalysisData() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-reset", "--ui-test-fixture"]
        app.launch()

        app.buttons["page-history"].tap()
        XCTAssertTrue(app.buttons["history-session"].waitForExistence(timeout: 5))

        app.buttons["page-analysis"].tap()
        XCTAssertTrue(app.staticTexts["100% complete"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["interruption-left-app"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["interruption-protection-ended"].exists)
        XCTAssertTrue(app.staticTexts["interruption-unclassified"].exists)
    }

    func testAnalysisHeatmapUsesCurrentWeekdayOrder() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-reset", "--ui-test-fixture"]
        app.launch()
        app.buttons["page-analysis"].tap()

        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let firstDay = calendar.date(byAdding: .day, value: -6, to: today) ?? today
        let weekdaySymbols = ["S", "M", "T", "W", "T", "F", "S"]
        let expected = weekdaySymbols[calendar.component(.weekday, from: firstDay) - 1]

        let firstDayLabel = app.staticTexts["heatmap-day-0"]
        XCTAssertTrue(firstDayLabel.waitForExistence(timeout: 5))
        XCTAssertEqual(firstDayLabel.label, expected)

        let firstBarLabel = app.staticTexts["bar-chart-day-0"]
        XCTAssertTrue(firstBarLabel.waitForExistence(timeout: 5))
        XCTAssertEqual(firstBarLabel.label, expected)
    }

    func testAnalysisComparesAgainstPreviousPeriod() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-reset", "--ui-test-fixture"]
        app.launch()
        app.buttons["page-analysis"].tap()

        XCTAssertTrue(app.staticTexts["Compared with previous period"].waitForExistence(timeout: 5))
    }

    func testDashboardPagesAreReachable() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-reset"]
        app.launch()

        let pages = [
            ("page-history", "History"),
            ("page-analysis", "Analysis"),
            ("page-settings", "Settings")
        ]

        for (identifier, title) in pages {
            let pageButton = app.buttons[identifier]
            XCTAssertTrue(pageButton.waitForExistence(timeout: 5))
            pageButton.tap()
            XCTAssertTrue(app.staticTexts[title].waitForExistence(timeout: 5))
        }
    }

    func testSettingsPreferenceMenusAreReachable() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-reset"]
        app.launch()
        app.buttons["page-settings"].tap()

        XCTAssertTrue(app.buttons["language-picker"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["default-duration-picker"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["default-mode-picker"].waitForExistence(timeout: 5))
    }

    func testLivePhotoExplainsRequiredPersistentAccess() {
        addUIInterruptionMonitor(withDescription: "Photos permission") { alert in
            let deny = alert.buttons["Don’t Allow"]
            guard deny.exists else { return false }
            deny.tap()
            return true
        }

        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-reset"]
        app.launch()
        app.buttons["page-settings"].tap()
        app.buttons["background-picker"].tap()

        let livePhoto = app.buttons["choose-live-photo"]
        XCTAssertTrue(livePhoto.waitForExistence(timeout: 5))
        livePhoto.tap()
        app.tap()

        XCTAssertTrue(app.staticTexts["Photos access required"].waitForExistence(timeout: 5))
    }

    func testCompletionSoundCanBeDisabledInSettings() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-reset"]
        app.launch()
        app.buttons["page-settings"].tap()

        let completionSound = app.switches["completion-sound-toggle"]
        XCTAssertTrue(completionSound.waitForExistence(timeout: 5))
        XCTAssertEqual(completionSound.value as? String, "1")
        completionSound.tap()

        app.terminate()
        app.launchArguments = []
        app.launch()
        app.buttons["page-settings"].tap()

        let persistedCompletionSound = app.switches["completion-sound-toggle"]
        XCTAssertTrue(persistedCompletionSound.waitForExistence(timeout: 5))
        XCTAssertEqual(persistedCompletionSound.value as? String, "0")
    }

    func testAnalysisShowsNumericCompletionRate() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-reset"]
        app.launch()

        app.buttons["page-analysis"].tap()

        XCTAssertTrue(app.staticTexts["0% complete"].waitForExistence(timeout: 5))
    }

    func testAnalysisAlwaysShowsAppleIntelligenceAvailability() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-reset"]
        app.launch()
        app.buttons["page-analysis"].tap()

        XCTAssertTrue(app.staticTexts["ai-availability"].waitForExistence(timeout: 5))
    }

    func testLanguagePreferenceUpdatesDashboard() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-reset"]
        app.launch()

        app.buttons["page-settings"].tap()
        let languagePicker = app.buttons["language-picker"]
        XCTAssertTrue(languagePicker.waitForExistence(timeout: 5))

        languagePicker.tap()
        let englishOptions = app.buttons.matching(identifier: "English")
        englishOptions.element(boundBy: englishOptions.count - 1).tap()
        languagePicker.tap()
        app.buttons["中文"].tap()

        app.buttons["page-focus"].tap()
        XCTAssertTrue(app.staticTexts["专注"].waitForExistence(timeout: 5))

        app.buttons["page-settings"].tap()
        languagePicker.tap()
        app.buttons["English"].tap()
    }

    func testLanguageChangeRefreshesAISuggestionLanguage() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-reset"]
        app.launch()

        app.buttons["page-settings"].tap()
        let languagePicker = app.buttons["language-picker"]
        XCTAssertTrue(languagePicker.waitForExistence(timeout: 5))
        languagePicker.tap()
        let chineseOptions = app.buttons.matching(identifier: "中文")
        chineseOptions.element(boundBy: chineseOptions.count - 1).tap()

        app.buttons["page-focus"].tap()
        let suggestion = app.staticTexts["ai-suggestion-text"]
        XCTAssertTrue(suggestion.waitForExistence(timeout: 5))
        XCTAssertTrue(suggestion.label.contains("专注") || suggestion.label.contains("下一次"))
    }

    func testResetPreferencesRestoresEnglishDefaults() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-reset"]
        app.launch()

        app.buttons["page-settings"].tap()
        let languagePicker = app.buttons["language-picker"]
        XCTAssertTrue(languagePicker.waitForExistence(timeout: 5))
        languagePicker.tap()
        let chineseOptions = app.buttons.matching(identifier: "中文")
        chineseOptions.element(boundBy: chineseOptions.count - 1).tap()

        let reset = app.buttons["reset-preferences"]
        XCTAssertTrue(reset.waitForExistence(timeout: 5))
        reset.tap()

        XCTAssertTrue(app.staticTexts["Settings"].waitForExistence(timeout: 5))
    }

    func testProtectionGuideOffersActionableSetup() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-reset"]
        app.launch()

        app.buttons["page-settings"].tap()
        let protection = app.buttons["system-protection"]
        XCTAssertTrue(protection.waitForExistence(timeout: 5))
        if !protection.isHittable { app.swipeUp() }
        protection.tap()

        XCTAssertTrue(app.otherElements["protection-guide"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Assessment Lock"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["refresh-protection-status"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["request-focus-status-access"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons.matching(identifier: "Done").count, 1)
        XCTAssertFalse(app.buttons["open-ipad-settings"].exists)
    }

    func testFocusStatusAuthorizationCanBeRequested() {
        addUIInterruptionMonitor(withDescription: "Focus status permission") { alert in
            for title in ["Allow", "OK"] where alert.buttons[title].exists {
                alert.buttons[title].tap()
                return true
            }
            return false
        }

        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-reset"]
        app.launch()
        app.buttons["page-settings"].tap()

        let protection = app.buttons["system-protection"]
        XCTAssertTrue(protection.waitForExistence(timeout: 5))
        if !protection.isHittable { app.swipeUp() }
        protection.tap()
        XCTAssertTrue(app.otherElements["protection-guide"].waitForExistence(timeout: 5))

        app.buttons["request-focus-status-access"].tap()
        app.tap()

        XCTAssertTrue(app.staticTexts["Focus is off"].waitForExistence(timeout: 5))
    }

    func testProtectionGuideUsesCompactGroupedLayout() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-reset"]
        app.launch()

        app.buttons["page-settings"].tap()
        let protection = app.buttons["system-protection"]
        if !protection.isHittable { app.swipeUp() }
        protection.tap()

        XCTAssertTrue(app.otherElements["protection-status-summary"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.otherElements["protection-setup-steps"].exists)
        XCTAssertTrue(app.staticTexts["protection-system-note"].exists)
    }

    func testProtectionGuideIsReachable() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-reset"]
        app.launch()

        app.buttons["page-settings"].tap()
        let protection = app.buttons["system-protection"]
        if !protection.isHittable { app.swipeUp() }
        protection.tap()

        XCTAssertTrue(app.otherElements["protection-guide"].waitForExistence(timeout: 5))
    }

    func testQuoteStudioSearchShowsApprovedMatch() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-reset"]
        app.launch()

        app.buttons["page-settings"].tap()
        app.buttons["quote-studio"].tap()

        let searchField = app.textFields["quote-search"]
        XCTAssertTrue(searchField.waitForExistence(timeout: 5))
        searchField.tap()
        searchField.typeText("quiet")

        XCTAssertTrue(
            app.buttons["The quiet mind sees the next step."].waitForExistence(timeout: 5)
        )
    }

    func testQuoteStudioShowsProvenanceForApprovedQuote() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-reset"]
        app.launch()

        app.buttons["page-settings"].tap()
        app.buttons["quote-studio"].tap()

        XCTAssertTrue(app.staticTexts["Focus Clock editorial"].waitForExistence(timeout: 5))
    }

    func testQuoteStudioOffersAIThemeDraft() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-reset"]
        app.launch()

        app.buttons["page-settings"].tap()
        app.buttons["quote-studio"].tap()
        let searchField = app.textFields["quote-search"]
        XCTAssertTrue(searchField.waitForExistence(timeout: 5))
        searchField.tap()
        searchField.typeText("calm")

        XCTAssertTrue(app.buttons["ai-quote-search"].waitForExistence(timeout: 5))
    }

    func testCaptureDesignSurfaces() {
        XCUIDevice.shared.orientation = .landscapeLeft

        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-reset", "--ui-test-fixture"]
        app.launch()

        attachScreenshot(named: "01-focus-home")

        app.buttons["page-history"].tap()
        attachScreenshot(named: "02-history")

        app.buttons["page-analysis"].tap()
        attachScreenshot(named: "03-analysis")

        app.buttons["page-settings"].tap()
        attachScreenshot(named: "04-settings")

        let protection = app.buttons["system-protection"]
        if !protection.isHittable { app.swipeUp() }
        protection.tap()
        XCTAssertTrue(app.otherElements["protection-guide"].waitForExistence(timeout: 5))
        attachScreenshot(named: "07-protection-guide")
        app.buttons["Done"].tap()

        app.buttons["quote-studio"].tap()
        XCTAssertTrue(app.staticTexts["Focus Clock editorial"].waitForExistence(timeout: 5))
        attachScreenshot(named: "05-quote-studio")
        app.buttons["Done"].tap()

        app.buttons["background-picker"].tap()
        attachScreenshot(named: "06-background-picker")
        app.buttons["Done"].tap()

        app.buttons["page-focus"].tap()
        app.buttons["start-focus"].tap()
        attachScreenshot(named: "08-protection-preflight")
        app.buttons["continue-in-app"].tap()
        attachScreenshot(named: "09-focus-session")
        app.buttons["end-focus"].tap()
        attachScreenshot(named: "10-end-confirmation")
    }

    private func attachScreenshot(named name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func startFocus(_ app: XCUIApplication) {
        app.buttons["start-focus"].tap()
        continueIfProtectionPreflight(for: app)
    }

    private func continueIfProtectionPreflight(for app: XCUIApplication) {
        let continueButton = app.buttons["continue-in-app"]
        if continueButton.waitForExistence(timeout: 2) {
            continueButton.tap()
        }
    }

    private func waitForValue(_ value: String, element: XCUIElement) -> Bool {
        let predicate = NSPredicate(format: "value == %@", value)
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: element)
        return XCTWaiter.wait(for: [expectation], timeout: 2) == .completed
    }
}
