// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SubscriptionTracker",
    platforms: [.macOS(.v15)],
    products: [
        .library(name: "SubscriptionsCore", targets: ["SubscriptionsCore"]),
        .library(name: "SubscriptionsUI", targets: ["SubscriptionsUI"]),
    ],
    targets: [
        .target(name: "SubscriptionsCore"),
        .target(name: "SubscriptionsUI", dependencies: ["SubscriptionsCore"]),
        // The app as a plain executable, for `swift run` and for drawing the README pictures.
        // The real app with its widget is built from project.yml.
        .executableTarget(name: "SubscriptionTrackerApp", dependencies: ["SubscriptionsCore", "SubscriptionsUI"]),
        .testTarget(name: "SubscriptionsCoreTests", dependencies: ["SubscriptionsCore"]),
    ]
)
