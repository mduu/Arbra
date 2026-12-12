// swift-tools-version: 6.2
import PackageDescription

/// Shared modules + one target per feature slice (see specs/architecture.md §3).
/// Feature slices depend only on the shared modules — never on each other.
let sharedKernel: [Target.Dependency] = ["MinaCore", "Platform", "DesignSystem", "MinaStore"]

let featureSlices = [
    "FeatureTasks",
    "FeatureLists",
    "FeaturePlanning",
    "FeatureContext",
    "FeatureKnowledge",
    "FeatureSessions",
    "FeatureAutomations",
    "FeatureHosts",
    "FeatureActivity",
    "FeatureSettings",
    "FeatureUpdates",
]

let sharedModules = ["MinaCore", "Platform", "DesignSystem", "MinaStore", "AgentAccess", "AutomationEngine"]
let allModules = sharedModules + featureSlices

/// Third-party dependencies per slice (keep minimal, see AGENTS.md).
/// SwiftTerm (MIT): terminal emulator + PTY for the session terminal (specs/architecture.md §5.4).
let sliceDependencies: [String: [Target.Dependency]] = [
    "FeatureSessions": [.product(name: "SwiftTerm", package: "SwiftTerm")]
]

let package = Package(
    name: "MinaKit",
    defaultLocalization: "en",
    platforms: [.macOS("27.0"), .iOS("27.0")],
    products: [
        .library(name: "MinaKit", targets: allModules),
        .executable(name: "mina", targets: ["MinaCLI"]),
        // The background helper's code; its thin main is the MinaHelper target of the Xcode project (Helper/).
        .library(name: "MinaHelperKit", targets: ["AutomationEngine"]),
        // What the iOS app links (specs/architecture.md: a remote client over the container; it never runs agents).
        .library(
            name: "MinaMobileKit",
            targets: [
                "MinaCore", "Platform", "DesignSystem", "MinaStore", "FeatureTasks", "FeatureLists", "FeatureKnowledge",
                "FeaturePlanning", "FeatureAutomations",
            ]),
    ],
    dependencies: [
        // Yams (MIT): YAML frontmatter of the Markdown files (specs/file_formats.md §1).
        .package(url: "https://github.com/jpsim/Yams", from: "6.0.0"),
        .package(url: "https://github.com/migueldeicaza/SwiftTerm", exact: "1.99.4"),
        // MCP Swift SDK (Apache-2.0): the MCP server of the app, the helper and `mina mcp` (specs/architecture.md §6).
        .package(url: "https://github.com/modelcontextprotocol/swift-sdk", from: "0.12.1"),
    ],
    targets: [
        .target(name: "MinaCore"),
        .target(name: "Platform", dependencies: ["MinaCore"]),
        .target(name: "DesignSystem", dependencies: ["MinaCore"]),
        .target(name: "MinaStore", dependencies: ["MinaCore", "Platform", .product(name: "Yams", package: "Yams")]),
        .target(
            name: "AgentAccess", dependencies: ["MinaCore", "MinaStore", .product(name: "MCP", package: "swift-sdk")]),
        .target(name: "AutomationEngine", dependencies: ["MinaCore", "Platform", "MinaStore", "AgentAccess"]),
    ]
        + featureSlices.map { .target(name: $0, dependencies: sharedKernel + (sliceDependencies[$0] ?? [])) }
        + [
            .executableTarget(
                name: "MinaCLI",
                dependencies: [
                    "MinaCore", "Platform", "MinaStore", "AgentAccess", .product(name: "MCP", package: "swift-sdk"),
                ])
        ]
        + allModules.map { .testTarget(name: "\($0)Tests", dependencies: [.target(name: $0)]) }
)
