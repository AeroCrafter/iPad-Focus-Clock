# Focus Clock

An iPad focus timer. Pick a length, turn the iPad sideways, and the clock stays on screen until the session ends.

Requires iPadOS 26. Built with SwiftUI and the Liquid Glass APIs.

## What it does

- Sessions from 5 to 180 minutes, in five-minute steps.
- Landscape-only screen with your own photo or Live Photo behind the clock.
- Focus lock: leaving the session takes the close button plus a confirmation, and an interrupted session is restored on relaunch.
- History by today, yesterday, week, month, year, or older, with a detail sheet per session.
- Analysis: focus time per day, completion rate, mode comparison, deltas against the previous period, an activity heatmap, and a short AI summary.
- Quote Studio: search the approved library, show where a quote came from, and draft a theme with Apple Intelligence.

## Build

```sh
open FocusClock.xcodeproj          # the iPad app target
./Scripts/run-tests.sh             # core tests
xcodebuild -scheme FocusClock -destination 'generic/platform=iOS Simulator' build
```

For a device, sign in to Xcode Accounts, turn on automatic signing for `com.derek.FocusClock`, and run the scheme on the connected iPad.

## Layout

- `Sources/FocusClockCore` — timer, settings, quotes, persistence, analytics.
- `Sources/AppModule` — the iPad screens and the Apple Intelligence adapter.
- `Tests/FocusClockCoreTests` — lifecycle, persistence, duration, quote and analytics tests.
- `Tests/FocusClockUITests` — navigation, focus flow, history, settings and quote studio, plus a visual regression test that saves screenshots into the result bundle.

## Notes

- iPadOS doesn't let an ordinary app force-lock the device or silence system notifications, so focus lock is an in-app mode. Guided Access and System Focus stay separate.
- Quote search is local by default. Setting `QUOTE_SEARCH_ENDPOINT` points it at your own service, which receives `q` and `language` and returns `{ "quotes": [...] }`. Results are filtered again on the device before display. Apple Intelligence drafts are never auto-approved.

## License

MIT
