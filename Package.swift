// swift-tools-version:5.5
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "Daily",
    platforms: [.iOS(.v13)],
    products: [
        .library(
            name: "Daily",
            targets: [
                "Daily"
            ]
        ),
        .library(
            name: "DailySystemBroadcast",
            targets: [
                "DailySystemBroadcast"
            ]
        ),
    ],
    targets: [
        .binaryTarget(
            name: "Daily",
            url: "https://sdk-downloads.daily.co/daily-client-ios-0.43.0.zip",
            checksum: "98f5f81bfb46fb032a55ce27413f9c42001b263a15aa5250f4c30fa97f1629b0"
        ),
        .binaryTarget(
            name: "DailySystemBroadcast",
            url: "https://sdk-downloads.daily.co/daily-system-broadcast-client-ios-0.43.0.zip",
            checksum: "9dd02347e94bb6218c267bbd9127f34e5ff1facca8ff4bde4503b1dd9d8ab6fb"
        ),
    ]
)
