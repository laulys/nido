// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "NidoNotch",
    platforms: [.macOS(.v14)],
    targets: [
        // The notch app.
        .executableTarget(
            name: "NidoNotch",
            dependencies: ["ThinkingOrbsKit"],
            path: "Sources/NidoNotch"
        ),
        // MCP server so Claude Code can use Nido (stdio).
        .executableTarget(
            name: "nido-mcp",
            path: "Sources/NidoMCP"
        ),
        // Dotted «thinking orbs» by Jakub Antalik (MIT), vendored from
        // github.com/Jakubantalik/Libraries.dev, packages/thinking-orbs/ports/ios.
        .target(
            name: "ThinkingOrbsKit",
            path: "Sources/ThinkingOrbsKit",
            exclude: ["LICENSE"]
        ),
    ]
)
