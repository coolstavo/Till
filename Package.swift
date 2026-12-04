// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Till",
    platforms: [.macOS("26.0")],
    targets: [
        .executableTarget(
            name: "Till",
            path: "Sources/Till",
            linkerSettings: [
                .linkedFramework("Carbon"),
                .linkedFramework("ServiceManagement"),
                .linkedFramework("UserNotifications"),
            ]
        )
    ]
)
