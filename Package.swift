// swift-tools-version: 6.0

import PackageDescription

#if canImport(AppleProductTypes)
import AppleProductTypes
#endif

var products: [Product] = [
    .library(name: "FocusClockCore", targets: ["FocusClockCore"])
]

var targets: [Target] = [
    .target(name: "FocusClockCore"),
    .testTarget(
        name: "FocusClockCoreTests",
        dependencies: ["FocusClockCore"]
    )
]

#if canImport(AppleProductTypes)
targets.append(
    .executableTarget(
        name: "AppModule",
        dependencies: ["FocusClockCore"],
        resources: [.process("Resources")]
    )
)
products.append(
    .iOSApplication(
        name: "FocusClock",
        targets: ["AppModule"],
        bundleIdentifier: "com.derek.FocusClock",
        teamIdentifier: "N5NDPV5U3M",
        displayVersion: "0.1.0",
        bundleVersion: "1",
        appIcon: .asset("AppIcon"),
        supportedDeviceFamilies: [.pad],
        supportedInterfaceOrientations: [
            .landscapeLeft,
            .landscapeRight,
            .portrait(.when(deviceFamilies: [.pad])),
            .portraitUpsideDown(.when(deviceFamilies: [.pad]))
        ],
        additionalInfoPlistContentFilePath: "AppInfo.plist"
    )
)
#endif

let package = Package(
    name: "FocusClock",
    defaultLocalization: "en",
    platforms: [.iOS("26.0")],
    products: products,
    targets: targets,
    swiftLanguageModes: [.v6]
)
