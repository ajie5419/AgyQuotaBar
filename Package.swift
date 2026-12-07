// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "AgyQuotaBar",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "AgyQuotaBar", targets: ["AgyQuotaBar"])
    ],
    targets: [
        .executableTarget(
            name: "AgyQuotaBar",
            path: "Sources/AgyQuotaBar"
        )
    ]
)
