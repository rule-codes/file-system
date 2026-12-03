// swift-tools-version: 6.4

import PackageDescription

let package = Package(
    name: "file-system",
    platforms: [
        .macOS(.v27),
        .iOS(.v27),
        .tvOS(.v27),
        .watchOS(.v27),
        .visionOS(.v27),
    ],
    products: [
        .library(name: "File System", targets: ["File System"]),
        .library(name: "File System Test Support", targets: ["File System Test Support"]),
        .library(name: "File System Foundation Integration", targets: ["File System Foundation Integration"]),
    ],
    traits: [
        .trait(name: "Watch", description: "Directory change notification"),
        .trait(name: "Threads", description: "Asynchronous forms that run on the thread pool they are given"),
        .trait(name: "Glob", description: "Directory matching by glob pattern", enabledTraits: ["Threads"]),
        .trait(name: "IO", description: "The file system's capabilities for the IO executor model"),
    ],
    dependencies: [
        .package(url: "https://github.com/rule-codes/environment", branch: "main"),
        .package(url: "https://github.com/rule-codes/kernel", branch: "main"),
        .package(url: "https://github.com/rule-codes/linux", branch: "main"),
        .package(url: "https://github.com/rule-codes/iso-9899", branch: "main"),
        .package(url: "https://github.com/rule-codes/io-kernel", branch: "main"),
        .package(url: "https://github.com/rule-codes/thread", branch: "main"),
        .package(url: "https://github.com/rule-codes/executors", branch: "main"),
        .package(
            url: "https://github.com/rule-codes/either",
            branch: "main"
        ),
        .package(url: "https://github.com/rule-codes/binary", branch: "main", traits: ["Serializer"]),
        .package(
            url: "https://github.com/rule-codes/glob",
            branch: "main"
        ),
        .package(
            url: "https://github.com/rule-codes/path",
            branch: "main"
        ),
        .package(
            url: "https://github.com/rule-codes/tagged",
            branch: "main"
        ),
        .package(url: "https://github.com/rule-codes/ietf-rfc-4648", branch: "main"),
        .package(url: "https://github.com/rule-codes/span", branch: "main", traits: ["Byte"]),
        .package(url: "https://github.com/rule-codes/memory", branch: "main"),
        .package(url: "https://github.com/rule-codes/time", branch: "main"),
        .package(url: "https://github.com/rule-codes/iso-9945", branch: "main"),
    ],
    targets: [
        .target(
            name: "File System Core",
            dependencies: [
                .product(name: "Environment", package: "environment"),
                .product(name: "Kernel", package: "kernel"),
                .product(name: "Kernel Core", package: "kernel"),
                .product(name: "Kernel File", package: "kernel", condition: .when(platforms: [.windows])),
                .product(name: "Path", package: "path"),
                .product(name: "ISO 9899 String", package: "iso-9899"),
                .product(name: "Either", package: "either"),
                .product(name: "Binary", package: "binary"),
                .product(name: "RFC 4648", package: "ietf-rfc-4648"),
                .product(name: "ISO 9945 Kernel Time", package: "iso-9945", condition: .when(platforms: [.linux])),
                .product(name: "Time", package: "time", condition: .when(platforms: [.linux])),
            ]
        ),
        .target(
            name: "File System",
            dependencies: [
                .target(name: "File System Core"),
                .product(name: "Kernel", package: "kernel"),
                .product(name: "Linux Kernel IO Uring", package: "linux", condition: .when(platforms: [.linux])),
                .product(name: "Either", package: "either"),
                // Unconditional until SwiftPM resolves mixed trait requests (rule-codes/toolchain-issues#1);
                // the code stays behind #if Watch and #if IO.
                .product(name: "Executors", package: "executors"),
                .product(name: "Thread Pool", package: "thread"),
                .product(name: "Glob", package: "glob"),
                .product(name: "IO Kernel", package: "io-kernel"),
                .product(name: "Thread Actor", package: "thread"),
                .product(name: "Span", package: "span"),
                .product(name: "Memory", package: "memory"),
            ]
        ),
        .target(
            name: "File System Test Support",
            dependencies: [
                .target(name: "File System Core"),
                .target(name: "File System"),
                .product(name: "Kernel", package: "kernel"),
                .product(name: "Kernel Test Support", package: "kernel"),
            ],
            path: "Tests/Support"
        ),
        .target(
            name: "File System Foundation Integration",
            dependencies: [
                .target(name: "File System Core"),
                .product(
                    name: "Path Foundation Integration",
                    package: "path",
                    condition: .when(platforms: [.macOS, .iOS, .tvOS, .watchOS, .visionOS])
                ),
            ]
        ),
        .testTarget(
            name: "File System Foundation Integration Tests",
            dependencies: [
                .target(name: "File System Foundation Integration"),
                .product(
                    name: "Path Foundation Integration",
                    package: "path",
                    condition: .when(platforms: [.macOS, .iOS, .tvOS, .watchOS, .visionOS])
                ),
            ]
        ),
        .testTarget(
            name: "File System Core Tests",
            dependencies: [
                .target(name: "File System Core"),
                .target(name: "File System Test Support"),
                .product(name: "Kernel", package: "kernel"),
                .product(name: "ISO 9945 Kernel Time", package: "iso-9945", condition: .when(platforms: [.linux])),
                .product(name: "Time", package: "time", condition: .when(platforms: [.linux])),
                .product(
                    name: "Tagged",
                    package: "tagged"
                ),
            ]
        ),
        .testTarget(
            name: "File System Tests",
            dependencies: [
                .target(name: "File System"),
                .target(name: "File System Test Support"),
                .product(name: "Kernel", package: "kernel"),
                .product(
                    name: "Tagged",
                    package: "tagged"
                ),
                .product(name: "Span", package: "span"),
            ]
        ),
    ],
    swiftLanguageModes: [.v6]
)

for target in package.targets where ![.system, .binary, .plugin, .macro].contains(target.type) {
    target.swiftSettings =
        (target.swiftSettings ?? []) + [
            .strictMemorySafety(),
            .enableUpcomingFeature("ExistentialAny"),
            .enableUpcomingFeature("InternalImportsByDefault"),
            .enableUpcomingFeature("MemberImportVisibility"),
            .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
            .enableUpcomingFeature("InferIsolatedConformances"),
            .enableExperimentalFeature("Lifetimes"),
        ]
}
