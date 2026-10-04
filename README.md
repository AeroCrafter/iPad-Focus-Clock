# Focus Clock

An iPad-first focus timer built with SwiftUI and the iPadOS 26 Liquid Glass APIs.

## Structure

- `Sources/FocusClockCore`: timer, settings, quote filtering, session persistence, and analytics.
- `Sources/AppModule`: iPad UI, focus flow, history, analysis, settings, photo picker, and Apple Intelligence adapter.
- `Tests/FocusClockCoreTests`: deterministic lifecycle, persistence, protection, duration, quote, and analytics tests.
- `Tests/FocusClockUITests`: navigation, focus flow, settings, history detail/ranges, quote studio, custom duration, and visual-surface regression tests.

## Product behavior

- Landscape-only iPad layout with SwiftUI wrappers around the iPadOS 26 Liquid Glass APIs.
- Preset and custom focus durations from 5–180 minutes in five-minute steps.
- In-app focus lock with X + confirmation, session recovery, Guided Access/System Focus status, and screen-awake preference.
- Still-photo and Live Photo backgrounds. Active-session snapshots persist a Live Photo asset identifier for recovery.
- History ranges: today, yesterday, week, month, year, and older, with per-session detail sheets.
- Analysis includes focus-time bars, completion donut, mode comparison, previous-period deltas, activity heatmap, and AI guidance.
- Quote Studio supports approved local search, provenance display, copy/edit, and Apple Intelligence theme drafts.

## Verify

```sh
./Scripts/run-tests.sh
xcodebuild -scheme FocusClock -destination 'generic/platform=iOS Simulator' build
xcodebuild -project FocusClock.xcodeproj -scheme FocusClock -destination 'generic/platform=iOS Simulator' test
```

The simulator scheme currently covers 28 Core tests and 25 UI tests. The visual regression test stores named screenshots for the dashboard, History, Analysis, Settings, Quote Studio, Background picker, System protection guide, protection preflight, focus session, and termination confirmation in the Xcode result bundle.

Open `FocusClock.xcodeproj` for the installable iPad App target. The SwiftPM package remains the fast core-test entry point; the Xcode project owns app signing, resources, and device deployment. For a physical iPad, sign in to Xcode Accounts, enable automatic signing for `com.derek.FocusClock`, and then run the `FocusClock` scheme on the connected device.

The app keeps the display awake while a session is active when that preference is enabled. iPadOS does not allow an ordinary app to force-lock the device or globally suppress system notifications; the current focus screen is an in-app constrained mode, and those system capabilities remain separate entitlement/API work.

Quote candidates are filtered for approval, provenance, safety, one-line format, links, and length before use. The current search is local to the approved library; Apple Intelligence theme output is an editable draft and is never marked approved automatically. Live web search requires a server-side retrieval and source-verification service; credentials must not be embedded in the iPad client.

An optional server endpoint can be provided as `QUOTE_SEARCH_ENDPOINT`. It receives `q` and `language` query parameters and returns `{ "quotes": [QuoteCandidate] }`; the client filters that response again before display. The endpoint is intentionally unset in the checked-in app.
