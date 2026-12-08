// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "OneThing",
    defaultLocalization: "zh-Hans",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "OneThingCore", targets: ["OneThingCore"]),
        .executable(name: "OneThing", targets: ["OneThing"]),
        .executable(name: "OneThingPreview", targets: ["OneThingPreview"])
    ],
    targets: [
        .target(name: "OneThingCore", resources: [.process("Resources"), .copy("LittleCityAtlas")]),
        .executableTarget(name: "OneThing", dependencies: ["OneThingCore"]),
        .executableTarget(name: "OneThingPreview", dependencies: ["OneThingCore"]),
        .testTarget(name: "OneThingCoreTests", dependencies: ["OneThingCore"])
    ]
)
