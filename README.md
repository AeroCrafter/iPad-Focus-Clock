# Focus Clock

An iPad-first focus timer built with SwiftUI and the iPadOS 26 Liquid Glass APIs.

## Structure

- `Sources/FocusClockCore`: timer, settings, quote filtering, session persistence, and analytics.
- `Sources/AppModule`: iPad UI, focus flow, history, analysis, settings, photo picker, and Apple Intelligence adapter.
- `Tests/FocusClockCoreTests`: deterministic behavior tests.
- `Tests/FocusClockUITests`: start → X → confirm termination regression flow.

## Verify

```sh
./Scripts/run-tests.sh
xcodebuild -scheme FocusClock -destination 'generic/platform=iOS Simulator' build
xcodebuild -project FocusClock.xcodeproj -scheme FocusClock -destination 'generic/platform=iOS Simulator' test
```

Open `FocusClock.xcodeproj` for the installable iPad App target. The SwiftPM package remains the fast core-test entry point; the Xcode project owns app signing, resources, and device deployment. For a physical iPad, sign in to Xcode Accounts, enable automatic signing for `com.derek.FocusClock`, and then run the `FocusClock` scheme on the connected device.

The app keeps the display awake while a session is active when that preference is enabled. iPadOS does not allow an ordinary app to force-lock the device or globally suppress system notifications; the current focus screen is an in-app constrained mode, and those system capabilities remain separate entitlement/API work.

Quote candidates are filtered for approval, safety, one-line format, links, and length before use. Apple Intelligence output is treated as an editable draft and is never marked approved automatically.
