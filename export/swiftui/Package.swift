// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "SolsticeHorizonWidget",
    platforms: [
        .iOS(.v17)
    ],
    products: [
        .library(
            name: "SolsticeHorizonWidget",
            targets: ["SolsticeHorizonWidget"]
        )
    ],
    targets: [
        .target(
            name: "SolsticeHorizonWidget",
            path: "Sources/SolsticeHorizonWidget"
        )
    ]
)
