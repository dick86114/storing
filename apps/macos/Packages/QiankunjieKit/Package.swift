// swift-tools-version: 6.4
import PackageDescription

let package = Package(
    name: "QiankunjieKit",
    platforms: [
        .macOS(.v27),
    ],
    products: [
        .library(
            name: "QiankunjieKit",
            targets: [
                "QiankunjieCore",
                "QiankunjieNetworking",
                "QiankunjieAuth",
                "QiankunjieLibrary",
                "QiankunjieCollect",
                "QiankunjieReader",
                "QiankunjieDesignSystem",
                "QiankunjieUpdating",
                "QiankunjieWeChat",
            ]
        ),
        .library(
            name: "QiankunjieWeChat",
            targets: [
                "QiankunjieWeChat",
            ]
        ),
    ],
    targets: [
        .target(name: "QiankunjieCore", path: "Sources/QiankunjieCore"),
        .target(
            name: "QiankunjieNetworking",
            dependencies: [
                "QiankunjieCore",
            ],
            path: "Sources/QiankunjieNetworking"
        ),
        .target(
            name: "QiankunjieAuth",
            dependencies: [
                "QiankunjieCore",
                "QiankunjieNetworking",
            ],
            path: "Sources/QiankunjieAuth"
        ),
        .target(
            name: "QiankunjieLibrary",
            dependencies: [
                "QiankunjieCore",
                "QiankunjieNetworking",
            ],
            path: "Sources/QiankunjieLibrary"
        ),
        .target(
            name: "QiankunjieCollect",
            dependencies: [
                "QiankunjieCore",
                "QiankunjieNetworking",
            ],
            path: "Sources/QiankunjieCollect"
        ),
        .target(
            name: "QiankunjieReader",
            dependencies: [
                "QiankunjieCore",
                "QiankunjieNetworking",
            ],
            path: "Sources/QiankunjieReader"
        ),
        .target(name: "QiankunjieDesignSystem", path: "Sources/QiankunjieDesignSystem"),
        .target(
            name: "QiankunjieUpdating",
            dependencies: [
                "QiankunjieCore",
            ],
            path: "Sources/QiankunjieUpdating"
        ),
        .target(
            name: "QiankunjieWeChat",
            dependencies: [
                "QiankunjieCore",
                "QiankunjieNetworking",
            ],
            path: "Sources/QiankunjieWeChat"
        ),
        .testTarget(
            name: "QiankunjieCoreTests",
            dependencies: [
                "QiankunjieCore",
            ],
            path: "Tests/QiankunjieCoreTests"
        ),
        .testTarget(
            name: "QiankunjieDesignSystemTests",
            dependencies: [
                "QiankunjieDesignSystem",
            ],
            path: "Tests/QiankunjieDesignSystemTests"
        ),
        .testTarget(
            name: "QiankunjieNetworkingTests",
            dependencies: [
                "QiankunjieCore",
                "QiankunjieNetworking",
            ],
            path: "Tests/QiankunjieNetworkingTests"
        ),
        .testTarget(
            name: "QiankunjieAuthTests",
            dependencies: [
                "QiankunjieCore",
                "QiankunjieNetworking",
                "QiankunjieAuth",
            ],
            path: "Tests/QiankunjieAuthTests"
        ),
        .testTarget(
            name: "QiankunjieLibraryTests",
            dependencies: [
                "QiankunjieCore",
                "QiankunjieNetworking",
                "QiankunjieLibrary",
            ],
            path: "Tests/QiankunjieLibraryTests"
        ),
        .testTarget(
            name: "QiankunjieReaderTests",
            dependencies: [
                "QiankunjieCore",
                "QiankunjieNetworking",
                "QiankunjieReader",
            ],
            path: "Tests/QiankunjieReaderTests"
        ),
        .testTarget(
            name: "QiankunjieCollectTests",
            dependencies: [
                "QiankunjieCore",
                "QiankunjieCollect",
            ],
            path: "Tests/QiankunjieCollectTests"
        ),
        .testTarget(
            name: "QiankunjieUpdatingTests",
            dependencies: [
                "QiankunjieUpdating",
            ],
            path: "Tests/QiankunjieUpdatingTests"
        ),
        .testTarget(
            name: "QiankunjieKitTests",
            dependencies: [
                "QiankunjieCore",
                "QiankunjieNetworking",
                "QiankunjieAuth",
                "QiankunjieLibrary",
                "QiankunjieCollect",
                "QiankunjieReader",
                "QiankunjieDesignSystem",
                "QiankunjieUpdating",
            ],
            path: "Tests/QiankunjieKitTests"
        ),
        .testTarget(
            name: "QiankunjieWeChatTests",
            dependencies: [
                "QiankunjieWeChat",
            ],
            path: "Tests/QiankunjieWeChatTests"
        ),
    ],
    swiftLanguageModes: [.v6]
)
