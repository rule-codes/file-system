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
        .library(name: "File System Interface", targets: ["File System Interface"]),
        .library(name: "File System Test Support", targets: ["File System Test Support"]),
        .library(name: "File System Foundation Integration", targets: ["File System Foundation Integration"]),
    ],
    traits: [
        .trait(name: "Watch", description: "Directory change notification"),
        .trait(name: "Threads", description: "Asynchronous forms that run on the thread pool they are given"),
        .trait(name: "Glob", description: "Directory matching by glob pattern", enabledTraits: ["Threads"]),
        .trait(name: "IO", description: "The file system's capabilities for the IO executor model"),
        .trait(
            name: "Interface",
            description: "File System Interface: looking at a path and changing what is at one, as two contracts, answered by the file system or by a value a test made"
        ),
    ],
    dependencies: [
        .package(url: "https://github.com/rule-codes/apple-darwin", branch: "main"),
        .package(url: "https://github.com/rule-codes/environment", branch: "main"),
        .package(url: "https://github.com/rule-codes/file", branch: "main"),
        .package(url: "https://github.com/rule-codes/kernel", branch: "main", traits: [.trait(name: "Glob", condition: .when(traits: ["Glob"]))]),
        .package(url: "https://github.com/rule-codes/linux-kernel", branch: "main"),
        .package(url: "https://github.com/rule-codes/iso-9899", branch: "main", traits: ["String"]),
        .package(
            url: "https://github.com/rule-codes/thread",
            branch: "main",
            traits: [
                .trait(name: "Completion", condition: .when(traits: ["IO"])),
                .trait(name: "Event", condition: .when(traits: ["Watch"])),
            ]
        ),
        .package(url: "https://github.com/rule-codes/io", branch: "main"),
        .package(
            url: "https://github.com/rule-codes/either",
            branch: "main"
        ),
        .package(url: "https://github.com/rule-codes/binary", branch: "main", traits: ["Serializer"]),
        .package(url: "https://github.com/rule-codes/clock", branch: "main"),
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
        .package(url: "https://github.com/rule-codes/string", branch: "main", traits: ["ASCII"]),
        .package(url: "https://github.com/rule-codes/interface", branch: "main"),
        .package(url: "https://github.com/rule-codes/error", branch: "main"),
        .package(
            url: "https://github.com/rule-codes/microsoft-windows-32",
            branch: "main",
            traits: ["Kernel", "Directory", "IO"]
        ),
        .package(url: "https://github.com/rule-codes/product", branch: "main", traits: ["Macro"]),
        .package(url: "https://github.com/rule-codes/standard-library-extensions", branch: "main"),
    ],
    targets: [
        .target(
            name: "File System",
            dependencies: [
                .product(name: "Product Macro", package: "product"),
                .product(name: "Environment", package: "environment"),
                .product(name: "File", package: "file"),
                .product(name: "Kernel", package: "kernel"),
                .product(name: "Kernel Completion", package: "kernel"),
                .product(name: "Kernel Event", package: "kernel"),
                .product(name: "Kernel File", package: "kernel"),
                .product(name: "Path", package: "path"),
                .product(name: "ISO 9899 String", package: "iso-9899"),
                .product(name: "String", package: "string"),
                .product(name: "String ASCII", package: "string"),
                .product(name: "Either", package: "either"),
                .product(name: "Binary", package: "binary"),
                .product(name: "IETF RFC 4648", package: "ietf-rfc-4648"),
                .product(name: "ISO 9945 Kernel Time", package: "iso-9945", condition: .when(platforms: [.linux])),
                .product(name: "Time", package: "time", condition: .when(platforms: [.linux])),
                .product(name: "Linux Kernel", package: "linux-kernel", condition: .when(platforms: [.linux])),
                .product(
                    name: "Apple Darwin",
                    package: "apple-darwin",
                    condition: .when(platforms: [.macOS, .iOS, .tvOS, .watchOS, .visionOS, .macCatalyst])
                ),
                // Unconditional: Threads is also enabled by Glob, and SwiftPM ignores a condition
                // on a trait that another trait enables (rule-codes/toolchain-issues#49).
                // The code stays behind #if Threads and #if IO.
                .product(name: "Thread", package: "thread"),
                .product(name: "Glob", package: "glob", condition: .when(traits: ["Glob"])),
                .product(name: "Thread Event", package: "thread", condition: .when(traits: ["Watch"])),
                .product(name: "Thread Completion", package: "thread", condition: .when(traits: ["IO"])),
                .product(name: "Error", package: "error", condition: .when(platforms: [.windows], traits: ["Watch"])),
                .product(
                    name: "Microsoft Windows 32 Kernel Directory",
                    package: "microsoft-windows-32",
                    condition: .when(platforms: [.windows], traits: ["Watch"])
                ),
                .product(
                    name: "Microsoft Windows 32 Kernel IO",
                    package: "microsoft-windows-32",
                    condition: .when(platforms: [.windows], traits: ["Watch"])
                ),
                .product(name: "Span", package: "span", condition: .when(traits: ["IO"])),
                .product(name: "Memory", package: "memory", condition: .when(traits: ["IO"])),
            ]
        ),
        .target(
            name: "File System Interface",
            dependencies: [
                .target(name: "File System"),
                .product(name: "Kernel", package: "kernel", condition: .when(traits: ["Interface"])),
                .product(name: "Kernel File", package: "kernel", condition: .when(traits: ["Interface"])),
                .product(name: "Interface", package: "interface", condition: .when(traits: ["Interface"])),
            ]
        ),
        .target(
            name: "File System Test Support",
            dependencies: [
                .target(name: "File System"),
                .target(name: "File System Interface"),
                .product(name: "Kernel", package: "kernel"),
                .product(name: "Kernel File", package: "kernel", condition: .when(traits: ["Interface"])),
                .product(name: "Kernel Test Support", package: "kernel"),
            ],
            path: "Tests/Support"
        ),
        .target(
            name: "File System Foundation Integration",
            dependencies: [
                .target(name: "File System"),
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
                .product(name: "Standard Library Extensions Test Support", package: "standard-library-extensions"),
            ]
        ),
        .testTarget(
            name: "File System Tests",
            dependencies: [
                .product(name: "IO", package: "io", condition: .when(traits: ["IO"])),
                .target(name: "File System"),
                .target(name: "File System Interface"),
                .target(name: "File System Test Support"),
                .product(name: "Standard Library Extensions Test Support", package: "standard-library-extensions"),
                .product(name: "Clock Concurrency", package: "clock", condition: .when(traits: ["Watch"])),
                .product(name: "Either", package: "either"),
                .product(name: "Glob", package: "glob", condition: .when(traits: ["Glob"])),
                .product(name: "Kernel", package: "kernel"),
                .product(name: "Kernel Completion", package: "kernel"),
                .product(name: "Kernel File", package: "kernel"),
                .product(name: "String", package: "string"),
                .product(name: "ISO 9945 Kernel Time", package: "iso-9945", condition: .when(platforms: [.linux])),
                .product(name: "Time", package: "time", condition: .when(platforms: [.linux])),
                .product(
                    name: "Tagged",
                    package: "tagged"
                ),
                .product(name: "Span", package: "span", condition: .when(traits: ["IO"])),
                .product(name: "Thread Completion", package: "thread"),
                .product(name: "Thread Event", package: "thread", condition: .when(traits: ["Watch"])),
                .product(
                    name: "Microsoft Windows 32 Kernel Directory",
                    package: "microsoft-windows-32",
                    condition: .when(platforms: [.windows], traits: ["Watch"])
                ),
                .product(name: "Linux Kernel", package: "linux-kernel", condition: .when(platforms: [.linux])),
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
            .treatAllWarnings(as: .error),
        ]
}
