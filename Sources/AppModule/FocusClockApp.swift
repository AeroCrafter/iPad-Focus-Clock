import SwiftUI

@main
struct FocusClockApp: App {
    @StateObject private var model = FocusClockAppModel()

    var body: some Scene {
        WindowGroup {
            FocusClockRootView()
                .environmentObject(model)
        }
    }
}
