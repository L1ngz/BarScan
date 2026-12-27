// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "BarScan",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "BarScan", targets: ["BarScan"])],
    targets: [
        .executableTarget(name: "BarScan"),
        .testTarget(name: "BarScanTests", dependencies: ["BarScan"])
    ]
)
